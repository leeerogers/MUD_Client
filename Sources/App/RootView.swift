import SwiftUI
import UIKit

@MainActor
enum WuxiaScreenMetrics {
    static var windowSafeAreaInsets: UIEdgeInsets {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let keyWin = scenes.flatMap(\.windows).first(where: \.isKeyWindow) {
            return keyWin.safeAreaInsets
        }
        return scenes.flatMap(\.windows).first?.safeAreaInsets ?? .zero
    }
}

/// 沉浸全屏模式下的游戏内极简「时间 + 实时电量」顶耳栏（自动避让灵动岛/刘海与屏幕圆角）
struct InGameTimeBatteryStrip: View {
    var topSafeInset: CGFloat

    @State private var batteryPercent: Int = 100
    @State private var isCharging: Bool = false

    private static let clockFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "HH:mm"
        return fmt
    }()

    private var batteryTint: Color {
        if isCharging { return WuxiaTheme.jadeGreen }
        if batteryPercent <= 20 { return WuxiaTheme.cinnabarRed }
        return WuxiaTheme.secondaryInk
    }

    var body: some View {
        let hasIslandOrNotch = topSafeInset >= 44
        TimelineView(.periodic(from: .now, by: 15.0)) { timeline in
            HStack(spacing: 0) {
                Text(Self.clockFormatter.string(from: timeline.date))
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                Spacer(minLength: hasIslandOrNotch ? 148 : 24)

                HStack(spacing: 4) {
                    if isCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                    }
                    Text("\(batteryPercent)%")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(batteryTint)

                    HStack(spacing: 1) {
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .strokeBorder(batteryTint.opacity(0.75), lineWidth: 1)
                                .frame(width: 19, height: 9.5)
                            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                .fill(batteryTint)
                                .frame(width: max(2, 15.0 * CGFloat(min(100, max(0, batteryPercent))) / 100.0), height: 5.5)
                                .padding(.leading, 2)
                        }
                        RoundedRectangle(cornerRadius: 1, style: .continuous)
                            .fill(batteryTint.opacity(0.65))
                            .frame(width: 1.5, height: 4)
                    }
                }
            }
            .padding(.horizontal, hasIslandOrNotch ? 30 : 16)
            .frame(height: 17)
            .padding(.top, topSafeInset >= 61 ? 13 : (topSafeInset >= 54 ? 11 : (topSafeInset >= 44 ? 8 : max(4, topSafeInset))))
        }
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            refreshBatteryState()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in
            refreshBatteryState()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in
            refreshBatteryState()
        }
    }

    private func refreshBatteryState() {
        let lv = UIDevice.current.batteryLevel
        if lv >= 0 {
            batteryPercent = max(0, min(100, Int((lv * 100.0).rounded())))
        } else {
            batteryPercent = 100
        }
        let st = UIDevice.current.batteryState
        isCharging = (st == .charging || st == .full)
    }
}

struct RootView: View {
    @Bindable var store: MudGameStore
    @State private var promptInputDraft: String = ""

