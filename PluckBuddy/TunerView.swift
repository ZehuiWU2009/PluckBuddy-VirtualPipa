//
//  TunerView.swift
//  PluckBuddy
//
// Created by Zehui Wu (吴泽荟) on 2026/7/15.
//

import SwiftUI

/// 一根空弦指示器的全部尺寸。两个屏幕档位显式传值，不再在视图内部硬编码。
struct StringTunerMetrics {
    let dotSize: CGFloat
    let barWidth: CGFloat
    let upperHeight: CGFloat
    let centerHeight: CGFloat
    let lowerHeight: CGFloat
    let stackSpacing: CGFloat
    /// 弦名 → 音名圆：比其它间隙大，让弦名离开圆点一点
    let nameGap: CGFloat
    /// 音名圆 → 指示条：留出一行空白，圆点和竖条不再贴在一起
    let noteGap: CGFloat
    let nameSize: CGFloat
    let noteSize: CGFloat
    let frequencySize: CGFloat
    /// 频率行宽度：比音名圆略宽，保证 "196.0 Hz" 不截断，同时不挤到相邻列
    let frequencyWidth: CGFloat
    /// 弦名标签宽度：普通/紧凑档取各自 frequencyWidth，古筝 strip 档取 cellWidth - 4
    let nameWidth: CGFloat
    let showScaleLabels: Bool

    /// 同一档位去掉左侧刻度（列数多、横向吃紧时用）。
    func withoutScaleLabels() -> StringTunerMetrics {
        StringTunerMetrics(
            dotSize: dotSize,
            barWidth: barWidth,
            upperHeight: upperHeight,
            centerHeight: centerHeight,
            lowerHeight: lowerHeight,
            stackSpacing: stackSpacing,
            nameGap: nameGap,
            noteGap: noteGap,
            nameSize: nameSize,
            noteSize: noteSize,
            frequencySize: frequencySize,
            frequencyWidth: frequencyWidth,
            nameWidth: nameWidth,
            showScaleLabels: false
        )
    }
}

/// 五个固定槽位的两套高度档位。固定和恒小于屏幕高度，剩余量只由一个弹性 spacer 吸收。
struct TunerProfile {
    let short: Bool

    let topPad: CGFloat
    let guidanceHeight: CGFloat
    let gapAfterGuidance: CGFloat
    let measurementHeight: CGFloat
    let gapBeforeStrings: CGFloat
    let stringsHeight: CGFloat
    let gapAfterStrings: CGFloat
    let hintHeight: CGFloat
    let gapAfterHint: CGFloat
    let selectorHeight: CGFloat
    let bottomPad: CGFloat

    let measurementSpacing: CGFloat
    let statusHeight: CGFloat
    let waveformHeight: CGFloat
    let frequencyHeight: CGFloat
    let hintSpacing: CGFloat
    let captionHeight: CGFloat

    let regular: StringTunerMetrics
    let compact: StringTunerMetrics
    let strip: StringTunerMetrics
    let regularColumnSpacing: CGFloat
    let compactColumnSpacing: CGFloat
    let stripCellWidth: CGFloat
    let stripSpacing: CGFloat

    var fixedTotal: CGFloat {
        topPad + guidanceHeight + gapAfterGuidance + measurementHeight
        + gapBeforeStrings + stringsHeight + gapAfterStrings + hintHeight
        + gapAfterHint + selectorHeight + bottomPad
    }

    /// 需要永久说明行的乐器（尤克里里回绕弦、班卓琴短共鸣弦、曼陀林双弦），
    /// 竖条缩短一截给 H3 底部的说明行让位；其余乐器仍用完整竖条高度。
    var regularWithCaption: StringTunerMetrics {
        let shrink: CGFloat = short ? 10 : 8
        return StringTunerMetrics(
            dotSize: regular.dotSize,
            barWidth: regular.barWidth,
            upperHeight: regular.upperHeight - shrink,
            centerHeight: regular.centerHeight,
            lowerHeight: regular.lowerHeight - shrink,
            stackSpacing: regular.stackSpacing,
            nameGap: regular.nameGap,
            noteGap: regular.noteGap,
            nameSize: regular.nameSize,
            noteSize: regular.noteSize,
            frequencySize: regular.frequencySize,
            frequencyWidth: regular.frequencyWidth,
            nameWidth: regular.nameWidth,
            showScaleLabels: regular.showScaleLabels
        )
    }

