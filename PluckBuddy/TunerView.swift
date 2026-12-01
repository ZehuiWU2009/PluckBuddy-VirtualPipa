//
//  TunerView.swift
//  PluckBuddy
//
// Created by Zehui Wu (吴泽荟) on 2026/7/15.
//

import SwiftUI

struct TunerView: View {
    @StateObject private var viewModel = TunerViewModel()

    @Environment(\.horizontalSizeClass) private var sizeClass
    private var s: CGFloat { AdaptiveLayout.scale(for: sizeClass) }

    var body: some View {
        VStack(spacing: 12) {
            // 顶部：乐器切换 + 状态 + 波形 + 实时频率
            VStack(spacing: 10) {
                HStack {
                    Text(L("请依次调整每根弦"))
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Spacer()
                }
                .padding(.horizontal)

                // 原来的「琵琶 / 通用」开关换成乐器切换，空弦跟着一起换
                InstrumentSelector(selection: $viewModel.instrument)

                statusRow

                // 实时波形显示
                WaveformView(amplitudes: viewModel.waveformData)
                    .frame(height: 72)
                    .padding(.horizontal)

                if viewModel.frequency > 0 {
                    HStack(spacing: 8) {
                        Text(String(format: "%.1f Hz", viewModel.frequency))
                            .font(.title3.monospacedDigit())
                            .foregroundStyle(.primary)

                        // 置信度指示器
                        HStack(spacing: 2) {
                            ForEach(0..<3) { index in
                                Circle()
                                    .fill(viewModel.confidence > Double(index) * 0.33 ? Color.green : Color.gray.opacity(0.3))
                                    .frame(width: 6, height: 6)
                            }
                        }
                    }
                }
            }
            .padding(.top, 8)

            // 空弦：四到六弦乐器竖排指示条，古筝 21 弦换成网格。
            // 古筝格子矮，和下面的读数提示拼成一组居中；竖条高，自己居中。
            if viewModel.instrument == .guzheng {
                Spacer(minLength: 0)
                guzhengGrid
                bottomHints
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                fourStringRow
                Spacer(minLength: 0)
                bottomHints
            }
        }
        .navigationTitle(L("智能调音"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.startListening()
        }
        .onDisappear {
            viewModel.stopListening()
        }
        .onChange(of: viewModel.isTuned) { oldValue, newValue in
            if !oldValue && newValue {
                let generator = UINotificationFeedbackGenerator()
                generator.notificationOccurred(.success)
            }
        }
    }

    /// 底部读数：调音提示 + 音分偏差
    private var bottomHints: some View {
        VStack(spacing: 10) {
            Text(viewModel.tuningMessage)
                .font(.title3)
                .fontWeight(.medium)
                .multilineTextAlignment(.center)
                .foregroundStyle(viewModel.isTuned ? .green : .primary)
                .animation(.easeInOut, value: viewModel.tuningMessage)

            if viewModel.frequency > 0 {
                Text(String(format: "%+.0f cents", viewModel.centOffset))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(
                        abs(viewModel.centOffset) < 5 ? .green :
                        abs(viewModel.centOffset) < 15 ? .orange : .red
                    )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    /// 状态行：琵琶看判门，其余乐器显示当前定弦
    @ViewBuilder
    private var statusRow: some View {
        HStack(spacing: 6) {
            if viewModel.instrument.usesSoundGate {
                // ✅ CoreML 判门状态：让「先判琵琶声、再判音高」可见
                Image(systemName: viewModel.pipaSoundDetected ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right")
                    .foregroundStyle(viewModel.pipaSoundDetected ? Color.green : Color.gray)
                Text(viewModel.pipaSoundDetected ? L("已检测到琵琶声") : (viewModel.pipaGateAvailable ? L("聆听中…等待琵琶声") : L("模型未加载，已降级")))
                    .font(.caption)
                    .foregroundStyle(viewModel.pipaSoundDetected ? Color.green : (viewModel.pipaGateAvailable ? Color.secondary : Color.orange))

                // 判门概率：调音没反馈时用于区分「没听到琵琶声」和「听到了但音高没测到」
                if viewModel.pipaGateAvailable {
                    Text(String(format: L("琵琶概率 %.0f%%"), viewModel.pipaScoreValue * 100))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            } else {
                // 其余乐器不判门，这一行改成定弦速览，省掉一块空白
                Image(systemName: "tuningfork")
                    .foregroundStyle(.secondary)
                Text(L("定弦") + " " + viewModel.instrument.tuningSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

    /// 四到六弦乐器：从左到右一根一列。
    /// 四根弦时保持原来的宽间距 28，给挂在指示条左侧的刻度数字留位；
    /// 五根弦的班卓琴和六根弦的吉他把指示条收成紧凑版，间距压到 10，
    /// 否则 6 × 52 + 5 × 28 超过 393pt 的手机宽度。
    private var fourStringRow: some View {
        let compact = viewModel.instrument.strings.count > 4

        return HStack(spacing: compact ? 18 : 28) {
            Spacer(minLength: 0)

            ForEach(viewModel.instrument.strings) { string in
                let isActive = viewModel.detectedNote == string.id

                StringTuner(
                    stringName: string.localizedName,
                    note: string.displayNote,
                    frequency: string.frequency,
                    isActive: isActive,
                    centOffset: isActive ? viewModel.centOffset : 0,
                    isTuned: isActive && viewModel.isTuned,
                    compact: compact
                )
            }

            Spacer(minLength: 0)
        }
    }

    /// 古筝 21 弦：一排 7 格、共三排，从高音到低音。格子小，只放音名和弦序，
    /// 指针和音分交给下面那组提示，不再给每根弦都画一条指示条。
    private var guzhengGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 7), spacing: 5) {
            ForEach(viewModel.instrument.strings) { string in
                let isActive = viewModel.detectedNote == string.id
                let tint: Color = isActive ? (viewModel.isTuned ? .green : .blue) : .gray

                VStack(spacing: 1) {
                    Text(string.displayNote)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isActive ? Color.white : Color.primary)
                    Text(string.localizedName)
                        .font(.system(size: 8))
                        .foregroundStyle(isActive ? Color.white.opacity(0.85) : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(isActive ? tint : Color.gray.opacity(0.12))
                )
                .animation(.easeInOut(duration: 0.15), value: isActive)
            }
        }
        .padding(.horizontal)
    }
}

// MARK: - Instrument Selector（乐器切换）

/// 六件乐器的分段控件。六个名字塞不进一行——「尤克里里」四个字在窄屏上
/// 会挤没——所以排成两行三列，整体装在一块圆角磨砂板里。
/// 用自定义实现而不是 Picker(.segmented)：系统分段控件不能换行，也不能用渐变强调色。
struct InstrumentSelector: View {
    @Binding var selection: PluckInstrument

    @Namespace private var namespace
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var s: CGFloat { AdaptiveLayout.scale(for: sizeClass) }

    var body: some View {
        VStack(spacing: 2 * s) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 2 * s) {
                    ForEach(0..<3, id: \.self) { column in
                        let instrument = PluckInstrument.allCases[row * 3 + column]
                        let isSelected = instrument == selection

                        Text(L(instrument.title))
                            .font(.system(size: 13 * s, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? Color.white : Color.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7 * s)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(LinearGradient(colors: [.blue, .cyan],
                                                             startPoint: .leading,
                                                             endPoint: .trailing))
                                        .matchedGeometryEffect(id: "instrumentPill", in: namespace)
                                }
                            }
                            .contentShape(Capsule())
                            .onTapGesture {
                                guard instrument != selection else { return }
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                    selection = instrument
                                }
                            }
                            .accessibilityLabel(Text(L(instrument.title)))
                            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
            }
        }
        .padding(3 * s)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16 * s))
        .overlay(
            RoundedRectangle(cornerRadius: 16 * s)
                .stroke(.white.opacity(0.4), lineWidth: 0.5)
        )
        .padding(.horizontal)
    }
}

// MARK: - Waveform View (升级为频谱分析器)
struct WaveformView: View {
    let amplitudes: [Float]
    
    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                guard !amplitudes.isEmpty else { return }
                
                let width = size.width
                let height = size.height
                
                // 绘制背景渐变
                let backgroundGradient = Gradient(colors: [
                    Color.blue.opacity(0.1),
                    Color.cyan.opacity(0.05)
                ])
                context.fill(
                    Path(CGRect(origin: .zero, size: size)),
                    with: .linearGradient(
                        backgroundGradient,
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: 0, y: height)
                    )
                )
                
                // 绘制柱状频谱
                let barCount = amplitudes.count
                let barWidth = width / CGFloat(barCount)
                let spacing: CGFloat = 1
                
                for (index, amplitude) in amplitudes.enumerated() {
                    let x = CGFloat(index) * barWidth
                    
                    // 归一化振幅（0-1）
                    let normalizedAmp = min(1.0, abs(amplitude))
                    let barHeight = CGFloat(normalizedAmp) * height * 0.95
                    
                    // 根据振幅计算颜色（从绿色到黄色到红色）
                    let color: Color
                    if normalizedAmp < 0.3 {
                        color = .green
                    } else if normalizedAmp < 0.6 {
                        color = .yellow
                    } else {
                        color = .orange
                    }
                    
                    // 绘制柱状条
                    let barRect = CGRect(
                        x: x,
                        y: height - barHeight,
                        width: barWidth - spacing,
                        height: barHeight
                    )
                    
                    // 渐变填充
                    let gradient = Gradient(colors: [
                        color,
                        color.opacity(0.3)
                    ])
                    context.fill(
                        Path(roundedRect: barRect, cornerRadius: 2),
                        with: .linearGradient(
                            gradient,
                            startPoint: CGPoint(x: barRect.midX, y: barRect.maxY),
                            endPoint: CGPoint(x: barRect.midX, y: barRect.minY)
                        )
                    )
                    
                    // 顶部高光点
                    if normalizedAmp > 0.1 {
                        let dotRect = CGRect(
                            x: x + (barWidth - spacing) / 2 - 2,
                            y: height - barHeight - 3,
                            width: 4,
                            height: 4
                        )
                        context.fill(
                            Path(ellipseIn: dotRect),
                            with: .color(.white.opacity(0.8))
                        )
                    }
                }
                
                // 绘制中心参考线
                let midY = height / 2
                context.stroke(
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: midY))
                        path.addLine(to: CGPoint(x: width, y: midY))
                    },
                    with: .color(.white.opacity(0.2)),
                    style: StrokeStyle(lineWidth: 1, dash: [5, 5])
                )
            }
        }
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.8), Color.blue.opacity(0.3)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.cyan.opacity(0.3), lineWidth: 1)
        )
        .shadow(color: .cyan.opacity(0.2), radius: 8, y: 4)
    }
}