    var body: some View {
        GeometryReader { screenGeo in
            let hwInsets = WuxiaScreenMetrics.windowSafeAreaInsets
            let topSafe = max(screenGeo.safeAreaInsets.top, hwInsets.top)
            let bottomSafe = max(screenGeo.safeAreaInsets.bottom, hwInsets.bottom)
            let topOverlayPad = max(12, topSafe + 4)

            ZStack(alignment: .top) {
                WuxiaTheme.canvasBackground
                    .ignoresSafeArea()

                switch store.sessionStage {
                case .unauthenticated:
                    AuthContainerView(store: store)
                        .padding(.top, topSafe)
                        .padding(.bottom, bottomSafe)
                case .roleSelection:
                    RoleSelectionView(store: store)
                        .padding(.top, topSafe)
                        .padding(.bottom, bottomSafe)
                case .inWorld:
                    MainTabShellView(
                        store: store,
                        topSafeInset: topSafe,
                        bottomSafeInset: bottomSafe
                    )
                }

                if store.sessionStage != .inWorld {
                    InGameTimeBatteryStrip(topSafeInset: topSafe)
                        .allowsHitTesting(false)
                }

                // 断线自动热重连顶部悬浮胶囊（首次毫秒级静默闪连不弹提示，仅多次重试时展示）
                if case let .reconnecting(attempt) = store.connectionPhase, attempt >= 2, store.sessionStage != .unauthenticated {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("江湖驿站重连中（第 \(attempt) 次）…")
                            .font(WuxiaTheme.captionFont.weight(.semibold))
                            .foregroundStyle(WuxiaTheme.primaryInk)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(WuxiaTheme.bronzeGold.opacity(0.45), lineWidth: 0.8))
                    .padding(.top, topOverlayPad)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                // 比武切磋 / 组队邀请 / 飞鸽续接任务弹窗 (`type: "warn"`)
                if let warn = store.activeWarnToast {
                    if warn.kind == "quest_next" && store.sessionStage == .inWorld {
                        Color.black.opacity(0.45)
                            .ignoresSafeArea()
                            .onTapGesture {
                                store.activeWarnToast = nil
                            }

                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 10) {
                                SealStatusBadge("签", isAlert: false)
                                Text(warn.title.isEmpty ? "府衙飞鸽传书" : warn.title)
                                    .font(WuxiaTheme.titleSerifFont)
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                Spacer()
                                Button {
                                    store.activeWarnToast = nil
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                        .frame(width: 34, height: 34)
                                }
                                .buttonStyle(.plain)
                            }

                            Divider()

                            Text(MudRichText.parse(warn.rawContent).attributed)
                                .font(WuxiaTheme.subheadlineFont)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)

                            VStack(spacing: 9) {
                                ForEach(Array(warn.commands.enumerated()), id: \.element.id) { idx, btn in
                                    let isPrimary = idx == 0
                                    let isGold = idx == 1
                                    Button {
                                        WuxiaHaptics.lightTap()
                                        store.sendCommand(btn.cmd)
                                        if btn.cmd.hasPrefix("goto ") || btn.cmd.hasSuffix("_go") {
                                            store.selectedTab = .jianghu
                                        }
                                        store.activeWarnToast = nil
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: isPrimary ? "paperplane.fill" : (isGold ? "scroll.fill" : "building.columns.fill"))
                                                .font(.caption.weight(.bold))
                                            Text(btn.name)
                                                .font(WuxiaTheme.subheadlineFont.weight(.bold))
                                        }
                                        .foregroundStyle(isPrimary ? .white : (isGold ? WuxiaTheme.bronzeGold : WuxiaTheme.primaryInk))
                                        .frame(maxWidth: .infinity, minHeight: 40)
                                        .background(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .fill(
                                                    isPrimary
                                                        ? WuxiaTheme.cinnabarRed
                                                        : (isGold ? WuxiaTheme.bronzeGold.opacity(0.15) : WuxiaTheme.elevatedSlotBackground)
                                                )
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .strokeBorder(
                                                    isPrimary
                                                        ? WuxiaTheme.cinnabarRed
                                                        : (isGold ? WuxiaTheme.bronzeGold.opacity(0.55) : WuxiaTheme.hairlineBorder),
                                                    lineWidth: 1
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }

                                Button {
                                    WuxiaHaptics.lightTap()
                                    store.activeWarnToast = nil
                                } label: {
                                    Text("暂缓接令（留在原地调息）")
                                        .font(WuxiaTheme.captionFont.weight(.semibold))
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                        .frame(maxWidth: .infinity, minHeight: 32)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(18)
                        .background(WuxiaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.65), lineWidth: 1.2)
                        )
                        .padding(.horizontal, 26)
                        .frame(maxHeight: .infinity, alignment: .center)
                        .shadow(color: .black.opacity(0.38), radius: 18, y: 6)
                    } else {
                        let isCancelCmd: (String) -> Bool = { cmd in
                            cmd == "quxiao" || cmd == "cancel" || cmd.hasSuffix(" cancel")
                        }
                        let actionCmds = warn.commands.filter { !isCancelCmd($0.cmd) }
                        let cancelBtn = warn.commands.first(where: { isCancelCmd($0.cmd) })
                        let useChoiceGrid = actionCmds.count >= 4

                        if useChoiceGrid && store.sessionStage == .inWorld {
                            Color.black.opacity(0.32)
                                .ignoresSafeArea()
                                .onTapGesture {
                                    if let cancelBtn {
                                        store.sendCommand(cancelBtn.cmd, fromAutomation: true)
                                    }
                                    store.activeWarnToast = nil
                                }
                        }

                        let toastIcon = warn.icon.isEmpty ? (useChoiceGrid ? "hammer.fill" : "bell.badge.fill") : warn.icon
                        let toastTint = warn.tintTag.isEmpty
                            ? (useChoiceGrid ? WuxiaTheme.bronzeGold : WuxiaTheme.cinnabarRed)
                            : WuxiaTheme.mudColor(warn.tintTag)

                        VStack(alignment: .leading, spacing: 11) {
                            HStack(alignment: .center, spacing: 8) {
                                Image(systemName: toastIcon)
                                    .foregroundStyle(toastTint)
                                Text(MudRichText.parse(warn.rawContent).attributed)
                                    .font(WuxiaTheme.subheadlineFont.weight(useChoiceGrid ? .semibold : .regular))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Button {
                                    if let cancelBtn {
                                        store.sendCommand(cancelBtn.cmd, fromAutomation: true)
                                    }
                                    store.activeWarnToast = nil
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                        .frame(width: 38, height: 38)
                                }
                                .buttonStyle(.plain)
                            }

                            if useChoiceGrid {
                                let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
                                LazyVGrid(columns: cols, spacing: 8) {
                                    ForEach(actionCmds) { btn in
                                        Button {
                                            WuxiaHaptics.lightTap()
                                            store.sendCommand(btn.cmd)
                                            store.activeWarnToast = nil
                                        } label: {
                                            Text(btn.name)
                                                .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.85)
                                                .foregroundStyle(.white)
                                                .frame(maxWidth: .infinity, minHeight: 38)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .fill(WuxiaTheme.cinnabarRed)
                                                )
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.45), lineWidth: 0.9)
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }

                                if let cancelBtn {
                                    Button {
                                        WuxiaHaptics.lightTap()
                                        store.sendCommand(cancelBtn.cmd, fromAutomation: true)
                                        store.activeWarnToast = nil
                                    } label: {
                                        Text(cancelBtn.name)
                                            .font(WuxiaTheme.captionFont.weight(.semibold))
                                            .foregroundStyle(WuxiaTheme.secondaryInk)
                                            .frame(maxWidth: .infinity, minHeight: 32)
                                            .background(
                                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                    .fill(WuxiaTheme.elevatedSlotBackground)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                    .strokeBorder(WuxiaTheme.hairlineBorder, lineWidth: 0.8)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            } else if !warn.commands.isEmpty {
                                WuxiaFlowLayout(spacing: 10, lineSpacing: 8) {
                                    ForEach(warn.commands) { btn in
                                        let isCancel = isCancelCmd(btn.cmd)
                                        WuxiaActionChip(btn.name, style: isCancel ? .secondary : .primary) {
                                            store.sendCommand(btn.cmd)
                                            store.activeWarnToast = nil
                                        }
                                    }
                                }
                            }
                        }
                        .padding(14)
                        .background(
                            useChoiceGrid ? AnyShapeStyle(WuxiaTheme.cardBackground) : AnyShapeStyle(.regularMaterial),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    useChoiceGrid
                                        ? WuxiaTheme.bronzeGold.opacity(0.6)
                                        : (warn.tintTag.isEmpty ? WuxiaTheme.cinnabarRed.opacity(0.45) : toastTint.opacity(0.55)),
                                    lineWidth: useChoiceGrid ? 1.15 : 1
                                )
                        )
                        .padding(.horizontal, 16)
                        .padding(.top, topOverlayPad)
                        .shadow(color: .black.opacity(useChoiceGrid ? 0.32 : 0.16), radius: 14, y: 5)
                    }
                }

            // 重伤身亡复活遮罩 (`type: "die"`)
            if store.isDead && store.sessionStage == .inWorld {
                Color.black.opacity(0.48)
                    .ignoresSafeArea()
                VStack(spacing: 16) {
                    SealStatusBadge("殁", isAlert: true)
                    Text("重伤气绝")
                        .font(WuxiaTheme.titleSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Text("侠客在江湖历练中力竭倒地，请选择复苏方式重返江湖。")
                        .font(WuxiaTheme.subheadlineFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                        .multilineTextAlignment(.center)
                    HStack(spacing: 12) {
                        ForEach(store.deathReliveCommands) { btn in
                            WuxiaActionChip(btn.name, style: btn.cmd.contains("locale") ? .gold : .primary) {
                                store.sendCommand(btn.cmd)
                            }
                        }
                    }
                }
                .padding(22)
                .background(WuxiaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(WuxiaTheme.cinnabarRed.opacity(0.5), lineWidth: 1.2)
                )
                .padding(.horizontal, 28)
                .frame(maxHeight: .infinity, alignment: .center)
            }

            // 服务端驱动协议化弹窗：紧凑居中模式 (`center`) 与顶部横幅模式 (`banner`)
            if let sdui = store.activeSduiModal, store.sessionStage == .inWorld {
                if sdui.mode == .center {
                    Color.black.opacity(0.45)
                        .ignoresSafeArea()
                        .onTapGesture {
                            store.dismissActiveSduiModal()
                        }
                    SduiCenterDialogView(store: store, modal: sdui)
                        .transition(.scale(scale: 0.96).combined(with: .opacity))
                } else if sdui.mode == .banner {
                    SduiBannerOverlayView(store: store, modal: sdui, topOverlayPad: topOverlayPad)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }

            // 服务端 `wait_input` 原生输入遮罩（洗髓丹 / 先天属性分配 / 改名符 / 追杀令 / 铁匠锻造 / 神兵题名）
            if let prompt = store.pendingInputPrompt, store.sessionStage == .inWorld {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Image(systemName: "square.and.pencil")
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                        Text(prompt.title)
                            .font(WuxiaTheme.titleSerifFont)
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        Spacer()
                    }

                    Text(prompt.promptText)
                        .font(WuxiaTheme.subheadlineFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)

                    TextField(prompt.placeholder, text: $promptInputDraft)
                        .keyboardType(prompt.keyboard == "number" ? .numberPad : .default)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit {
                            submitPendingPrompt(prompt)
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))

                    HStack(spacing: 10) {
                        WuxiaActionChip(prompt.cancelLabel, style: .secondary) {
                            store.pendingInputPrompt = nil
                            store.lastSubmittedInputPrompt = nil
                            promptInputDraft = ""
                            if !prompt.cancelCommand.isEmpty {
                                store.sendCommand(prompt.cancelCommand)
                            }
                        }
                        Spacer()
                        WuxiaActionChip(prompt.submitLabel, systemImage: "checkmark.circle.fill", style: .primary) {
                            submitPendingPrompt(prompt)
                        }
                    }
                }
                .padding(20)
                .background(WuxiaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.55), lineWidth: 1.2)
                )
                .padding(.horizontal, 24)
                .frame(maxHeight: .infinity, alignment: .center)
                .shadow(color: .black.opacity(0.28), radius: 18, y: 6)
            }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea(.container, edges: [.top, .bottom])
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onChange(of: store.pendingInputPrompt?.id) { _, _ in
            if let cur = store.pendingInputPrompt {
                promptInputDraft = cur.defaultValue
            }
        }
    }

    private func submitPendingPrompt(_ prompt: MudPendingInputPrompt) {
        let trimmed = promptInputDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.lastSubmittedInputPrompt = prompt
        store.pendingInputPrompt = nil
        promptInputDraft = ""
        if !prompt.cmdTemplate.isEmpty {
            let finalCmd = prompt.cmdTemplate.contains("$value")
                ? prompt.cmdTemplate.replacingOccurrences(of: "$value", with: trimmed)
                : "\(prompt.cmdTemplate) \(trimmed)"
            store.sendCommand(finalCmd)
        } else {
            store.sendCommand(trimmed)
        }
    }
}

