//
//  DemoFingeringAnalyzer.swift
//  PluckBuddy
//
// Created by Zehui Wu (吴泽荟) on 2026/12/7.
//
//  指法教练演示模式：按视频当前时间取帧，用与 Play 模式同一套 Vision 21 关键点
//  管线检测视频里的手指，并把技法、四维评分和骨架叠加回传给界面。
//  分析在后台串行执行，不占导航/播放线程。
//

import SwiftUI
import AVFoundation
import Vision
import Combine

/// 一帧视频的分析结果。只在后台线程构造、主线程读取。
final class DemoFrameEvaluation: @unchecked Sendable {
    let technique: TechniqueType
    let evaluation: PostureEvaluation
    let status: String
    let overlay: UIImage?
    let handDetected: Bool

    init(technique: TechniqueType, evaluation: PostureEvaluation,
         status: String, overlay: UIImage?, handDetected: Bool) {
        self.technique = technique
        self.evaluation = evaluation
        self.status = status
        self.overlay = overlay
        self.handDetected = handDetected
    }
}

/// 后台逐帧分析器。所有可变状态只在这一个对象内、由单个串行任务访问。
private final class DemoFrameWorker: @unchecked Sendable {
    private let extractor = HandPoseExtractor()
    private let featureExtractor = MotionFeatureExtractor()
    private let classifier = VisionTechniqueClassifier()
    private let rollEvaluator = RollPostureEvaluator()
    private let sweepEvaluator = SweepPostureEvaluator()
    private let pluckEvaluator = PluckPostureEvaluator()

    /// 已知技法锁存：视频里瞬时丢失手部时沿用上次结果，避免面板整块闪动。
    private var lastTechnique: TechniqueType = .unknown
    private var recent: [TechniqueType] = []

    func analyze(_ buffer: CVPixelBuffer) async -> DemoFrameEvaluation {
        let now = Date()
        let size = CGSize(width: CVPixelBufferGetWidth(buffer),
                          height: CVPixelBufferGetHeight(buffer))
        let hands = (try? await extractor.extractHands(from: buffer)) ?? []

        // 演示视频里人可能正对镜头，左右手标记不作为过滤条件：
        // 取关键点最完整的一只，和 Play 模式一样只做手部姿态分析。
        let hand = hands.max { a, b in a.keypoints.count < b.keypoints.count }

        guard let hand, !hand.keypoints.isEmpty else {
            return DemoFrameEvaluation(
                technique: lastTechnique,
                evaluation: PostureEvaluation(
                    overallScore: 0, aspects: [], suggestions: [L("未检测到手部")]
                ),
                status: L("未检测到手部"),
                overlay: nil,
                handDetected: false
            )
        }

        let kp = hand.keypoints
        func point(_ name: String) -> CGPoint? { kp.first { $0.name == name }?.location }
        let pose = HandPoseData(
            timestamp: now,
            hand: hand.chirality,
            thumbTip: point("thumbTip"),
            indexTip: point("indexTip"),
            middleTip: point("middleTip"),
            ringTip: point("ringTip"),
            littleTip: point("littleTip"),
            wrist: point("wrist"),
            keypoints: kp,
            confidence: Float(kp.map { $0.confidence }.reduce(0, +) / Double(kp.count))
        )

        let features = featureExtractor.extractFeatures(from: pose)
        let classified = classifier.push(keypoints: kp, timestamp: now.timeIntervalSince1970)

        // 与实时教练一致的近期众数去抖：不因一两帧抖动切换面板技法。
        if classified.technique != .unknown {
            recent.append(classified.technique)
            if recent.count > 6 { recent.removeFirst() }
            let counts = Dictionary(grouping: recent, by: { $0 }).mapValues { $0.count }
            if let winner = counts.max(by: { $0.value < $1.value })?.key, counts[winner]! >= 2 {
                lastTechnique = winner
            }
        }
        let technique = lastTechnique

        let evaluation: PostureEvaluation
        switch technique {
        case .roll: evaluation = rollEvaluator.evaluate(features: features)
        case .sweep: evaluation = sweepEvaluator.evaluate(features: features)
        case .pluck: evaluation = pluckEvaluator.evaluate(features: features)
        case .unknown:
            evaluation = PostureEvaluation(
                overallScore: 0, aspects: [], suggestions: [L("等待检测手部...")]
            )
        }

        let score = evaluation.overallScore
        let status: String
        if score >= 90 { status = L("🌟 姿势优秀！") }
        else if score >= 80 { status = L("👍 姿势良好！") }
        else if score >= 70 { status = L("👌 继续保持！") }
        else if score >= 60 { status = L("💪 注意调整姿势") }
        else if score > 0 { status = L("⚠️ 需要改进姿势") }
        else { status = L("分析中...") }

        return DemoFrameEvaluation(
            technique: technique,
            evaluation: evaluation,
            status: status,
            overlay: HandPoseVisualizer.drawSkeleton(keypoints: kp, imageSize: size),
            handDetected: true
        )
    }

}

/// 演示分析的界面状态。由视频播放进度驱动采样，不自建定时器。
@MainActor
final class DemoFingeringAnalyzer: ObservableObject {
    @Published private(set) var technique: TechniqueType = .unknown
    @Published private(set) var evaluation: PostureEvaluation?
    @Published private(set) var status: String = L("等待检测手部...")
    @Published private(set) var overlayImage: UIImage?
    @Published private(set) var handDetected = false

    private let worker = DemoFrameWorker()
    private var inFlight = false

    /// 视频每走 0.1 秒取一帧；正在处理时跳过，避免堆积。
    func sample(from controller: DemoVideoController) {
        guard !inFlight, controller.isPlaying, let buffer = controller.currentFrame() else { return }
        inFlight = true
        Task.detached(priority: .utility) { [worker] in
            let result = await worker.analyze(buffer)
            await MainActor.run {
                self.technique = result.technique
                self.evaluation = result.evaluation
                self.status = result.status
                self.overlayImage = result.overlay
                self.handDetected = result.handDetected
                self.inFlight = false
            }
        }
    }

    /// 重新进入演示或切到 Play 时清掉上一轮残留。
    func reset() {
        technique = .unknown
        evaluation = nil
        status = L("等待检测手部...")
        overlayImage = nil
        handDetected = false
    }
}
