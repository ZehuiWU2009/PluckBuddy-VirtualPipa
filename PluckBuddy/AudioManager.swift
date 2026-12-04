//
//  AudioManager.swift
//  PluckBuddy
//
// Created by Zehui Wu (吴泽荟) on 2026/7/15.
//

import Foundation
import AVFoundation
import Combine

/// 统一管理音频会话和麦克风权限
@MainActor
class AudioManager: NSObject, ObservableObject {
    static let shared = AudioManager()
    
    @Published var hasPermission = false
    @Published var isListening = false
    
    private var audioEngine: AVAudioEngine?
    private var inputNode: AVAudioInputNode?
    
    // MARK: - Initialization
    private override init() {
        super.init()
    }
    
    // MARK: - Permission
    /// 首次授权弹窗会盖住导航转场。页面据此判断是否需要把请求推迟到动画结束之后；
    /// 已授权时直接启动音频，不引入额外等待。
    nonisolated static func needsMicrophonePermissionPrompt() -> Bool {
        if #available(iOS 17.0, *) {
            return AVAudioApplication.shared.recordPermission != .granted
        } else {
            return AVAudioSession.sharedInstance().recordPermission != .granted
        }
    }

    func requestMicrophonePermission() async -> Bool {
        // 对于 iOS 17+，AVAudioApplication 提供了更现代的 API
        #if canImport(AVFAudio)
        if #available(iOS 17.0, *) {
            let status = AVAudioApplication.shared.recordPermission

            switch status {
            case .granted:
                hasPermission = true
                return true
            case .denied, .undetermined:
                // 请求权限
                let granted = await AVAudioApplication.requestRecordPermission()
                hasPermission = granted
                return granted
            @unknown default:
                return false
            }
        } else {
            // iOS 16 及以下使用传统 API
            return await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    Task { @MainActor in
                        self.hasPermission = granted
                        continuation.resume(returning: granted)
                    }
                }
            }
        }
        #else
        // 非 iOS 平台回退
        return await withCheckedContinuation { continuation in
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                Task { @MainActor in
                    self.hasPermission = granted
                    continuation.resume(returning: granted)
                }
            }
        }
        #endif
    }
    
    // MARK: - Audio Session Setup
    /// 音频会话配置必须在后台线程做：setActive(_:) 是同步阻塞 API，
    /// 从主 actor 调用会卡住 UI（Xcode 会警告改用异步 activate/deactivate）。
    /// 但异步 activate() 要 iOS 26+，本工程部署目标是 17.6，所以用
    /// nonisolated + 后台队列 + continuation 等价实现：既不占主线程，
    /// 又能 await 到配置完成后才继续安装 tap / 启动引擎。
    func setupAudioSession() async throws {
        try await Self.configureSessionOnBackgroundQueue()
        // 不在主线程同步读 sampleRate：日志里这段曾占 3.6 秒。
        // 真实采样率由 inputFormat 拿到后再打印（🎤 实际采样率），这里不必读。
        print("✅ 音频会话已配置为播放+录音模式")
    }

    nonisolated private static func configureSessionOnBackgroundQueue() async throws {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let session = AVAudioSession.sharedInstance()
                    // .playAndRecord 允许同时播放节拍器和录音
                    // .mixWithOthers 与其他音频混合，.defaultToSpeaker 走扬声器
                    try session.setCategory(.playAndRecord, mode: .measurement,
                                            options: [.mixWithOthers, .defaultToSpeaker])
                    try session.setPreferredSampleRate(48000.0)
                    try session.setActive(true)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// AVAudioEngine() 首次构造要连上音频硬件，真机实测 2.79 秒；随后取 inputNode
    /// 和 outputFormat 也会触发同一批初始化。AudioManager 是 @MainActor，原先这两步
    /// 直接写在 startListening 里，正好落在导航推入动画的线程上，手势直接超时。
    /// 和会话配置同样处理：整段放后台队列，await 完再回主线程装 tap、启动引擎。
    nonisolated private static func makeInputGraphOnBackgroundQueue() async -> (AVAudioEngine, AVAudioInputNode, AVAudioFormat) {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let engine = AVAudioEngine()
                let input = engine.inputNode
                let format = input.outputFormat(forBus: 0)
                continuation.resume(returning: (engine, input, format))
            }
        }
    }

    // MARK: - Start Listening
    func startListening(onBufferReceived: @escaping (AVAudioPCMBuffer, AVAudioTime) -> Void) async throws {
        guard hasPermission else {
            throw AudioError.noPermission
        }

        try await setupAudioSession()

        let (engine, input, inputFormat) = await Self.makeInputGraphOnBackgroundQueue()
        audioEngine = engine
        inputNode = input

        let actualSampleRate = inputFormat.sampleRate
        print("🎤 实际采样率: \(actualSampleRate) Hz")
        
        // 安装 tap（每次接收 4096 个采样点）
        input.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { buffer, time in
            onBufferReceived(buffer, time)
        }
        
        // 启动引擎
        try engine.start()
        isListening = true
    }
    
    // MARK: - Stop Listening
    func stopListening() {
        inputNode?.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        inputNode = nil
        isListening = false

        // 停用同样不在主线程做同步 setActive。fire-and-forget：停引擎后
        // 无需等待会话释放，用 continuation 包一层只是为了复用后台队列路径。
        Task { try? await Self.deactivateSessionOnBackgroundQueue() }
    }

    nonisolated private static func deactivateSessionOnBackgroundQueue() async throws {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try AVAudioSession.sharedInstance().setActive(false)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    
    // MARK: - Error Types
    enum AudioError: LocalizedError {
        case noPermission
        case engineInitFailed
        case noInputNode
        
        var errorDescription: String? {
            switch self {
            case .noPermission:
                return L("需要麦克风权限才能进行音高检测")
            case .engineInitFailed:
                return L("音频引擎初始化失败")
            case .noInputNode:
                return L("无法访问音频输入节点")
            }
        }
    }
}