/// 底部双排八格紧凑导航壳层 + 居中圆角悬浮小窗：
/// 底层始终常驻「江湖」主界面（不切换、不全屏遮盖），点击底部 8 个分页或右侧「社交 / 榜单」在屏幕中央弹出带 × 关闭的圆角悬浮卡片。
/// 第一排：人物 · 武学 · 坊市 · 副本
/// 第二排：历练 · 信箱 · 养成 · 设置
private struct PopupContentHeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// 单实例自适应高度弹窗内容容器：
/// 只实例化一次 `content()`（杜绝 `ViewThatFits` 双实例切换触发 `onDisappear/onAppear` 清空展开态与 `@State`），
/// 同时按真实内容高度紧致包裹（消除上下多余黑边留白），超出 `maxHeight` 时自动转为内部滚动。
private struct AdaptivePopupScrollBody<Content: View>: View {
    let maxHeight: CGFloat
    let content: Content
    @State private var measuredHeight: CGFloat = 0

    init(maxHeight: CGFloat, @ViewBuilder content: () -> Content) {
        self.maxHeight = maxHeight
        self.content = content()
    }

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: PopupContentHeightPreferenceKey.self,
                            value: ceil(geo.size.height)
                        )
                    }
                )
        }
        .scrollBounceBehavior(.basedOnSize)
        .onPreferenceChange(PopupContentHeightPreferenceKey.self) { newHeight in
            guard newHeight > 1 else { return }
            if abs(newHeight - measuredHeight) > 0.5 {
                measuredHeight = newHeight
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: measuredHeight > 1 ? min(measuredHeight, maxHeight) : nil)
        .frame(maxHeight: maxHeight)
    }
}

