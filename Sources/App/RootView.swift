import SwiftUI

struct RootView: View {
    @Bindable var store: MudGameStore
    @State private var promptInputDraft: String = ""

    var body: some View {
        ZStack(alignment: .top) {
            WuxiaTheme.canvasBackground
                .ignoresSafeArea()

            switch store.sessionStage {
            case .unauthenticated:
                AuthContainerView(store: store)
            case .roleSelection:
                RoleSelectionView(store: store)
            case .inWorld:
                MainTabShellView(store: store)
            }

            // 断线自动热重连顶部悬浮胶囊
            if case let .reconnecting(attempt) = store.connectionPhase, store.sessionStage != .unauthenticated {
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
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            // 比武切磋 / 组队邀请全局悬浮提醒 (`type: "warn"`)
            if let warn = store.activeWarnToast {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) {
                        Image(systemName: "bell.badge.fill")
                            .foregroundStyle(WuxiaTheme.cinnabarRed)
                        Text(MudRichText.parse(warn.rawContent).attributed)
                            .font(WuxiaTheme.subheadlineFont)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button {
                            if warn.commands.contains(where: { $0.cmd == "quxiao" }) {
                                store.sendCommand("quxiao", fromAutomation: true)
                            }
                            store.activeWarnToast = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                    }
                    if !warn.commands.isEmpty {
                        HStack(spacing: 10) {
                            ForEach(warn.commands) { btn in
                                WuxiaActionChip(btn.name, style: .primary) {
                                    store.sendCommand(btn.cmd)
                                    store.activeWarnToast = nil
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(WuxiaTheme.cinnabarRed.opacity(0.45), lineWidth: 1)
                )
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .shadow(color: .black.opacity(0.16), radius: 12, y: 4)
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
                        WuxiaActionChip("取消", style: .secondary) {
                            store.pendingInputPrompt = nil
                            store.lastSubmittedInputPrompt = nil
                            promptInputDraft = ""
                            store.sendCommand(prompt.cancelCommand)
                        }
                        Spacer()
                        WuxiaActionChip("确认提交", systemImage: "checkmark.circle.fill", style: .primary) {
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
        .onChange(of: store.pendingInputPrompt?.id) { _, _ in
            if store.pendingInputPrompt != nil {
                promptInputDraft = ""
            }
        }
    }

    private func submitPendingPrompt(_ prompt: MudPendingInputPrompt) {
        let trimmed = promptInputDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.lastSubmittedInputPrompt = prompt
        store.pendingInputPrompt = nil
        promptInputDraft = ""
        store.sendCommand(trimmed)
    }
}

/// 底部双排十格紧凑导航壳层 + 居中圆角悬浮小窗：
/// 底层始终常驻「江湖」主界面（不切换、不全屏遮盖），点击其余 9 个分页在屏幕中央弹出带 × 关闭的圆角悬浮卡片。
/// 第一排：江湖 · 人物 · 武学 · 坊市 · 副本
/// 第二排：历练 · 信箱 · 社交 · 榜单 · 机关
struct MainTabShellView: View {
    @Bindable var store: MudGameStore

    var body: some View {
        GeometryReader { geo in
            let bottomSafe = geo.safeAreaInsets.bottom
            VStack(spacing: 0) {
                GeometryReader { contentGeo in
                    ZStack {
                        // 1. 底层始终保持「江湖」主界面在线渲染，四周留出实时场景与战报视野
                        JianghuTabView(store: store)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        // 2. 点击非「江湖」分页时，居中弹出非全屏圆角悬浮小窗
                        if store.selectedTab != .jianghu {
                            Color.black.opacity(0.36)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    closeFloatingPanel()
                                }
                                .transition(.opacity)

                            floatingModalCard(
                                for: store.selectedTab,
                                availableSize: contentGeo.size
                            )
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .animation(.easeOut(duration: 0.18), value: store.selectedTab)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                twoRowCompactDockBar(bottomSafeInset: bottomSafe)
            }
            .ignoresSafeArea(.container, edges: .bottom)
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        // NPC 商铺与师父授业在当前所处页面直接弹出半高抽屉
        .sheet(isPresented: $store.isShowingVendorSheet) {
            VendorShopSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.isShowingMasterSheet) {
            MasterTeachingSheet(store: store)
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
    }

    private func closeFloatingPanel() {
        WuxiaHaptics.lightTap()
        store.selectedTab = .jianghu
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
            return "机关挂机"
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

                if tab != .automation {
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
        switch tab {
        case .tasks:
            return store.hasUnreadEventBadge || store.tasks.contains(where: { $0.state == 2 })
        case .mail:
            return store.unreadMailCount > 0
        default:
            return false
        }
    }

    private func triggerTabRefresh(for tab: MudMainTab) {
        switch tab {
        case .jianghu:
            break
        case .characterPack:
            store.sendCommand("pack", fromAutomation: true)
            store.sendCommand("score", fromAutomation: true)
            store.sendCommand("score2", fromAutomation: true)
            store.sendCommand("score title", fromAutomation: true)
        case .martial:
            store.sendCommand("score", fromAutomation: true)
            store.sendCommand("cha", fromAutomation: true)
        case .market:
            store.sendCommand("shop", fromAutomation: true)
            store.sendCommand("pm list", fromAutomation: true)
        case .realms:
            store.sendCommand("jh", fromAutomation: true)
        case .tasks:
            store.sendCommand("tasks", fromAutomation: true)
            store.sendCommand("events", fromAutomation: true)
        case .mail:
            store.sendCommand("message", fromAutomation: true)
        case .social:
            store.sendCommand("relation", fromAutomation: true)
            store.sendCommand("team", fromAutomation: true)
            store.sendCommand("party load", fromAutomation: true)
        case .rank:
            store.sendCommand("stats score", fromAutomation: true)
        case .automation:
            break
        }
    }
}
