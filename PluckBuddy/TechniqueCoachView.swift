//
//  TechniqueCoachView.swift
//  PluckBuddy
//
// Created by Zehui Wu (吴泽荟) on 2026/7/29.
//

import SwiftUI
import Combine

/// 智能指法教练主界面
struct TechniqueCoachView: View {
    @StateObject private var viewModel = TechniqueCoachViewModel()
    /// Play 模式的无琴指板：只借它的手势判定与合成引擎，摄像头和手部检测仍由 viewModel 负责。
    @StateObject private var virtualPipa = VirtualPipaController()

    /// 界面固定展示的技法：识别到新技法时更新，识别丢失时沿用上一次。
    /// 直接绑定 viewModel.detectedTechnique 会在「识别到」与「未识别」之间抖动，
    /// 导致下方要求条与评估面板整块闪进闪出。
    @State private var displayTechnique: TechniqueType = .unknown
    /// 固定展示的评估结果：同样沿用上一次有效值，避免评分数字闪烁
    @State private var displayEvaluation: PostureEvaluation?
    /// 本次会话是否“听到过琵琶声”的锁存：第一个音出现即置 true，之后不再因
    /// 音符间隙门控短暂判非琵琶声而回落。true 之前四维评分固定保持全黑占位。
    @State private var hasHeardPipa = false
    /// 进模块先看《春江花月夜》演示，播完弹示范报告，再用对话框邀请进入 Play。
    /// 和轮指花开 / 弹挑跑步同一套节奏，不再有「开始分析」手动开关。
    @StateObject private var demoVideo = DemoVideoController(
        resourceName: "spring_river_demo", wantsFrameOutput: true
    )
    /// 演示模式的指法分析：数据来自视频帧，不是摄像头。
    @StateObject private var demoAnalyzer = DemoFingeringAnalyzer()
    @State private var mode: Int = 0
    @State private var demoReport: CoachReport?
    @State private var showPlayInvite = false