    static let normal = TunerProfile(
        short: false,
        topPad: 8, guidanceHeight: 26, gapAfterGuidance: 4,
        measurementHeight: 134, gapBeforeStrings: 16, stringsHeight: 308,
        gapAfterStrings: 20, hintHeight: 64, gapAfterHint: 20,
        selectorHeight: 104, bottomPad: 8,
        measurementSpacing: 6, statusHeight: 16, waveformHeight: 78,
        frequencyHeight: 28, hintSpacing: 10, captionHeight: 16,
        regular: StringTunerMetrics(dotSize: 44, barWidth: 44, upperHeight: 86, centerHeight: 23,
                                    lowerHeight: 86, stackSpacing: 7, nameGap: 12, noteGap: 16,
                                    nameSize: 14, noteSize: 24,
                                    frequencySize: 13, frequencyWidth: 56, nameWidth: 56, showScaleLabels: true),
        compact: StringTunerMetrics(dotSize: 38, barWidth: 30, upperHeight: 74, centerHeight: 20,
                                    lowerHeight: 74, stackSpacing: 5, nameGap: 10, noteGap: 12,
                                    nameSize: 14, noteSize: 18,
                                    frequencySize: 12, frequencyWidth: 48, nameWidth: 48, showScaleLabels: false),
        strip: StringTunerMetrics(dotSize: 38, barWidth: 30, upperHeight: 70, centerHeight: 20,
                                  lowerHeight: 70, stackSpacing: 5, nameGap: 6, noteGap: 10,
                                  nameSize: 11, noteSize: 17,
                                  frequencySize: 11, frequencyWidth: 44, nameWidth: 48, showScaleLabels: false),
        regularColumnSpacing: 28, compactColumnSpacing: 12,
        stripCellWidth: 52, stripSpacing: 8
    )

    static let short = TunerProfile(
        short: true,
        topPad: 4, guidanceHeight: 22, gapAfterGuidance: 4,
        measurementHeight: 104, gapBeforeStrings: 8, stringsHeight: 200,
        gapAfterStrings: 6, hintHeight: 52, gapAfterHint: 6,
        selectorHeight: 104, bottomPad: 4,
        measurementSpacing: 4, statusHeight: 16, waveformHeight: 60,
        frequencyHeight: 20, hintSpacing: 6, captionHeight: 16,
        regular: StringTunerMetrics(dotSize: 36, barWidth: 36, upperHeight: 48, centerHeight: 17,
                                    lowerHeight: 48, stackSpacing: 5, nameGap: 9, noteGap: 12,
                                    nameSize: 13, noteSize: 20,
                                    frequencySize: 12, frequencyWidth: 52, nameWidth: 52, showScaleLabels: true),
        compact: StringTunerMetrics(dotSize: 32, barWidth: 24, upperHeight: 46, centerHeight: 14,
                                    lowerHeight: 46, stackSpacing: 3, nameGap: 7, noteGap: 10,
                                    nameSize: 11, noteSize: 16,
                                    frequencySize: 11, frequencyWidth: 48, nameWidth: 48, showScaleLabels: false),
        strip: StringTunerMetrics(dotSize: 32, barWidth: 24, upperHeight: 38, centerHeight: 14,
                                  lowerHeight: 38, stackSpacing: 3, nameGap: 5, noteGap: 8,
                                  nameSize: 10, noteSize: 15,
                                  frequencySize: 9, frequencyWidth: 38, nameWidth: 42, showScaleLabels: false),
        regularColumnSpacing: 28, compactColumnSpacing: 10,
        stripCellWidth: 46, stripSpacing: 8
    )