// MARK: - String Tuner (单根弦的调音指示器)
struct StringTuner: View {
    let stringName: String
    let note: String
    let frequency: Double
    let isActive: Bool
    let centOffset: Double
    let isTuned: Bool
    /// 五弦班卓琴和六弦吉他用紧凑版：整机宽度只有 393pt，
    /// 原来的 52pt 指示条排六根会直接溢出屏幕。
    var compact: Bool = false

    /// 音名圆直径（同时决定整列宽度）
    private var dotSize: CGFloat { compact ? 38 : 56 }
    /// 指示条宽度
    private var barWidth: CGFloat { compact ? 30 : 52 }
    /// 指示条上 / 中 / 下三段高度
    private var upperHeight: CGFloat { compact ? 70 : 105 }
    private var centerHeight: CGFloat { compact ? 34 : 50 }
    private var lowerHeight: CGFloat { compact ? 70 : 105 }
    /// 刻度数字列宽与间距。数字用 overlay 挂在指示条左侧，不参与布局宽度，
    /// 因此指示条能严格与上方音名圆同轴居中。
    private var scaleWidth: CGFloat { compact ? 20 : 22 }
    private var scaleGap: CGFloat { compact ? 3 : 5 }

    private var barHeight: CGFloat { upperHeight + centerHeight + lowerHeight }