    var body: some View {
        ZStack {
            // 深色背景
            Color.black.ignoresSafeArea()

            VStack(spacing: 16) {
                if mode == 0 {
                    demoSection
                } else {
                    cameraPreviewSection

                    // 合并的检测结果和评估面板（摄像头数据）
                    combinedEvaluationPanel(
                        technique: displayTechnique,
                        evaluation: displayEvaluation,
                        status: viewModel.statusMessage,
                        piece: viewModel.selectedPiece,
                        hasEvidence: hasHeardPipa
                    )

                    Spacer()

                    finishButton
                }
            }

            if showPlayInvite { playInviteCard }
        }
        .onChange(of: viewModel.detectedTechnique) { _, newValue in
            // 只在识别到明确技法时切换界面，未识别时保持当前显示
            guard newValue != .unknown, newValue != displayTechnique else { return }
            displayTechnique = newValue
            // 注意：不要在这里清空 displayEvaluation。音频门控在音符间隙会短暂判非琵琶声，
            // 且技法常在弹挑/轮指间抖动，若在此清空，四维评分面板会瞬间全黑闪一下。
            // 评分由下面的 onChange 与 hasHeardPipa 锁存自然管理，这里只管技法标签。
        }
        .onChange(of: viewModel.currentEvaluation) { _, newEval in
            // 听到第一个音（currentEvaluation 首次非 nil）即启动四维评分并锁存 hasHeardPipa；
            // 此后音符间隙让门控短暂判非琵琶声（newEval 变 nil）时，沿用上一次评分不闪黑。
            // hasHeardPipa 为 false 之前，四维面板固定保持全黑占位（“没听到琵琶声就全黑”）。
            if let eval = newEval {
                hasHeardPipa = true
                displayEvaluation = eval
            }
        }
        .onChange(of: viewModel.isAnalyzing) { _, analyzing in
            // 会话结束（停止分析）时复位锁存，下次重新开始、听到第一个音之前保持全黑。
            if !analyzing {
                hasHeardPipa = false
                displayEvaluation = nil
            }
        }
        .onAppear {
            if mode == 0 {
                // 这两个方法都会改 @StateObject 的 @Published。onAppear 发生在
                // 视图更新事务里，直接改会触发 "Publishing changes from within
                // view updates"，推迟一拍等事务结束再执行。
                DispatchQueue.main.async {
                    demoAnalyzer.reset()
                    demoVideo.prepare()
                }
            }
        }
        .onDisappear {
            // 同理：停止播放和停止引擎都会发布状态变化，不能留在更新事务里。
            DispatchQueue.main.async {
                demoVideo.stop()
                virtualPipa.stopAudio()
            }
        }
        // Play 模式复用同一帧的手部检测结果：视觉评分和虚拟琴发声共用一只手，
        // 不另开摄像头，也不再跑一遍 Vision。
        .onReceive(viewModel.$detectedHands) { hands in
            guard mode == 1, viewModel.isAnalyzing else { return }
            // consume 每帧都会写 virtualPipa 的 @Published（hands / selection /
            // noteLabel）。onReceive 是同步投递的，赶上视图更新时会报
            // "Publishing changes from within view updates"，因此推到下一拍。
            DispatchQueue.main.async {
                // 排队期间可能已点「完成练习」或退回演示，进块后再确认一次。
                guard mode == 1, viewModel.isAnalyzing else { return }
                virtualPipa.consume(hands)
            }
        }
        // 视频每推进 0.1 秒取当帧，跑同一套 Vision 21 点检测与评分。
        .onChange(of: demoVideo.progress) { _, _ in
            guard mode == 0 else { return }
            demoAnalyzer.sample(from: demoVideo)
        }
        .onChange(of: demoVideo.didFinish) { _, finished in
            // 演示播完立刻给一份示范报告，关掉报告再用对话框邀请用户自己试。
            if finished { demoReport = .demoSpringRiver() }
        }
        .sheet(item: $demoReport) { report in
            CoachReportView(report: report)
                .onDisappear { showPlayInvite = true }
        }
        .sheet(item: $viewModel.report) { report in
            CoachReportView(report: report)
        }
        .alert("提示", isPresented: Binding(
            get: { viewModel.reportBlockedReason != nil },
            set: { if !$0 { viewModel.reportBlockedReason = nil } }
        )) {
            Button(L("知道了"), role: .cancel) {
                viewModel.reportBlockedReason = nil
            }
        } message: {
            Text(viewModel.reportBlockedReason ?? "")
        }
        .toolbar {
            // 右上角：...⭕️ 图标菜单选择曲目（不显示曲目文字）
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    ForEach(PracticePiece.allCases) { piece in
                        Button {
                            viewModel.selectedPiece = piece
                        } label: {
                            if viewModel.selectedPiece == piece {
                                Label(piece.displayName, systemImage: "checkmark")
                            } else {
                                Text(piece.displayName)
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                }
                .disabled(mode == 0 || viewModel.isAnalyzing)
            }

            // 中间：演示阶段固定显示《春江花月夜》，进入 Play 后显示用户所选曲目
            ToolbarItem(placement: .principal) {
                Text(mode == 0 ? L("春江花月夜") : viewModel.selectedPiece.displayName)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
        }
    }
    
    // MARK: - 摄像头预览区域
    
    private var cameraPreviewSection: some View {
        ZStack {
            if viewModel.isAnalyzing, let previewLayer = viewModel.videoCapture?.previewLayer {
                // 真实摄像头预览
                CameraPreviewView(previewLayer: previewLayer)
                    .frame(height: 470)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
            } else {
                // 占位视图
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.gray.opacity(0.3))
                    .frame(height: 470)
                    .overlay(
                        VStack(spacing: 12) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 50))
                                .foregroundStyle(.white.opacity(0.5))
                            
                            if !viewModel.isAnalyzing {
                                Text(L("正在准备摄像头"))
                                    .font(.system(size: 14))
                                    .foregroundStyle(.white.opacity(0.85))
                            } else if viewModel.handPose == nil {
                                Text(L("等待检测手部..."))
                                    .font(.system(size: 14))
                                    .foregroundStyle(.white.opacity(0.85))
                            } else {
                                Text(L("✅ 手部已检测"))
                                    .font(.system(size: 14))
                                    .foregroundStyle(.green)
                            }
                        }
                    )
            }