    static func make(short: Bool) -> TunerProfile { short ? .short : .normal }
}

struct TunerView: View {
    @StateObject private var viewModel = TunerViewModel()

    /// 屏幕物理宽度。导航容器在某些系统状态下会给出比屏幕宽十几 pt 的宽度，
    /// 整页按更宽的宽度排版、右侧一截被窗口裁掉（选择器右边距消失、波形顶到边）。
    /// 用屏幕宽度兜底，页面永远不会超出可视区域。
    private static let screenWidth: CGFloat = {
        let widths = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .map { $0.screen.bounds.width }
        return widths.max() ?? 0
    }()

    var body: some View {
        GeometryReader { geo in
            // 容器比屏幕宽时按屏幕宽排版，否则用实际宽度。
            let pageWidth = TunerView.screenWidth > 0
                ? min(geo.size.width, TunerView.screenWidth)
                : geo.size.width
            let profile = TunerProfile.make(short: geo.size.height < 620)
            // 唯一的弹性高度：只吃屏幕余量，不吃实时数据；下限为 0，永不为负。
            let elastic = max(0, geo.size.height - profile.fixedTotal)

            VStack(spacing: 0) {
                Color.clear.frame(height: profile.topPad)

                // ① 引导：钉在左上角
                guidance
                    .frame(height: profile.guidanceHeight, alignment: .topLeading)

                Color.clear.frame(height: profile.gapAfterGuidance)

                // ② 实时测量：状态行 / 波形 / 频率行，三行永远占位
                measurement(profile: profile)
                    .frame(height: profile.measurementHeight)

                Color.clear.frame(height: elastic)
                Color.clear.frame(height: profile.gapBeforeStrings)

                // ③ 空弦：单块固定高度的槽位；古筝用内部横滑条
                stringsArea(profile: profile, width: pageWidth)
                    .frame(height: profile.stringsHeight)

                Color.clear.frame(height: profile.gapAfterStrings)

                // ④ 调音提示：文案和音分胶囊永远占位
                bottomHints(profile: profile)
                    .frame(height: profile.hintHeight)

                Color.clear.frame(height: profile.gapAfterHint)

                // ⑤ 乐器选择：2 行 × 4 列，44pt 点击区不缩放
                InstrumentSelector(selection: $viewModel.instrument)
                    .frame(height: profile.selectorHeight, alignment: .center)

                Color.clear.frame(height: profile.bottomPad)
            }
            .frame(width: pageWidth, alignment: .top)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .navigationTitle(L("智能调音"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // 系统权限弹窗会把导航推入动画劈成两半。未授权时先等转场结束，
            // 到页面站稳了再请求；已授权时无需等待，避免拨弦后没有反馈。
            if AudioManager.needsMicrophonePermissionPrompt() {
                try? await Task.sleep(nanoseconds: 800_000_000)
            }
            guard !Task.isCancelled else { return }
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

    // MARK: - ① 引导

    private var guidance: some View {
        Text(String(format: L("请依次调整%@的每根弦"), L(viewModel.instrument.title)))
            .font(.headline)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - ② 实时测量

    private func measurement(profile: TunerProfile) -> some View {
        VStack(spacing: profile.measurementSpacing) {
            statusRow
                .frame(height: profile.statusHeight, alignment: .center)

            WaveformView(amplitudes: viewModel.waveformData)
                .frame(height: profile.waveformHeight)
                .padding(.horizontal, -8)

            HStack(spacing: 8) {
                Text(viewModel.frequency > 0
                     ? String(format: "%.1f Hz", viewModel.frequency)
                     : "— Hz")
                    .font(.title3.monospacedDigit())
                    .foregroundStyle(viewModel.frequency > 0 ? .primary : .secondary)
                    .frame(width: 104, alignment: .leading)

                HStack(spacing: 2) {
                    ForEach(0..<3) { index in
                        Circle()
                            .fill(viewModel.frequency > 0 && viewModel.confidence > Double(index) * 0.33
                                  ? Color.green : Color.gray.opacity(0.3))
                            .frame(width: 6, height: 6)
                    }
                }
            }
            .frame(height: profile.frequencyHeight, alignment: .center)
        }
        .padding(.horizontal)
    }

    private var statusRow: some View {
        HStack(spacing: 6) {
            Image(systemName: "tuningfork")
                .foregroundStyle(.secondary)
            Text(L("定弦") + " " + viewModel.instrument.tuningSummary)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    // MARK: - ③ 空弦槽位

    @ViewBuilder
    private func stringsArea(profile: TunerProfile, width: CGFloat) -> some View {
        let strings = viewModel.instrument.strings

        if viewModel.instrument == .guzheng {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: true) {
                    HStack(spacing: profile.stripSpacing) {
                        ForEach(strings) { string in
                            stringTuner(for: string, metrics: profile.strip)
                                .frame(width: profile.stripCellWidth)
                        }
                    }
                    .padding(.horizontal, profile.stripSpacing)
                }
                .frame(height: profile.stringsHeight - profile.captionHeight)

                caption(L("左右滑动查看 21 根弦"), profile: profile)
            }
        } else {
            // 档位按「列宽 + 实际可用宽度」决定：一列的宽度由弦名/频率标签（56）撑开，
            // 不是由竖条宽度决定。放得下就用普通档（竖条 44pt 宽、更长），
            // 5 列时自动收紧列间距，6 列（吉他）才降到紧凑档。
            let columns = strings.count
            let columnWidth = max(profile.regular.barWidth,
                                  profile.regular.nameWidth,
                                  profile.regular.frequencyWidth)
            let sideMargin: CGFloat = 56
            let fitSpacing = (width - sideMargin - CGFloat(columns) * columnWidth)
                / CGFloat(max(1, columns - 1))
            let compact = fitSpacing < 8
            let needsCaption = caption(for: viewModel.instrument) != nil
            let baseMetrics = compact ? profile.compact
                : (needsCaption ? profile.regularWithCaption : profile.regular)
            // 列间距被压到 27pt 以下时刻度会压到相邻列，5 列以上直接不显示刻度
            let hideScaleLabels = !compact && (columns > 4 || fitSpacing < 27)
            let metrics = hideScaleLabels ? baseMetrics.withoutScaleLabels() : baseMetrics
            let columnSpacing = compact
                ? profile.compactColumnSpacing
                : min(profile.regularColumnSpacing, fitSpacing.rounded(.down))
            // 刻度是 overlay、不占列宽，但它确实占视觉宽度。左右对称留出这段空间，
            // 弦列才会真正居中（只留左边会把整组推到偏右）；空间不够时按实际余量收窄。
            let contentWidth = CGFloat(columns) * columnWidth
                + CGFloat(max(0, columns - 1)) * columnSpacing
            let scaleInset = metrics.showScaleLabels
                ? min(StringTuner.scaleLabelInset, max(0, (width - 32 - contentWidth) / 2))
                : 0

            VStack(spacing: 0) {
                HStack(spacing: columnSpacing) {
                    Spacer(minLength: 0)
                    ForEach(strings) { string in
                        stringTuner(for: string, metrics: metrics)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, scaleInset)
                .frame(height: needsCaption ? profile.stringsHeight - profile.captionHeight
                                             : profile.stringsHeight,
                       alignment: .center)

                if let note = caption(for: viewModel.instrument) {
                    caption(note, profile: profile)
                }
            }
        }
    }

    private func stringTuner(for string: TunerString, metrics: StringTunerMetrics) -> StringTuner {
        let isActive = viewModel.detectedNote == string.id
        return StringTuner(
            stringName: string.localizedName,
            note: string.displayNote,
            frequency: string.frequency,
            isActive: isActive,
            centOffset: isActive ? viewModel.centOffset : 0,
            isTuned: isActive && viewModel.isTuned,
            metrics: metrics
        )
    }

    /// 回绕弦 / 短共鸣弦 / 双弦的说明。空格由 H3 永久预留，不随数据出现或消失。
    private func caption(for instrument: PluckInstrument) -> String? {
        switch instrument {
        case .ukulele: return String(format: "%@ · %@", String(format: L("第%d弦"), 4), L("高音弦"))
        case .banjo: return String(format: "%@ · %@", String(format: L("第%d弦"), 5), L("短共鸣弦"))
        case .mandolin: return L("每组为双弦同音")
        default: return nil
        }
    }

    private func caption(_ text: String, profile: TunerProfile) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(height: profile.captionHeight, alignment: .top)
    }

    // MARK: - ④ 调音提示

    private func bottomHints(profile: TunerProfile) -> some View {
        VStack(spacing: profile.hintSpacing) {
            Text(viewModel.tuningMessage)
                .font(.title3)
                .fontWeight(.medium)
                .multilineTextAlignment(.center)
                .foregroundStyle(viewModel.isTuned ? .green : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(height: profile.short ? 24 : 28)
                .animation(.easeInOut, value: viewModel.tuningMessage)

            Text(viewModel.frequency > 0
                 ? String(format: "%+.0f cents", viewModel.centOffset)
                 : "— cents")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(viewModel.frequency <= 0 ? Color.secondary : (
                    abs(viewModel.centOffset) < 5 ? Color.green :
                    abs(viewModel.centOffset) < 15 ? Color.orange : Color.red
                ))
                .padding(.horizontal, 12)
                .frame(minWidth: 84,
                       minHeight: profile.short ? 22 : 26,
                       maxHeight: profile.short ? 22 : 26)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .padding(.horizontal)
    }
}

// MARK: - Instrument Selector（乐器切换）

/// 八件乐器排成两行四列。用 Button 而不是 Text + onTapGesture，VoiceOver 才能读到按钮；
/// 每格 44pt 点击区固定不缩放，选中态同时用渐变、✓ 和粗体表达，不只靠颜色。
struct InstrumentSelector: View {
    @Binding var selection: PluckInstrument

    @Namespace private var namespace
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var s: CGFloat { AdaptiveLayout.scale(for: sizeClass) }

    var body: some View {
        VStack(spacing: 5 * s) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 5 * s) {
                    ForEach(0..<4, id: \.self) { column in
                        let instrument = PluckInstrument.allCases[row * 4 + column]
                        let isSelected = instrument == selection

                        Button {
                            guard instrument != selection else { return }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                selection = instrument
                            }
                        } label: {
                            HStack(spacing: 2) {
                                Text(L(instrument.title))
                                    .font(.system(size: 15 * s, weight: isSelected ? .bold : .regular))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11 * s, weight: .bold))
                                    .frame(width: 12)
                                    .opacity(isSelected ? 1 : 0)
                            }
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity, minHeight: 44)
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
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(L(instrument.title)))
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
            }
        }
        .padding(6 * s)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18 * s, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18 * s)
                .stroke(.white.opacity(0.4), lineWidth: 0.5)
        )
        .padding(.horizontal)
    }
}

