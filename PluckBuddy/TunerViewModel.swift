//
//  TunerViewModel.swift
//  PluckBuddy
//
// Created by Zehui Wu (吴泽荟) on 2026/7/15.
//

import Foundation
import AVFoundation
import Combine

// MARK: - 乐器与空弦定音

/// 一根空弦。同一件乐器内音名带八度，天然唯一，可直接当标识用。
struct TunerString: Identifiable {
    /// 界面显示的音名，如 A3
    let displayNote: String
    /// 传统弦名。琵琶用「子弦 / 中弦 / 老弦 / 缠弦」；其余乐器按弦号显示，走 stringNumber。
    let traditionalName: String
    /// 编号弦的序号（1 起）；有值时界面按「第 N 弦」显示，不读 traditionalName
    let stringNumber: Int?
    /// MIDI 音高。频率由它算，避免手写小数时出现 164.81 / 164.8 这种不一致
    let midi: Int

    var id: String { displayNote }
    var frequency: Double { 440 * pow(2, Double(midi - 69) / 12) }

    init(displayNote: String, traditionalName: String = "", stringNumber: Int? = nil, midi: Int) {
        self.displayNote = displayNote
        self.traditionalName = traditionalName
        self.stringNumber = stringNumber
        self.midi = midi
    }

    /// 界面上的弦名（已本地化）
    var localizedName: String {
        if let number = stringNumber { return String(format: L("第%d弦"), number) }
        return L(traditionalName)
    }
}

/// 调音器支持的乐器。琵琶按传统弦名的高到低排列；中阮、柳琴、吉他、古筝、曼陀林
/// 按弦号 1、2、3… 排列；尤克里里和班卓琴也按弦号排列（回绕弦/短共鸣弦因此留在末尾），
/// 界面直接按这个顺序摆放，不做音高重排。
enum PluckInstrument: String, CaseIterable, Identifiable {
    case pipa
    case zhongruan
    case liuqin
    case guzheng
    case guitar
    case ukulele
    case mandolin
    case banjo

    var id: String { rawValue }

    /// 乐器名，同时是本地化 key
    var title: String {
        switch self {
        case .pipa: return "琵琶"
        case .zhongruan: return "中阮"
        case .liuqin: return "柳琴"
        case .guzheng: return "古筝"
        case .guitar: return "吉他"
        case .ukulele: return "尤克里里"
        case .mandolin: return "曼陀林"
        case .banjo: return "班卓琴"
        }
    }

    /// 端侧声学判门模型与管线保留在 TunerViewModel 里，但这一版统一走通用音高检测：
    /// 听到什么就测什么，琵琶也不例外。要恢复判门把这里改回 `self == .pipa` 即可。
    var usesSoundGate: Bool { false }