struct MainTabShellView: View {
    @Bindable var store: MudGameStore
    var topSafeInset: CGFloat = 0
    var bottomSafeInset: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { contentGeo in
                ZStack {
                    // 1. 底层始终保持「江湖」主界面在线渲染，顶底全屏贯通无断层
                    JianghuTabView(store: store, topSafeInset: topSafeInset)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // 2. 点击非「江湖」分页时，居中弹出非全屏圆角悬浮小窗
                    if store.selectedTab != .jianghu {
                        Color.black.opacity(0.36)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture {
                                closeFloatingPanel()
                            }
                            .transition(.opacity)

                        floatingModalCard(
                            for: store.selectedTab,
                            availableSize: CGSize(
                                width: contentGeo.size.width,
                                height: max(360, contentGeo.size.height - topSafeInset)
                            )
                        )
                        .padding(.top, topSafeInset * 0.5)
                        .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }

                    // 3. 房间人物 / 逃犯 / 地面器物察看居中弹窗（替代底部上下滑动抽屉）
                    if let entityDetail = store.activeEntitySheet {
                        Color.black.opacity(0.42)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture {
                                closeEntityPopup()
                            }
                            .transition(.opacity)

                        entityInspectPopupCard(
                            detail: entityDetail,
                            availableSize: CGSize(
                                width: contentGeo.size.width,
                                height: max(360, contentGeo.size.height - topSafeInset)
                            )
                        )
                        .padding(.top, topSafeInset * 0.5)
                        .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }

                    // 4. 点击「查看」人物武学激发 / 师父授业 / 随从武学居中弹窗（替代底部上下滑动抽屉）
                    if store.isShowingMasterSheet {
                        Color.black.opacity(0.42)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture {
                                closeMasterPopup()
                            }
                            .transition(.opacity)

                        masterPopupCard(
                            availableSize: CGSize(
                                width: contentGeo.size.width,
                                height: max(360, contentGeo.size.height - topSafeInset)
                            )
                        )
                        .padding(.top, topSafeInset * 0.5)
                        .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }

                    // 5. 背包器物端详 / 已穿戴装备察看居中弹窗（叠加于人物面板之上，替代底部滑动抽屉）
                    if let packItem = store.selectedPackItemForDetail {
                        Color.black.opacity(0.42)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture {
                                closePackItemPopup()
                            }
                            .transition(.opacity)

                        packItemPopupCard(
                            item: packItem,
                            availableSize: CGSize(
                                width: contentGeo.size.width,
                                height: max(360, contentGeo.size.height - topSafeInset)
                            )
                        )
                        .padding(.top, topSafeInset * 0.5)
                        .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }

                    if let eqItem = store.selectedEquippedSlotForDetail {
                        Color.black.opacity(0.42)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture {
                                closeEquippedItemPopup()
                            }
                            .transition(.opacity)

                        equippedItemPopupCard(
                            equipped: eqItem,
                            availableSize: CGSize(
                                width: contentGeo.size.width,
                                height: max(360, contentGeo.size.height - topSafeInset)
                            )
                        )
                        .padding(.top, topSafeInset * 0.5)
                        .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }

                    // 6. 服务端驱动协议化大卡片面板 (`mode == .card`，与内置悬浮小窗保持完全一致的坐标与尺寸)
                    if let sdui = store.activeSduiModal, sdui.mode == .card {
                        Color.black.opacity(0.36)
                            .ignoresSafeArea()
                            .contentShape(Rectangle())
                            .onTapGesture {
                                store.dismissActiveSduiModal()
                            }
                            .transition(.opacity)

                        SduiFloatingCardView(
                            store: store,
                            modal: sdui,
                            availableSize: CGSize(
                                width: contentGeo.size.width,
                                height: max(360, contentGeo.size.height - topSafeInset)
                            )
                        )
                        .padding(.top, topSafeInset * 0.5)
                        .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeOut(duration: 0.18), value: store.selectedTab)
                .animation(.easeOut(duration: 0.18), value: store.activeEntitySheet?.id)
                .animation(.easeOut(duration: 0.18), value: store.isShowingMasterSheet)
                .animation(.easeOut(duration: 0.18), value: store.selectedPackItemForDetail?.id)
                .animation(.easeOut(duration: 0.18), value: store.selectedEquippedSlotForDetail?.id)
                .animation(.easeOut(duration: 0.18), value: store.activeSduiModal?.id)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            twoRowCompactDockBar(bottomSafeInset: bottomSafeInset)
        }
        .ignoresSafeArea(.container, edges: [.top, .bottom])
        .ignoresSafeArea(.keyboard, edges: .bottom)
        // NPC 商铺与交易抽屉
        .sheet(isPresented: $store.isShowingVendorSheet) {
            VendorShopSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.isShowingTradeSheet) {
            NpcGiveTradeSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.isShowingFollowerPackSheet) {
            FollowerPackSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $store.customForgeTargetItem) { item in
            CustomForgeSheet(store: store, item: item)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(
            isPresented: Binding(
                get: { store.activeSduiModal?.mode == .sheet },
                set: { isShown in
                    if !isShown, store.activeSduiModal?.mode == .sheet {
                        store.dismissActiveSduiModal()
                    }
                }
            )
        ) {
            if let sdui = store.activeSduiModal, sdui.mode == .sheet {
                SduiSheetContainerView(store: store, modal: sdui)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private func closeFloatingPanel() {
        WuxiaHaptics.lightTap()
        store.selectedTab = .jianghu
    }

    private func closeEntityPopup() {
        WuxiaHaptics.lightTap()
        store.activeEntitySheet = nil
        store.inspectedEntityEquipDesc = nil
    }

    private func closeMasterPopup() {
        WuxiaHaptics.lightTap()
        store.isShowingMasterSheet = false
        store.inspectedSkillDesc = nil
    }

    private func closePackItemPopup() {
        WuxiaHaptics.lightTap()
        store.selectedPackItemForDetail = nil
    }

    private func closeEquippedItemPopup() {
        WuxiaHaptics.lightTap()
        store.selectedEquippedSlotForDetail = nil
    }

    private func adaptiveCenteredPopupCard<BodyContent: View, TrailingChip: View>(
        icon: String,
        title: String,
        availableSize: CGSize,
        fixedFullCardHeight: Bool = false,
        onClose: @escaping () -> Void,
        @ViewBuilder trailingChip: () -> TrailingChip,
        @ViewBuilder content: () -> BodyContent
    ) -> some View {
        let cardWidth = max(280, availableSize.width - 28)
        let cardHeight = min(
            max(340, availableSize.height * 0.68),
            max(340, availableSize.height - 56)
        )
        let maxBodyHeight = max(220, cardHeight - 49)

        return VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(WuxiaTheme.cinnabarRed)

                Text(title)
                    .font(WuxiaTheme.sectionSerifFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)
                    .lineLimit(1)

                Spacer(minLength: 4)

                trailingChip()

                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(WuxiaTheme.primaryInk)
                        .frame(width: 34, height: 34)
                        .background(WuxiaTheme.elevatedSlotBackground, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭弹窗")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(WuxiaTheme.cardBackground)

            Divider()

            if fixedFullCardHeight {
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                AdaptivePopupScrollBody(maxHeight: maxBodyHeight) {
                    content()
                }
            }
        }
        .frame(width: cardWidth)
        .frame(height: fixedFullCardHeight ? cardHeight : nil)
        .background(WuxiaTheme.canvasBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.6), lineWidth: 1.05)
        )
        .shadow(color: .black.opacity(0.42), radius: 22, y: 8)
    }

    private func entityInspectPopupCard(detail: MudEntityDetail, availableSize: CGSize) -> some View {
        let live = store.roomEntities.first(where: { $0.id == detail.id })
        let isObject = detail.id.isEmpty || live?.isGroundObject == true
        return adaptiveCenteredPopupCard(
            icon: isObject ? "shippingbox.fill" : "person.text.rectangle.fill",
            title: isObject ? "器物与场景察看" : "人物察看",
            availableSize: availableSize,
            onClose: { closeEntityPopup() },
            trailingChip: { EmptyView() },
            content: {
                EntityInteractionSheet(
                    store: store,
                    detail: detail,
                    onClose: { closeEntityPopup() }
                )
            }
        )
    }

    private func masterPopupCard(availableSize: CGSize) -> some View {
        let isInspectMode = (store.activeInspectNpcId != nil && store.activeMasterId == nil && store.activeFollowerSkillOwnerId == nil)
        let title = store.masterOrFollowerTitle.isEmpty ? (isInspectMode ? "武学察看" : "师承授业") : store.masterOrFollowerTitle
        return adaptiveCenteredPopupCard(
            icon: isInspectMode ? "sparkles" : "figure.martial.arts",
            title: title,
            availableSize: availableSize,
            fixedFullCardHeight: !isInspectMode,
            onClose: { closeMasterPopup() },
            trailingChip: {
                if isInspectMode, let nid = store.activeInspectNpcId, !nid.isEmpty {
                    Button {
                        WuxiaHaptics.lightTap()
                        store.isShowingMasterSheet = false
                        store.inspectedSkillDesc = nil
                        store.sendCommand("select \(nid)")
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 10.5, weight: .bold))
                            Text("人物")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                        .padding(.horizontal, 9)
                        .frame(height: 30)
                        .background(WuxiaTheme.bronzeGold.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(WuxiaTheme.bronzeGold.opacity(0.45), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                }
            },
            content: {
                MasterTeachingSheet(
                    store: store,
                    onClose: { closeMasterPopup() }
                )
            }
        )
    }

    private func packItemPopupCard(item: MudPackItem, availableSize: CGSize) -> some View {
        adaptiveCenteredPopupCard(
            icon: "cube.box.fill",
            title: "器物端详",
            availableSize: availableSize,
            onClose: { closePackItemPopup() },
            trailingChip: { EmptyView() },
            content: {
                PackItemDetailSheet(
                    store: store,
                    item: item,
                    onOpenCustomForge: { target in
                        store.selectedPackItemForDetail = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                            store.customForgeTargetItem = target
                        }
                    },
                    onClose: { closePackItemPopup() }
                )
            }
        )
    }

    private func equippedItemPopupCard(equipped: MudEquippedSlotItem, availableSize: CGSize) -> some View {
        adaptiveCenteredPopupCard(
            icon: "shield.lefthalf.filled",
            title: "已穿戴装备",
            availableSize: availableSize,
            onClose: { closeEquippedItemPopup() },
            trailingChip: { EmptyView() },
            content: {
                EquippedSlotDetailSheet(
                    store: store,
                    equipped: equipped,
                    onClose: { closeEquippedItemPopup() }
                )
            }
        )
    }

    private func floatingWindowTitle(for tab: MudMainTab) -> String {
        switch tab {
        case .jianghu:
            return "江湖"
        case .characterPack:
            return store.playerName.isEmpty ? "人物与行囊" : "人物 · \(store.playerName)"
        case .martial:
            return "武道绝学"
        case .market:
            return "江湖坊市"
        case .realms:
            return "江湖副本"
        case .tasks:
            return "江湖历练"
        case .mail:
            return "飞鸽信箱"
        case .social:
            return "江湖人脉"
        case .rank:
            return "江湖风云榜"
        case .automation:
            return "设置"
        case .cultivation:
            return "武道养成"
        case .guide:
            return "江湖宝典 · 玩法攻略"
        }
    }

    private func floatingModalCard(for tab: MudMainTab, availableSize: CGSize) -> some View {
        let cardWidth = max(280, availableSize.width - 28)
        let cardHeight = min(
            max(340, availableSize.height * 0.68),
            max(340, availableSize.height - 56)
        )

        return VStack(spacing: 0) {
            // 统一紧凑悬浮窗顶栏（图标 + 标题 + 刷新 + × 关闭）
            HStack(spacing: 8) {
                Image(systemName: tab.sfSymbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(WuxiaTheme.cinnabarRed)

                Text(floatingWindowTitle(for: tab))
                    .font(WuxiaTheme.sectionSerifFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if tab != .automation && tab != .guide {
                    Button {
                        WuxiaHaptics.lightTap()
                        triggerTabRefresh(for: tab)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                            .frame(width: 34, height: 34)
                            .background(WuxiaTheme.elevatedSlotBackground, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("刷新当前窗口")
                }

                Button {
                    closeFloatingPanel()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(WuxiaTheme.primaryInk)
                        .frame(width: 34, height: 34)
                        .background(WuxiaTheme.elevatedSlotBackground, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭悬浮窗")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(WuxiaTheme.cardBackground)

            Divider()

            Group {
                switch tab {
                case .jianghu:
                    EmptyView()
                case .characterPack:
                    CharacterPackTabView(store: store)
                case .martial:
                    MartialTabView(store: store)
                case .market:
                    MarketTabView(store: store)
                case .realms:
                    JhFastTravelTabView(store: store)
                case .tasks:
                    TasksTabView(store: store)
                case .mail:
                    MailTabView(store: store)
                case .social:
                    SocialTabView(store: store)
                case .rank:
                    LeaderboardTabView(store: store)
                case .automation:
                    AutomationTabView(store: store)
                case .cultivation:
                    CultivationTabView(store: store)
                case .guide:
                    GuideTabView(store: store)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: cardWidth, height: cardHeight)
        .background(WuxiaTheme.canvasBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.55), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.38), radius: 22, y: 8)
    }

    private func twoRowCompactDockBar(bottomSafeInset: CGFloat) -> some View {
        let compactBottomPad = bottomSafeInset > 0 ? max(10, bottomSafeInset - 16) : 6

        return VStack(spacing: 0) {
            Divider()
            VStack(spacing: 4) {
                dockRow(tabs: MudMainTab.topRow)
                dockRow(tabs: MudMainTab.bottomRow)
            }
            .padding(.horizontal, 8)
            .padding(.top, 5)
            .padding(.bottom, compactBottomPad)
            .background(WuxiaTheme.cardBackground)
        }
    }

    private func dockRow(tabs: [MudMainTab]) -> some View {
        HStack(spacing: 5) {
            ForEach(tabs) { tab in
                let isSelected = store.selectedTab == tab
                let showDot = shouldShowBadge(for: tab)

                Button {
                    WuxiaHaptics.lightTap()
                    if tab == .jianghu || store.selectedTab == tab {
                        // 点击「江湖」或再次点击当前已打开的分页按钮 -> 关闭悬浮窗回到江湖主界面
                        store.selectedTab = .jianghu
                    } else {
                        store.selectedTab = tab
                        triggerTabRefresh(for: tab)
                    }
                } label: {
                    ZStack(alignment: .topTrailing) {
                        HStack(spacing: 3) {
                            Image(systemName: tab.sfSymbol)
                                .font(.system(size: 10.5, weight: isSelected ? .bold : .medium))
                            Text(tab.title)
                                .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(isSelected ? Color.white : WuxiaTheme.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(isSelected ? WuxiaTheme.cinnabarRed : WuxiaTheme.elevatedSlotBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(isSelected ? WuxiaTheme.cinnabarRed : WuxiaTheme.hairlineBorder, lineWidth: 0.8)
                        )

                        if showDot {
                            Circle()
                                .fill(isSelected ? Color.white : WuxiaTheme.cinnabarRed)
                                .frame(width: 6, height: 6)
                                .padding(3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func shouldShowBadge(for tab: MudMainTab) -> Bool {
        for alias in tab.badgeAliases {
            if let cnt = store.hudDockBadges[alias], cnt > 0 {
                return true
            }
        }
        switch tab {
        case .tasks:
            return store.hasUnreadEventBadge || store.tasks.contains(where: { $0.state == 2 })
        case .mail:
            return store.unreadMailCount > 0 || store.mailSummaries.contains(where: { $0.unclaimedCount > 0 })
        case .automation:
            return store.hasNewerOTAVersion
        default:
            return false
        }
    }

    private func triggerTabRefresh(for tab: MudMainTab) {
        store.triggerTabRefresh(for: tab)
    }
}
