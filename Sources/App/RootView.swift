import SwiftUI

struct RootView: View {
    @Bindable var store: MudGameStore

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
        }
    }
}

/// 底部双排十格紧凑导航壳层：
/// 第一排：江湖 · 人物 · 武学 · 坊市 · 秘境
/// 第二排：历练 · 信箱 · 社交 · 榜单 · 机关（原「门庭」五大分类全部拆出独立直达）
struct MainTabShellView: View {
    @Bindable var store: MudGameStore

    var body: some View {
        GeometryReader { geo in
            let bottomSafe = geo.safeAreaInsets.bottom
            VStack(spacing: 0) {
                Group {
                    switch store.selectedTab {
                    case .jianghu:
                        JianghuTabView(store: store)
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

                twoRowCompactDockBar(bottomSafeInset: bottomSafe)
            }
            .ignoresSafeArea(.container, edges: .bottom)
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        // NPC 商铺与师父授业在当前所处页面直接弹出抽屉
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
                    guard store.selectedTab != tab else { return }
                    WuxiaHaptics.lightTap()
                    store.selectedTab = tab
                    triggerTabRefresh(for: tab)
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