            // Play 走无琵琶版本：摄像头上只叠四根弦和品，不画整张琴身。
            // 几何与 VirtualPipaPlayView 共用，手指落点和画面里的弦不会各画各的。
            virtualNeckOverlay
                .frame(height: 470)
                .allowsHitTesting(false)

            // ✨ 手部骨骼覆盖层，放在弦和品之上。
            if viewModel.isAnalyzing, let skeletonImage = viewModel.skeletonOverlayImage {
                Image(uiImage: skeletonImage)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 470)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottom) {
            if viewModel.isAnalyzing {
                // 音高读数放在这条底部状态栏里，靠右，左手/右手徽标靠左。
                // 不要放左上角：那里是导航栏的返回按钮，会压在一起。
                HStack(alignment: .bottom, spacing: 8) {
                    handBadge(L("左手"), detected: viewModel.leftHandDetected, color: .teal)
                    handBadge(L("右手"), detected: viewModel.rightHandDetected, color: .pink, sub: L("指法分析"))
                    Spacer(minLength: 8)
                    if mode == 1 {
                        pitchBadge
                    }
                }
                .padding(6)
            }
        }
        .padding(.horizontal)
    }

    /// Play 模式的音高读数，排在画面底部状态栏的右侧。
    ///
    /// 大字是**刚刚响过的那个音**，不是手大概指着哪里：只有合成引擎真的被调用
    /// 才会更新，所以看到什么音就是听到什么音。右侧小字说明是哪根弦、什么位置。
    /// 还没弹过时，先显示左手按着的音，让人知道下一拨会是什么。
    private var pitchBadge: some View {
        let hit = virtualPipa.lastPluck
        let held = virtualPipa.selection
        // 左手已经按到别的音上时，读数再补一行「按住」，否则大字还停在上一拨
        // 的音上，看上去像没跟上手。还没弹过时大字本身就是按住的音，不重复。
        let heldNote = held.map { VirtualPipaController.noteLabel(string: $0.string, fret: $0.fret) }
        let heldDiffers: String? = {
            guard let heldNote, let hit else { return nil }
            if hit.isStrum { return heldNote }
            return hit.note == heldNote ? nil : heldNote
        }()

        return VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(L("音高"))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.55))

                Text(pitchHeadline(hit: hit, held: held))
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.yellow)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text(pitchDetail(hit: hit, held: held))
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }

            if let heldDiffers {
                Text("\(L("按住")) \(heldDiffers)")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.yellow.opacity(0.9))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.black.opacity(0.5)))
        .layoutPriority(1)
        .animation(.easeOut(duration: 0.12), value: hit)
    }

    private func pitchHeadline(hit: PluckHit?, held: PipaSelection?) -> String {
        if let hit {
            return hit.isStrum ? L("扫弦") : hit.note
        }
        if let held {
            return VirtualPipaController.noteLabel(string: held.string, fret: held.fret)
        }
        return "—"
    }

    private func pitchDetail(hit: PluckHit?, held: PipaSelection?) -> String {
        if let hit {
            if hit.isStrum {
                // 四根空弦一起响，把四个音名直接列出来比只写“扫弦”有用。
                return VirtualPipaController.openStringLabels.joined(separator: " ")
            }
            return stringAndFret(string: hit.string, fret: hit.fret)
        }
        if let held {
            return stringAndFret(string: held.string, fret: held.fret)
        }
        return L("弹一下试试")
    }

    /// 「老弦 · 相2」这样的定位说明。弦名沿用调音器的传统叫法，
    /// 索引 0 是缠弦（最粗），3 是子弦（最细）。
    private func stringAndFret(string: Int, fret: Int) -> String {
        let names = PipaTuning.stringNames
        let name = L(names[min(names.count - 1, max(0, string))])
        return "\(name) · \(positionName(fret))"
    }

    /// 品位叫法按真琵琶来：空弦之外，前六个位置是相，之后才是品。
    /// 不写成“第N品”，否则前六格会被说成品，行家一眼看出不对。
    private func positionName(_ fret: Int) -> String {
        if fret <= 0 { return L("空弦") }
        if fret <= PipaTuning.xiangCount {
            return String(format: L("相%d"), fret)
        }
        return String(format: L("品%d"), fret - PipaTuning.xiangCount)
    }

    /// 无琵琶版本的指板线：四根竖弦 + 七个品，位置与虚拟琴控制器完全一致。
    /// 画在骨骼覆盖层同一块等比画幅里，手的轨迹才不会和弦错位。
    private var virtualNeckOverlay: some View {
        Canvas { context, size in
            let frame = fittedCameraRect(in: size)
            let neck = VirtualPipaGeometry.neck
            let x0 = frame.minX + neck.minX * frame.width
            let y0 = frame.minY + neck.minY * frame.height
            let neckW = neck.width * frame.width
            let neckH = neck.height * frame.height
            let strings = VirtualPipaGeometry.stringCount
            let positions = VirtualPipaGeometry.positionCount

            for i in 0...positions {
                let y = y0 + neckH * CGFloat(i) / CGFloat(positions)
                var path = Path()
                path.move(to: CGPoint(x: x0, y: y))
                path.addLine(to: CGPoint(x: x0 + neckW, y: y))
                context.stroke(path, with: .color(.white.opacity(0.22)), lineWidth: 1)
            }

            for s in 0..<strings {
                let x = x0 + neckW * CGFloat(s + 1) / CGFloat(strings + 1)
                var path = Path()
                path.move(to: CGPoint(x: x, y: y0))
                path.addLine(to: CGPoint(x: x, y: y0 + neckH))
                context.stroke(path, with: .color(.white.opacity(0.4)), lineWidth: 2)
            }

            // 每根弦下沿标出它现在会响的音：左手按住的那根报按下的音，其余报空弦。
            // 贴在弦的同一列上，抬头看读数之前就知道下一拨是什么音。
            let labelY = min(size.height - 8, y0 + neckH + 14)
            let held = virtualPipa.selection
            for s in 0..<strings {
                let x = x0 + neckW * CGFloat(s + 1) / CGFloat(strings + 1)
                let isActive = held?.string == s
                let fret = isActive ? (held?.fret ?? 0) : 0
                context.draw(
                    Text(VirtualPipaController.noteLabel(string: s, fret: fret))
                        .font(.system(size: 11,
                                      weight: isActive ? .bold : .semibold,
                                      design: .rounded))
                        .foregroundStyle(isActive ? Color.yellow : Color.white.opacity(0.7)),
                    at: CGPoint(x: x, y: labelY),
                    anchor: .center
                )
            }

            if let selection = virtualPipa.selection {
                let sx = x0 + neckW * CGFloat(selection.string + 1) / CGFloat(strings + 1)
                let sy = y0 + neckH * CGFloat(selection.fret) / CGFloat(positions)
                context.fill(Path(ellipseIn: CGRect(x: sx - 8, y: sy - 8, width: 16, height: 16)),
                             with: .color(.yellow))
            }
        }
    }

    /// 摄像头画幅按 scaledToFit 放进预览区后的实际矩形。
    private func fittedCameraRect(in container: CGSize) -> CGRect {
        let frame = viewModel.cameraFrameSize
        guard frame.width > 0, frame.height > 0 else {
            return CGRect(origin: .zero, size: container)
        }
        let scale = min(container.width / frame.width, container.height / frame.height)
        let width = frame.width * scale
        let height = frame.height * scale
        return CGRect(x: (container.width - width) / 2,
                      y: (container.height - height) / 2,
                      width: width, height: height)
    }

    /// 双手识别状态小徽标
    private func handBadge(_ title: String, detected: Bool, color: Color, sub: String? = nil) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(detected ? color : .white.opacity(0.4))
            if let sub {
                Text(sub)
                    .font(.system(size: 9))
                    .foregroundStyle(detected ? color.opacity(0.85) : .white.opacity(0.3))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(detected ? color.opacity(0.18) : Color.white.opacity(0.08))
                .overlay(Capsule().stroke(detected ? color : .white.opacity(0.2), lineWidth: 1))
        )
    }
    
    /// 同一块评估面板：Play 模式传摄像头数据，演示模式传视频帧数据。
    private func combinedEvaluationPanel(
        technique: TechniqueType,
        evaluation: PostureEvaluation?,
        status: String,
        piece: PracticePiece,
        hasEvidence: Bool
    ) -> some View {
        VStack(spacing: 0) {
            // 顶部：单行轮播——选定乐曲时轮播乐曲文案，「指法基本功」轮播技法要求（32pt，不扩大）
            RequirementStripView(technique: technique, piece: piece)
            
            // 分隔线
            Divider()
            
            // 上半部分：检测信息（左） + 建议（右）
            HStack(spacing: 0) {
                // 左侧：检测信息
                HStack(spacing: 12) {
                    // 技法图标
                    Image(systemName: technique.icon)
                        .font(.system(size: 26))
                        .foregroundStyle(technique.color)
                        .frame(width: 40, height: 40)
                        .background(technique.color.opacity(0.2))
                        .clipShape(Circle())
                    
                    // 检测信息三行：技法名 / 评分 / 状态
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(L("检测到:"))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.7))
                            Text(technique.displayName)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(technique.color)
                        }
                        
                        if let evaluation = evaluation {
                            HStack(spacing: 3) {
                                Image(systemName: "star.fill")
                                    .font(.caption)
                                    .foregroundStyle(.yellow)
                                Text("\(Int(evaluation.overallScore))/100")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(scoreColor(evaluation.overallScore))
                            }
                        }
                        
                        Text(status)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 12)
                
                // 分隔线
                Divider()
                    .padding(.vertical, 8)
                
                // 右侧：改进建议（可滚动显示2条）
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: "lightbulb.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                        Text(L("改进建议"))
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                    }
                    
                    if let evaluation = evaluation {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(evaluation.suggestions.prefix(5), id: \.self) { suggestion in
                                    Text("• \(suggestion)")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.white.opacity(0.82))
                                        .lineLimit(2)
                                }
                            }
                        }
                        .frame(height: 36)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, 12)
            }
            .frame(height: 78)
            
            // 分隔线
            Divider()
            
            // 下半部分：固定的4个评估维度（2×2）
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(0..<2, id: \.self) { index in
                        if let aspect = getStandardAspect(at: index, evaluation: evaluation, hasEvidence: hasEvidence) {
                            FixedAspectView(aspect: aspect)
                        } else {
                            PlaceholderAspectView()
                        }
                    }
                }
                
                HStack(spacing: 6) {
                    ForEach(2..<4, id: \.self) { index in
                        if let aspect = getStandardAspect(at: index, evaluation: evaluation, hasEvidence: hasEvidence) {
                            FixedAspectView(aspect: aspect)
                        } else {
                            PlaceholderAspectView()
                        }
                    }
                }
            }
            .padding(10)
            .frame(height: 106)
        }
        .frame(height: 230)  // 44(要求) + 1 + 78(上半) + 1 + 106(下半)
        .modifier(CoachPanelBackground())
        .padding(.horizontal)
    }
    
    // MARK: - 获取标准评估维度
    
    /// 获取通用的4个固定评估维度
    private func getStandardAspect(
        at index: Int,
        evaluation: PostureEvaluation?,
        hasEvidence: Bool
    ) -> EvaluationAspect? {
        // 没有证据（Play 未听到琵琶声 / 演示未检测到视频里的手）时保持全黑占位；
        // 有证据之后音符间隙或瞬时丢手沿用上一帧，不再全黑。
        guard hasEvidence, let evaluation = evaluation else {
            return nil
        }
        
        // 定义通用的4个固定维度
        let standardCategories: [EvaluationAspect.Category] = [
            .handShape,      // 手型
            .tigerMouth,     // 虎口角度
            .rhythm,         // 节奏稳定性
            .wristPosition   // 手腕位置
        ]
        
        guard index < standardCategories.count else {
            return nil
        }
        
        let category = standardCategories[index]
        
        // 从评估结果中查找对应的维度
        if let aspect = evaluation.aspects.first(where: { $0.category == category }) {
            return aspect
        }
        
        // 如果没有找到，返回默认值
        return EvaluationAspect(
            category: category,
            score: 0,
            description: L("暂无数据")
        )
    }
    
    // MARK: - 检测结果卡片
    
    private var detectionResultCard: some View {
        HStack(spacing: 16) {
            // 技法图标 - 稍小
            Image(systemName: viewModel.detectedTechnique.icon)
                .font(.system(size: 32))
                .foregroundStyle(viewModel.detectedTechnique.color)
                .frame(width: 50, height: 50)
                .background(viewModel.detectedTechnique.color.opacity(0.2))
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 4) {
                // 检测到的技法
                HStack(spacing: 4) {
                    Text(L("检测:"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    
                    Text(viewModel.detectedTechnique.displayName)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(viewModel.detectedTechnique.color)
                }
                
                // 评分
                if let evaluation = viewModel.currentEvaluation {
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                        
                        Text("\(Int(evaluation.overallScore))/100")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(scoreColor(evaluation.overallScore))
                    }
                }
                
                // 状态消息
                Text(viewModel.statusMessage)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }
    
    // MARK: - 详细评估面板
    
    private func evaluationDetailSection(evaluation: PostureEvaluation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // 标题
            HStack {
                Image(systemName: "chart.bar.fill")
                    .foregroundStyle(.blue)
                    .font(.caption)
                Text(L("详细评估"))
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Spacer()
            }
            
            // 各维度评分 - 压缩为 2 行，每行 2 个
            if !evaluation.aspects.isEmpty {
                VStack(spacing: 6) {
                    // 将评分点分成两行
                    let aspectPairs = stride(from: 0, to: evaluation.aspects.count, by: 2).map { index -> [EvaluationAspect] in
                        let endIndex = min(index + 2, evaluation.aspects.count)
                        return Array(evaluation.aspects[index..<endIndex])
                    }
                    
                    ForEach(aspectPairs.indices, id: \.self) { pairIndex in
                        HStack(spacing: 8) {
                            ForEach(aspectPairs[pairIndex].indices, id: \.self) { index in
                                CompactAspectView(aspect: aspectPairs[pairIndex][index])
                            }
                        }
                    }
                }
            }
            
            // 改进建议 - 更紧凑
            if !evaluation.suggestions.isEmpty {
                Divider()
                    .padding(.vertical, 2)
                
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(.yellow)
                            .font(.caption2)
                        Text(L("建议"))
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                    
                    // 只显示前 2 条建议，避免过长
                    ForEach(evaluation.suggestions.prefix(2), id: \.self) { suggestion in
                        Text("• \(suggestion)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
    
    // MARK: - 演示区

    /// 进入模块先停在《春江花月夜》演示。点画面播放，播完下面的 onChange
    /// 会弹示范报告，关掉报告再邀请用户进入 Play。
    private var demoSection: some View {
        VStack(spacing: 14) {
            Text(String(format: L("示范演奏：%@"), L("春江花月夜")))
                .font(.headline)
                .foregroundStyle(.white)

            ZStack(alignment: .bottomTrailing) {
                if demoVideo.loadFailed {
                    VStack(spacing: 10) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 40))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(L("演示视频即将上线"))
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity, minHeight: 300)
                } else {
                    ZStack {
                        DemoVideoView(controller: demoVideo)
                        // 视频帧上直接画 21 点骨架，和画面同一坐标系。
                        if let overlay = demoAnalyzer.overlayImage {
                            Image(uiImage: overlay)
                                .resizable()
                                .scaledToFit()
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(height: 300)
                }

                Button {
                    if demoVideo.isPlaying {
                        demoVideo.pause()
                    } else {
                        demoVideo.play()
                    }
                } label: {
                    Image(systemName: demoVideo.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 50, height: 50)
                        .background(Color.black.opacity(0.5), in: Circle())
                }
                .padding(16)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.16), lineWidth: 1))

            // 与 Play 模式同一块面板，数据源换成视频帧分析结果。
            combinedEvaluationPanel(
                technique: demoAnalyzer.technique,
                evaluation: demoAnalyzer.evaluation,
                status: demoAnalyzer.status,
                piece: .springRiver,
                hasEvidence: demoAnalyzer.handDetected
            )


            Button { showPlayInvite = true } label: {
                Text(L("自己试试"))
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Play 邀请对话框

    /// 报告关闭后出现。选任意曲目立即开始摄像头分析；不选则按「指法基本功」开始。
    private var playInviteCard: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
                .onTapGesture { showPlayInvite = false }

            VStack(spacing: 12) {
                Text(L("要不要自己试一次？"))
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(L("选择曲目后自动开始；不选则从指法基本功开始。"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(PracticePiece.allCases) { piece in
                            Button { startPlay(with: piece) } label: {
                                Text(piece.displayName)
                                    .font(.subheadline)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .frame(maxHeight: 220)

                Button { startPlay(with: .etude) } label: {
                    Text(L("按指法基本功开始"))
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)

                Button(L("稍后再说"), role: .cancel) { showPlayInvite = false }
                    .font(.subheadline)
            }
            .padding(20)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
            .padding(.horizontal, 28)
        }
    }

    // MARK: - 控制按钮

    /// Play 阶段不再有「开始分析」：进入时已经自动开始，这里只负责收尾出报告。
    private var finishButton: some View {
        Button {
            virtualPipa.stopAudio()
            if viewModel.isAnalyzing { viewModel.stopAnalysis() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                Text(L("完成练习"))
                    .font(.title3)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.blue)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .disabled(!viewModel.isAnalyzing)
        .opacity(viewModel.isAnalyzing ? 1 : 0.5)
        .padding(.horizontal)
        .padding(.bottom, 116)
    }

    // MARK: - Actions

    private func startPlay(with piece: PracticePiece) {
        // 提前进入 Play 时先把演示计时停掉，否则 12 秒后示范报告会盖到练习页上。
        demoVideo.stop()
        viewModel.selectedPiece = piece
        showPlayInvite = false
        mode = 1
        // 合成引擎先起：会话只用播放，声音门控取渲染输出，页面上只有一个
        // AVAudioEngine 在跑，不会出现两路引擎互顶导致没声。
        virtualPipa.startAudio()
        Task { await viewModel.startAnalysis() }
    }
    
    // MARK: - Helper
    
    private func scoreColor(_ score: Double) -> Color {
        if score >= 90 {
            return .green
        } else if score >= 80 {
            return .blue
        } else if score >= 70 {
            return .orange
        } else {
            return .red
        }
    }
}

// MARK: - 固定评估维度视图

struct FixedAspectView: View {
    let aspect: EvaluationAspect
    
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            // 分类名称和分数
            HStack(spacing: 4) {
                Text(aspect.category.displayName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                
                Spacer()
                
                Text("\(Int(aspect.score))")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(scoreColor)
            }
            
            // 紧凑型进度条
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color.white.opacity(0.15))
                        .frame(height: 4)
                    
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(scoreColor)
                        .frame(
                            width: geometry.size.width * (aspect.score / 100),
                            height: 4
                        )
                }
            }
            .frame(height: 4)
        }
        .padding(8)
        .frame(height: 40)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
    
    private var scoreColor: Color {
        if aspect.score >= 80 {
            return .green
        } else if aspect.score >= 60 {
            return .orange
        } else if aspect.score > 0 {
            return .red
        } else {
            return .gray
        }
    }
}

// MARK: - 占位评估维度视图

struct PlaceholderAspectView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("---")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                Spacer()
                Text("--")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white.opacity(0.5))
            }
            
            RoundedRectangle(cornerRadius: 1.5)
                .fill(Color.white.opacity(0.12))
                .frame(height: 4)
        }
        .padding(8)
        .frame(height: 40)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

// MARK: - 评估维度行

struct AspectRow: View {
    let aspect: EvaluationAspect
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(aspect.category.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text("\(Int(aspect.score))/100")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(scoreColor)
            }
            
            // 进度条
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // 背景
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 6)
                    
                    // 进度
                    RoundedRectangle(cornerRadius: 2)
                        .fill(scoreColor)
                        .frame(
                            width: geometry.size.width * (aspect.score / 100),
                            height: 6
                        )
                }
            }
            .frame(height: 6)
            
            // 描述
            Text(aspect.description)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
    
    private var scoreColor: Color {
        if aspect.score >= 80 {
            return .green
        } else if aspect.score >= 60 {
            return .orange
        } else {
            return .red
        }
    }
}