    var body: some View {
        VStack(spacing: compact ? 6 : 12) {
            // 弦名标签：子弦 / 中弦 / 老弦 / 缠弦，或第 N 弦
            Text(stringName)
                .font(compact ? .caption2 : .caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            // 音名
            Text(note)
                .font(.system(size: compact ? 18 : 24, weight: .bold))
                .foregroundStyle(isActive ? (isTuned ? .green : .primary) : .secondary)
                .frame(width: dotSize, height: dotSize)
                .background(
                    Circle()
                        .fill(isActive ? Color.blue.opacity(0.1) : Color.gray.opacity(0.05))
                        .overlay(
                            Circle()
                                .stroke(isActive ? (isTuned ? Color.green : Color.blue) : Color.gray.opacity(0.3), lineWidth: 2)
                        )
                )
                .scaleEffect(isActive ? 1.1 : 1.0)
                .animation(.spring(response: 0.3), value: isActive)

            // 竖向音准指示器（与上方音名圆同轴）
            indicatorBar
                .frame(width: barWidth)
                .overlay(alignment: .leading) {
                    scaleLabels
                        .frame(width: scaleWidth, height: barHeight)
                        .offset(x: -(scaleWidth + scaleGap))
                }

            // 频率标签
            Text(String(format: "%.1f Hz", frequency))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    // MARK: - 指示条

    private var indicatorBar: some View {
        VStack(spacing: 0) {
            // 偏高区域
            Rectangle()
                .fill(Color.red.opacity(0.1))
                .frame(width: barWidth, height: upperHeight)
                .overlay(alignment: .top) {
                    Text(L("高"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
                .overlay { tickLines }

            // 准确区域
            Rectangle()
                .fill(Color.green.opacity(0.25))
                .frame(width: barWidth, height: centerHeight)
                .overlay {
                    Text("✓")
                        .font(compact ? .body : .title2)
                        .foregroundStyle(.green)
                }

            // 偏低区域
            Rectangle()
                .fill(Color.red.opacity(0.1))
                .frame(width: barWidth, height: lowerHeight)
                .overlay(alignment: .bottom) {
                    Text(L("低"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 4)
                }
                .overlay { tickLines }
        }
        .clipShape(RoundedRectangle(cornerRadius: compact ? 7 : 10))
        .overlay(alignment: .center) {
            // 指针箭头
            if isActive {
                Image(systemName: "arrowtriangle.right.fill")
                    .foregroundStyle(isTuned ? .green : .red)
                    .font(.system(size: compact ? 12 : 16))
                    .shadow(color: .black.opacity(0.4), radius: 3)
                    .offset(y: calculateArrowOffset(cents: centOffset))
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: centOffset)
            }
        }
    }

    /// 刻度线
    private var tickLines: some View {
        VStack(spacing: 0) {
            ForEach(0..<5) { i in
                Divider()
                    .background(Color.gray.opacity(0.3))
                if i < 4 {
                    Spacer()
                }
            }
        }
    }

    /// 左侧刻度数字。按指示条三段的分界线精确定位，不再用等分 Spacer，
    /// 避免 "+50" 这类文字被压窄后换行（原来会拆成 "+5 0"）。
    private var scaleLabels: some View {
        ZStack {
            Text("+50")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .offset(y: -(barHeight / 2 - 9))

            Text("+25")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .offset(y: -(barHeight / 4))

            Text("0")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.green)
                .frame(maxWidth: .infinity, alignment: .trailing)

            Text("-25")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .offset(y: barHeight / 4)

            Text("-50")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .offset(y: barHeight / 2 - 9)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .allowsTightening(true)
    }

    /// 计算箭头位置偏移
    /// cents 范围：-50 到 +50，对应 ±半个指示条高度
    private func calculateArrowOffset(cents: Double) -> CGFloat {
        let clampedCents = max(-50, min(50, cents))
        // 负值表示偏低（箭头向下），正值表示偏高（箭头向上）
        return CGFloat(-clampedCents) * (barHeight / 2 / 50)
    }
}

#Preview {
    NavigationStack {
        TunerView()
    }
}