// MARK: - Waveform View

struct WaveformView: View {
    let amplitudes: [Float]

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                guard !amplitudes.isEmpty else { return }

                let width = size.width
                let height = size.height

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

                let barCount = amplitudes.count
                let barWidth = width / CGFloat(barCount)
                let spacing: CGFloat = 0.8

                for (index, amplitude) in amplitudes.enumerated() {
                    let x = CGFloat(index) * barWidth
                    let normalizedAmp = min(1.0, abs(amplitude))
                    let barHeight = CGFloat(normalizedAmp) * height * 0.90

                    let color: Color
                    if normalizedAmp < 0.3 {
                        color = .green
                    } else if normalizedAmp < 0.6 {
                        color = .yellow
                    } else {
                        color = .orange
                    }

                    let barRect = CGRect(
                        x: x,
                        y: height - barHeight,
                        width: barWidth - spacing,
                        height: barHeight
                    )

                    let gradient = Gradient(colors: [color, color.opacity(0.3)])
                    context.fill(
                        Path(roundedRect: barRect, cornerRadius: 2),
                        with: .linearGradient(
                            gradient,
                            startPoint: CGPoint(x: barRect.midX, y: barRect.maxY),
                            endPoint: CGPoint(x: barRect.midX, y: barRect.minY)
                        )
                    )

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
    /// 所有尺寸由所属档位显式传入：普通 / 紧凑 / 古筝横滑条共用同一视图。
    let metrics: StringTunerMetrics

    private var dotSize: CGFloat { metrics.dotSize }
    private var barWidth: CGFloat { metrics.barWidth }
    private var upperHeight: CGFloat { metrics.upperHeight }
    private var centerHeight: CGFloat { metrics.centerHeight }
    private var lowerHeight: CGFloat { metrics.lowerHeight }
    private var barHeight: CGFloat { upperHeight + centerHeight + lowerHeight }
    /// 刻度数字挂在指示条左侧的 overlay 里，不占布局宽度。
    private let scaleWidth: CGFloat = 22
    private let scaleGap: CGFloat = 5
    /// 刻度整体占用的左侧宽度（数字宽 + 间距）。列布局需要为它预留空间，
    /// 否则整组弦列会视觉偏左、刻度贴到屏幕边缘。
    static let scaleLabelInset: CGFloat = 27

    var body: some View {
        VStack(spacing: 0) {
            Text(stringName)
                .font(.system(size: metrics.nameSize))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .allowsTightening(true)
                .monospacedDigit()
                .frame(width: metrics.nameWidth, height: metrics.nameSize)

            Color.clear.frame(height: metrics.nameGap)

            Text(note)
                .font(.system(size: metrics.noteSize, weight: .bold))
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
                .scaleEffect(isActive ? 1.08 : 1.0)
                .animation(.spring(response: 0.3), value: isActive)

            Color.clear.frame(height: metrics.noteGap)

            indicatorBar
                .frame(width: barWidth)
                .overlay(alignment: .leading) {
                    if metrics.showScaleLabels {
                        scaleLabels
                            .frame(width: scaleWidth, height: barHeight)
                            .offset(x: -(scaleWidth + scaleGap))
                    }
                }

            Color.clear.frame(height: metrics.stackSpacing)

            Text(String(format: "%.1f Hz", frequency))
                .font(.system(size: metrics.frequencySize))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: metrics.frequencyWidth, height: metrics.frequencySize)
        }
    }

    private var indicatorBar: some View {
        VStack(spacing: 0) {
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

            Rectangle()
                .fill(Color.green.opacity(0.25))
                .frame(width: barWidth, height: centerHeight)
                .overlay {
                    Text("✓")
                        .font(barWidth >= 40 ? .title2 : .body)
                        .foregroundStyle(.green)
                }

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
        .clipShape(RoundedRectangle(cornerRadius: barWidth >= 40 ? 10 : 7))
        .overlay(alignment: .center) {
            if isActive {
                Image(systemName: "arrowtriangle.right.fill")
                    .foregroundStyle(isTuned ? .green : .red)
                    .font(.system(size: barWidth >= 40 ? 16 : 12))
                    .shadow(color: .black.opacity(0.4), radius: 3)
                    .offset(y: calculateArrowOffset(cents: centOffset))
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: centOffset)
            }
        }
    }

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

    private func calculateArrowOffset(cents: Double) -> CGFloat {
        let clampedCents = max(-50, min(50, cents))
        return CGFloat(-clampedCents) * (barHeight / 2 / 50)
    }
}

#Preview {
    NavigationStack {
        TunerView()
    }
}