// MARK: - 紧凑型评分视图

struct CompactAspectView: View {
    let aspect: EvaluationAspect
    
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            // 分类和分数
            HStack(spacing: 4) {
                Text(aspect.category.displayName)
                    .font(.caption2)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text("\(Int(aspect.score))")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(scoreColor)
            }
            
            // 紧凑型进度条
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 4)
                    
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(scoreColor)
                        .frame(
                            width: geometry.size.width * (aspect.score / 100),
                            height: 4
                        )
                }
            }
            .frame(height: 4)
        }
        .padding(8)
        .background(Color.gray.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private var scoreColor: Color {
        if aspect.score >= 80 {
            return .green
        } else if aspect.score >= 60 {
            return .orange
        } else {
            return .red
        }
    }
}

// MARK: - 核心要求轮播视图

/// 单行轮播：选定乐曲时逐条切换该曲的背景 / 历史 / 情感文案（无标题、单行不扩大），
/// 选「指法基本功」时轮播当前技法的练习要求。
/// 原先是横向跑马灯（文字从屏幕右侧外滚进来，50 pt/s，七八秒后才露头，且技法一切换就重置），
/// 后来改成独立卡片 + 逐条淡入切换，仍占 86pt 高。这里压缩成 32pt 单行走条，并入下方面板顶部。
struct RequirementStripView: View {
    let technique: TechniqueType
    let piece: PracticePiece