    /// 空弦，按界面摆放顺序排列（详见类型注释）
    var strings: [TunerString] {
        switch self {
        case .pipa:
            // 子弦 A3 · 中弦 E3 · 老弦 D3 · 缠弦 A2（D 调，最常用定弦）
            return [
                TunerString(displayNote: "A3", traditionalName: "子弦", midi: 57),
                TunerString(displayNote: "E3", traditionalName: "中弦", midi: 52),
                TunerString(displayNote: "D3", traditionalName: "老弦", midi: 50),
                TunerString(displayNote: "A2", traditionalName: "缠弦", midi: 45),
            ]
        case .zhongruan:
            // 1=D4、2=G3、3=D3、4=G2，统一按弦号显示
            return [
                TunerString(displayNote: "D4", stringNumber: 1, midi: 62),
                TunerString(displayNote: "G3", stringNumber: 2, midi: 55),
                TunerString(displayNote: "D3", stringNumber: 3, midi: 50),
                TunerString(displayNote: "G2", stringNumber: 4, midi: 43),
            ]
        case .liuqin:
            // 柳琴四弦五度定弦，比中阮高一个八度
            return [
                TunerString(displayNote: "D5", stringNumber: 1, midi: 74),
                TunerString(displayNote: "G4", stringNumber: 2, midi: 67),
                TunerString(displayNote: "D4", stringNumber: 3, midi: 62),
                TunerString(displayNote: "G3", stringNumber: 4, midi: 55),
            ]
        case .guzheng:
            // 21 弦 D 调五声音阶，1 弦最高 D6、21 弦最低 D2，按弦号升序排列
            return [
                TunerString(displayNote: "D6", stringNumber: 1, midi: 86),
                TunerString(displayNote: "B5", stringNumber: 2, midi: 83),
                TunerString(displayNote: "A5", stringNumber: 3, midi: 81),
                TunerString(displayNote: "F#5", stringNumber: 4, midi: 78),
                TunerString(displayNote: "E5", stringNumber: 5, midi: 76),
                TunerString(displayNote: "D5", stringNumber: 6, midi: 74),
                TunerString(displayNote: "B4", stringNumber: 7, midi: 71),
                TunerString(displayNote: "A4", stringNumber: 8, midi: 69),
                TunerString(displayNote: "F#4", stringNumber: 9, midi: 66),
                TunerString(displayNote: "E4", stringNumber: 10, midi: 64),
                TunerString(displayNote: "D4", stringNumber: 11, midi: 62),
                TunerString(displayNote: "B3", stringNumber: 12, midi: 59),
                TunerString(displayNote: "A3", stringNumber: 13, midi: 57),
                TunerString(displayNote: "F#3", stringNumber: 14, midi: 54),
                TunerString(displayNote: "E3", stringNumber: 15, midi: 52),
                TunerString(displayNote: "D3", stringNumber: 16, midi: 50),
                TunerString(displayNote: "B2", stringNumber: 17, midi: 47),
                TunerString(displayNote: "A2", stringNumber: 18, midi: 45),
                TunerString(displayNote: "F#2", stringNumber: 19, midi: 42),
                TunerString(displayNote: "E2", stringNumber: 20, midi: 40),
                TunerString(displayNote: "D2", stringNumber: 21, midi: 38),
            ]
        case .guitar:
            // 标准六弦 E A D G B E
            return [
                TunerString(displayNote: "E4", stringNumber: 1, midi: 64),
                TunerString(displayNote: "B3", stringNumber: 2, midi: 59),
                TunerString(displayNote: "G3", stringNumber: 3, midi: 55),
                TunerString(displayNote: "D3", stringNumber: 4, midi: 50),
                TunerString(displayNote: "A2", stringNumber: 5, midi: 45),
                TunerString(displayNote: "E2", stringNumber: 6, midi: 40),
            ]
        case .ukulele:
            // 标准 GCEA：4 弦是高的 G4（re-entrant）。按弦号 1、2、3、4 排列，
            // 所以 G4 留在最后而不是跟在 1 弦后面。
            return [
                TunerString(displayNote: "A4", stringNumber: 1, midi: 69),
                TunerString(displayNote: "E4", stringNumber: 2, midi: 64),
                TunerString(displayNote: "C4", stringNumber: 3, midi: 60),
                TunerString(displayNote: "G4", stringNumber: 4, midi: 67),
            ]
        case .mandolin:
            // 四组双弦同音：G3 / D4 / A4 / E5，每组显示一根
            return [
                TunerString(displayNote: "G3", stringNumber: 1, midi: 55),
                TunerString(displayNote: "D4", stringNumber: 2, midi: 62),
                TunerString(displayNote: "A4", stringNumber: 3, midi: 69),
                TunerString(displayNote: "E5", stringNumber: 4, midi: 76),
            ]
        case .banjo:
            // 五弦班卓琴 Open G：1=D4、2=B3、3=G3、4=D3，5 弦是短的 G4 共鸣弦。
            // 按弦号排列，短共鸣弦留在最后。
            return [
                TunerString(displayNote: "D4", stringNumber: 1, midi: 62),
                TunerString(displayNote: "B3", stringNumber: 2, midi: 59),
                TunerString(displayNote: "G3", stringNumber: 3, midi: 55),
                TunerString(displayNote: "D3", stringNumber: 4, midi: 50),
                TunerString(displayNote: "G4", stringNumber: 5, midi: 67),
            ]
        }
    }