    @State private var index = 0
    @State private var tick = Timer.publish(every: 4.0, on: .main, in: .common).autoconnect()

    /// 乐曲模式：该曲的知识提示逐条轮播；基本功模式：技法练习要求。
    private var items: [String] {
        if !piece.hints.isEmpty {
            return piece.hints
        }
        return TechniqueRequirementsManager.getRequirements(for: technique)
    }

    private var isPieceMode: Bool { !piece.hints.isEmpty }

    var body: some View {
        HStack(spacing: 8) {
            if isPieceMode {
                Image(systemName: "music.note")
                    .font(.system(size: 15))
                    .foregroundStyle(piece.theme.accent)
            } else {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(.yellow)
            }

            Text(items.isEmpty ? L("暂无要求") : items[safeIndex])
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(safeIndex)
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: safeIndex)

            if items.count > 1 {
                Text("\(safeIndex + 1)/\(items.count)")
                    .font(.system(size: 13))
                    .fontWeight(.medium)
                    .foregroundStyle(.white.opacity(0.6))
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .onReceive(tick) { _ in
            guard items.count > 1 else { return }
            index = (index + 1) % items.count
        }
        .onChange(of: technique) { _, _ in
            index = 0
        }
        .onChange(of: piece) { _, _ in
            index = 0
        }
    }

    /// 防止切换后条目数变化导致下标越界
    private var safeIndex: Int {
        guard !items.isEmpty else { return 0 }
        return min(index, items.count - 1)
    }
}

// MARK: - 面板背景样式

/// 半透明黑底 + 细描边：摄像头画面偏亮时也能保证文字对比度
struct CoachPanelBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.black.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        TechniqueCoachView()
    }
}