    /// 定弦概览，给界面状态行用。西方乐器按各自习惯的从低到高顺序写，不按界面的摆放顺序。
    var tuningSummary: String {
        switch self {
        case .guzheng: return L("D 调五声音阶 · 21 弦")
        case .mandolin: return L("G D A E · 双弦")
        case .guitar: return "E A D G B E"
        case .ukulele: return "G C E A"
        case .banjo: return "G D G B D"
        default: return strings.reversed().map(\.displayNote).joined(separator: " · ")
        }
    }
}

@MainActor
class TunerViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var detectedNote: String = "—"
    @Published var frequency: Double = 0.0
    @Published var centOffset: Double = 0.0
    @Published var isTuned: Bool = false
    @Published var tuningMessage: String = L("请弹奏琴弦")
    @Published var confidence: Double = 0.0 // 检测置信度
    @Published var waveformData: [Float] = Array(repeating: 0, count: 100) // 波形数据
    @Published var amplitudeLevel: Float = 0.0 // 当前振幅等级（用于可视化）
    /// 当前乐器。换乐器时把上一件乐器的匹配状态清干净，避免旧弦名残留。
    @Published var instrument: PluckInstrument = .pipa {
        didSet {
            guard instrument != oldValue else { return }
            resetDisplay()
            lastDetectionTime = nil
        }
    }
    @Published var pipaSoundDetected: Bool = false // ✅ CoreML 判门最新输出（最近一次推理是否判为琵琶），供界面反馈
    @Published var pipaScoreValue: Double = 0.0 // ✅ CoreML 判门最新输出（pipa 概率，平滑后），供界面反馈
    @Published var pipaGateAvailable: Bool = false // ✅ CoreML 判门是否可用；不可用时琵琶页明确提示「模型未加载，已降级」，其它乐器本来就不判门

    // 稳定性控制
    private var stableCount: Int = 0
    private let stableThreshold = 2 // 连续两次判到同一根弦才高亮，避免谐波误判时闪烁
    private var lastCandidateName: String?

    // 频率显示持久化
    private var lastValidFrequency: Double = 0.0
    private var lastDetectionTime: Date?
    private let displayTimeout: TimeInterval = 3.0 // 3秒后才清除显示

    // ✅ 把 pipaGate 的 Published 转播到 ViewModel 上，让 View 不必直接观察 pipaGate
    private var pipaGateCancellables = Set<AnyCancellable>()

    // MARK: - 分析管线常量
    /// 音高分析窗长。tap 下发的缓冲帧数不保证等于请求值（可能更小），
    /// 因此先把样本累积满一个固定窗口再分析，避免按原始缓冲直接分析时
    /// 「帧数不足 → DSP 与备用检测器同时静默返回空」导致调音毫无反馈。
    private let analysisWindowSize = 4096
    /// 有声判定门限（RMS）。真琵琶近手机弹奏约 0.05~0.3，留了很大余量。
    private let soundFloor: Float = 0.004
    /// 判门有效期。判门推理节拍约 0.5s 一次，窗口给到 0.8s 容忍推理耗时与派发抖动。
    private let gateValidityWindow: TimeInterval = 0.8
    /// 音分匹配上限：超出 ±700 音分视为「不是这四根弦」。
    private let maxCentsDeviation: Double = 700
    /// 八度候选的罚分：同分时优先原频率匹配，只有八度误判明显更准时才改判。
    private let octavePenalty: Double = 2.0

    // MARK: - 运行期状态
    /// 尚未凑满一个分析窗的样本累积区（只在音频回调线程访问）
    private var pendingSamples: [Float] = []
    /// 最近一次从缓冲读到的采样率（分析时按它重建 AVAudioPCMBuffer）
    private var lastSampleRate: Double = 48000.0
    /// 分析计数，仅用于诊断日志节流
    private var analysisCounter: Int = 0

    // MARK: - 空弦与匹配

    /// 弦匹配结果：命中的弦、按八度校正后的目标频率、以及相对该目标的音分偏差
    private struct StringMatch {
        let string: TunerString
        let targetFrequency: Double
        let cents: Double
        let score: Double
    }

    // MARK: - Audio Components
    private var audioManager: AudioManager?
    private var dspExtractor: DSPFeatureExtractor? // 持久化的特征提取器（FFT 设置较重，每窗重建太浪费）
    /// 判门对象按需构造。这一版 `usesSoundGate == false`，模型根本不会加载。
    /// 旧版在 init 里同步构造 `PipaSoundGate()`，首次要把 CoreML 网络编译到 ANE，
    /// 真机实测 2.345 秒，导航推入手势直接超时（Gesture: System gesture gate timed out）。
    private var pipaGate: PipaSoundGate?

    // MARK: - Init
    init() {
        // gate 不构造时保持默认状态；需要判门时在 installSoundGate 里建立订阅
    }

    /// 只有 `usesSoundGate == true` 时才加载模型，且放到后台线程，不占导航转场。
    private func prepareSoundGateIfNeeded() {
        guard instrument.usesSoundGate, pipaGate == nil else { return }
        Task.detached(priority: .userInitiated) { [weak self] in
            let gate = PipaSoundGate()
            await self?.installSoundGate(gate)
        }
    }

    private func installSoundGate(_ gate: PipaSoundGate) {
        guard pipaGate == nil else { return }
        pipaGate = gate
        pipaGateAvailable = gate.isAvailable
        gate.$isPipa
            .receive(on: DispatchQueue.main)
            .sink { [weak self] detected in self?.pipaSoundDetected = detected }
            .store(in: &pipaGateCancellables)
        gate.$pipaProb
            .receive(on: DispatchQueue.main)
            .sink { [weak self] prob in self?.pipaScoreValue = prob }
            .store(in: &pipaGateCancellables)
    }

    // MARK: - Lifecycle
    func startListening() {
        Task { [weak self] in
            guard let self = self else { return }
            prepareSoundGateIfNeeded()
            // 请求麦克风权限
            audioManager = AudioManager.shared
            guard let manager = audioManager else { return }

            // 初始化特征提取器（持久化，避免每个分析窗重建 FFT 设置）
            dspExtractor = DSPFeatureExtractor(fftSize: analysisWindowSize)

            let hasPermission = await manager.requestMicrophonePermission()
            guard hasPermission else {
                tuningMessage = L("需要麦克风权限来检测音高")
                return
            }

            // 启动音频输入
            do {
                try await manager.startListening { [weak self] buffer, _ in
                    guard let self = self else { return }

                    // ✅ 判门喂料放在最前（它自带格式适配，即使后续解析失败也不影响判门工作）。
                    // 只有琵琶用得上这个模型，其它乐器不喂，省掉一份端侧推理开销。
                    if self.instrument.usesSoundGate {
                        self.pipaGate?.feed(buffer: buffer)
                    }

                    // 样本立即拷贝：AVAudioPCMBuffer 只在回调内存活，
                    // 原先把 buffer 带进 Task 晚读属于 use-after-free，改为传副本
                    guard let samples = TunerViewModel.monoSamples(from: buffer) else { return }

                    Task { @MainActor in
                        self.updateWaveform(samples: samples)
                    }

                    // 累积到固定窗长再测音高（详见 analysisWindowSize 注释）
                    self.ingest(samples: samples, sampleRate: buffer.format.sampleRate)
                }
            } catch {
                tuningMessage = L("音频引擎启动失败")
                print("Audio error: \(error.localizedDescription)")
            }
        }
    }

    func stopListening() {
        audioManager?.stopListening()
        pipaGate?.reset() // ✅ 清掉 CoreML 判门的累积和「最近判定」标记（未加载时为空）
        dspExtractor = nil // 释放 FFT 设置
        pendingSamples.removeAll()
        lastCandidateName = nil
        stableCount = 0
        analysisCounter = 0
        resetDisplay()
    }

    // MARK: - 样本累积与音高分析

    /// 把回调样本追加进累积区，凑满一个分析窗就跑一次音高检测
    private func ingest(samples: [Float], sampleRate: Double) {
        if sampleRate > 0 { lastSampleRate = sampleRate }
        pendingSamples.append(contentsOf: samples)
        guard pendingSamples.count >= analysisWindowSize else { return }

        let window = Array(pendingSamples.prefix(analysisWindowSize))
        pendingSamples.removeFirst(analysisWindowSize)
        // 防止极端情况下积压（回调远快于分析时）
        if pendingSamples.count > analysisWindowSize * 4 {
            pendingSamples.removeFirst(pendingSamples.count - analysisWindowSize)
        }
        analyzeWindow(window)
    }

    /// 在音频回调线程上同步执行（与旧实现同线程，不新增并发面）
    private func analyzeWindow(_ window: [Float]) {
        guard let buffer = Self.makePCMBuffer(samples: window, sampleRate: lastSampleRate) else { return }
        guard let dsp = dspExtractor else { return }

        let features = dsp.process(buffer: buffer)

        let usesGate = instrument.usesSoundGate
        let gatePassed = usesGate ? (pipaGate?.isPipaRecent(within: gateValidityWindow) ?? false) : true
        let pipaProb = pipaScoreValue
        let hasSound = features.rms > soundFloor

        // 诊断日志（节流到约每秒一条）：真机排障时在 Xcode 控制台即可看完整链路状态
        analysisCounter += 1
        if analysisCounter % 12 == 1 {
            print("🎚 [Tuner] #\(analysisCounter) rms=\(String(format: "%.4f", features.rms)) gate=\(gatePassed ? "✅" : "❌") pipa=\(String(format: "%.2f", pipaProb)) pitch=\(String(format: "%.1f", features.pitchHz)) instrument=\(instrument.rawValue)")
        }

        // 1️⃣ 安静：不产生任何反馈，交给显示超时清理
        guard hasSound else {
            Task { @MainActor in self.checkDisplayTimeout() }
            return
        }

        // 2️⃣ 有声但不是琵琶声（判门未过）：提示继续聆听
        guard gatePassed else {
            let hint = String(format: L("正在聆听…请弹奏%@"), L(instrument.title))
            Task { @MainActor in
                self.tuningMessage = hint
                self.checkDisplayTimeout()
            }
            return
        }

        // 3️⃣ 判门通过但测不到音高：与「没听到声音」区分开，便于定位问题
        var detected: Double? = features.pitchHz > 0 ? Double(features.pitchHz) : nil
        if detected == nil {
            let detector = PitchDetector(sampleRate: lastSampleRate,
                                         bufferSize: analysisWindowSize,
                                         targetFrequencies: instrument.strings.map(\.frequency))
            detected = detector.detectPitch(from: buffer)
        }
        guard let freq = detected else {
            let detectedHint = String(format: L("已检测到%@声，正在分析音高…"), L(instrument.title))
            let listeningHint = String(format: L("正在聆听…请弹奏%@"), L(instrument.title))
            let gateHint = pipaProb >= 0.35 ? detectedHint : listeningHint
            Task { @MainActor in
                self.tuningMessage = gateHint
            }
            return
        }

        Task { @MainActor in
            self.processPitch(freq)
        }
    }

    // MARK: - Pitch Processing
    private func processPitch(_ detectedFreq: Double) {
        guard detectedFreq > 0 else {
            return
        }

        // 更新检测时间
        lastDetectionTime = Date()
        lastValidFrequency = detectedFreq

        frequency = detectedFreq

        // 找到最接近的空弦音（含八度容错）
        guard let match = matchString(for: detectedFreq) else {
            // 音高落在当前乐器空弦范围之外：只显示频率，不高亮任何弦
            detectedNote = "—"
            centOffset = 0
            isTuned = false
            tuningMessage = L("请弹奏琴弦")
            return
        }

        // 同一根弦连续命中 stableThreshold 次才切换高亮，抑制谐波/八度抖动
        let stable = match.string.id == lastCandidateName ? stableCount + 1 : 1
        stableCount = stable
        lastCandidateName = match.string.id

        guard stable >= stableThreshold else { return }

        detectedNote = match.string.id

        // 计算音分偏差 (cents)
        // cents = 1200 * log2(detectedFreq / targetFreq)
        // 注意 targetFreq 用八度校正后的目标，八度误判时音分才不会飞出量程
        centOffset = match.cents

        // 判断是否准确（±10 cents 内算准）
        isTuned = abs(centOffset) < 10

        // 置信度：越接近标准音越高（驱动界面三颗圆点）
        confidence = max(0, min(1, 1 - abs(centOffset) / 50))

        // 更新提示信息
        updateTuningMessage()
    }

    /// 检查显示超时（只有在长时间没有检测到声音时才清除）
    private func checkDisplayTimeout() {
        guard let lastTime = lastDetectionTime else { return }

        let timeSinceLastDetection = Date().timeIntervalSince(lastTime)
        if timeSinceLastDetection > displayTimeout {
            resetDisplay()
        }
    }

    /// 在当前乐器的空弦里找最接近的匹配。依次考察原频率、低八度、高八度三种目标：
    /// 拨弦声谐波丰富，自相关偶发八度误判，八度候选保证误判时仍落到正确的弦上。
    private func matchString(for freq: Double) -> StringMatch? {
        var best: StringMatch?
        for string in instrument.strings {
            for multiplier in [1.0, 0.5, 2.0] {
                let target = string.frequency * multiplier
                let cents = 1200 * log2(freq / target)
                guard abs(cents) <= maxCentsDeviation else { continue }
                let score = abs(cents) + (multiplier == 1.0 ? 0 : octavePenalty)
                if best == nil || score < best!.score {
                    best = StringMatch(string: string, targetFrequency: target, cents: cents, score: score)
                }
            }
        }
        return best
    }

    private func updateTuningMessage() {
        if isTuned {
            tuningMessage = L("✓ 音准很好！")
        } else if centOffset > 10 {
            tuningMessage = L("再调低一点 ↓")
        } else if centOffset < -10 {
            tuningMessage = L("再调高一点 ↑")
        } else {
            tuningMessage = L("请弹奏琴弦")
        }
    }

    private func resetDisplay() {
        detectedNote = "—"
        frequency = 0.0
        centOffset = 0.0
        isTuned = false
        confidence = 0.0
        lastCandidateName = nil
        stableCount = 0
        tuningMessage = L("请弹奏琴弦")
    }

    // MARK: - Waveform Update

    /// 更新波形数据（入参为回调内拷贝的单声道样本，不再直接读 AVAudioPCMBuffer）
    private func updateWaveform(samples: [Float]) {
        let frameLength = samples.count
        guard frameLength > 0 else { return }

        // 计算 RMS 振幅等级
        var sum: Float = 0.0
        for s in samples {
            sum += s * s
        }
        amplitudeLevel = sqrt(sum / Float(frameLength))

        // 琵琶声检测阈值（过滤微弱声音和噪声）
        guard amplitudeLevel > 0.02 else {
            // 能量太低，逐渐衰减波形而不是突然清零
            waveformData = waveformData.map { $0 * 0.8 }
            return
        }

        // 计算峰值因子（琵琶声的特征）
        var peak: Float = 0.0
        for s in samples {
            let absValue = abs(s)
            if absValue > peak {
                peak = absValue
            }
        }
        let peakFactor = peak / (amplitudeLevel + 0.0001)

        // 峰值因子检测：琵琶声通常在 3-10 之间
        guard peakFactor > 2.5 && peakFactor < 15.0 else {
            // 不是琵琶声，逐渐衰减
            waveformData = waveformData.map { $0 * 0.85 }
            return
        }

        // 降采样到 100 个点（用于波形显示）
        let step = max(1, frameLength / 100)

        // 找出最大振幅用于归一化
        var maxAmp: Float = 0.0001 // 避免除零
        for i in stride(from: 0, to: frameLength, by: step) {
            let amp = abs(samples[i])
            if amp > maxAmp {
                maxAmp = amp
            }
        }

        // 归一化并采样（降低放大倍数，减少闪烁）
        var newWaveform: [Float] = []
        newWaveform.reserveCapacity(100)
        for i in stride(from: 0, to: frameLength, by: step) {
            // 归一化到 -1.0 到 1.0 范围，放大 1.5 倍（之前是 2.0）
            let normalized = (samples[i] / maxAmp) * 1.5
            newWaveform.append(min(1.0, max(-1.0, normalized)))
        }

        // 确保正好 100 个点
        while newWaveform.count < 100 {
            newWaveform.append(0)
        }
        if newWaveform.count > 100 {
            newWaveform = Array(newWaveform.prefix(100))
        }

        // 平滑处理：与之前的波形混合（减少闪烁）
        if waveformData.count == newWaveform.count {
            for i in 0..<waveformData.count {
                waveformData[i] = waveformData[i] * 0.6 + newWaveform[i] * 0.4
            }
        } else {
            waveformData = newWaveform
        }
    }

    // MARK: - 工具：缓冲 → 单声道样本 / 样本 → 缓冲

    /// 把任意 PCM 缓冲混合成单声道 Float 样本（float32 / int16 / int32 通吃）
    private nonisolated static func monoSamples(from buffer: AVAudioPCMBuffer) -> [Float]? {
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return nil }

        let channelCount = max(Int(buffer.format.channelCount), 1)
        var mono = [Float](repeating: 0, count: frameCount)

        switch buffer.format.commonFormat {
        case .pcmFormatFloat32:
            guard let data = buffer.floatChannelData else { return nil }
            for channel in 0..<channelCount {
                let source = data[channel]
                for i in 0..<frameCount { mono[i] += source[i] }
            }
        case .pcmFormatInt16:
            guard let data = buffer.int16ChannelData else { return nil }
            for channel in 0..<channelCount {
                let source = data[channel]
                for i in 0..<frameCount { mono[i] += Float(source[i]) / 32768 }
            }
        case .pcmFormatInt32:
            guard let data = buffer.int32ChannelData else { return nil }
            for channel in 0..<channelCount {
                let source = data[channel]
                for i in 0..<frameCount { mono[i] += Float(source[i]) / 2147483648 }
            }
        default:
            return nil
        }

        if channelCount > 1 {
            let scale = 1 / Float(channelCount)
            for i in 0..<frameCount { mono[i] *= scale }
        }
        return mono
    }

    /// 用固定窗长的样本重建一个标准格式的 AVAudioPCMBuffer，供现有检测器使用
    private nonisolated static func makePCMBuffer(samples: [Float], sampleRate: Double) -> AVAudioPCMBuffer? {
        let rate = sampleRate > 0 ? sampleRate : 48000.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return nil }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        guard let destination = buffer.floatChannelData?[0] else { return nil }
        for (index, sample) in samples.enumerated() {
            destination[index] = sample
        }
        return buffer
    }
}
