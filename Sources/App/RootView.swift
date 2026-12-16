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

/// 七栏超薄扁平底导壳层（替代臃肿的原生 83pt UITabBar，大幅压低底栏高度，并将人物/商城/拍卖拆分为独立一级分页，NPC 商铺与师父授业均就地弹窗）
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
                    case .pack:
                        PackTabView(store: store)
                    case .character:
                        CharacterTabView(store: store)
                    case .martial:
                        MartialTabView(store: store)
                    case .mall:
                        MallTabView(store: store)
                    case .auction:
                        AuctionTabView(store: store)
                    case .courtyard:
                        CourtyardTabView(store: store)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                slimBottomDockBar(bottomSafeInset: bottomSafe)
            }
            .ignoresSafeArea(.container, edges: .bottom)
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        // NPC 商铺与师父授业在当前所处页面直接弹出抽屉，绝不强制切去行囊或武学页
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

    private func slimBottomDockBar(bottomSafeInset: CGFloat) -> some View {
        let badgeCount = store.unreadMailCount + (store.hasUnreadEventBadge ? 1 : 0)
        // 紧贴底部安全区（比系统默认 TabBar 矮约 28pt，同时避开 Home Indicator 手势条）
        let compactBottomPad = bottomSafeInset > 0 ? max(10, bottomSafeInset - 16) : 6

        return VStack(spacing: 0) {
            Divider()
            HStack(spacing: 0) {
                ForEach(MudMainTab.allCases) { tab in
                    let isSelected = store.selectedTab == tab
                    Button {
                        guard store.selectedTab != tab else { return }
                        WuxiaHaptics.lightTap()
                        store.selectedTab = tab
                        triggerTabRefresh(for: tab)
                    } label: {
                        VStack(spacing: 2) {
                            ZStack(alignment: .topTrailing) {
                                Image(systemName: tab.sfSymbol)
                                    .font(.system(size: 14, weight: isSelected ? .bold : .medium))
                                    .frame(height: 16)

                                if tab == .courtyard && badgeCount > 0 {
                                    Circle()
                                        .fill(WuxiaTheme.cinnabarRed)
                                        .frame(width: 7, height: 7)
                                        .offset(x: 5, y: -2)
                                }
                            }

                            Text(tab.title)
                                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(isSelected ? WuxiaTheme.cinnabarRed : WuxiaTheme.secondaryInk)
                        .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? WuxiaTheme.cinnabarRed.opacity(0.11) : Color.clear)
                                .padding(.horizontal, 3)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 4)
            .padding(.bottom, compactBottomPad)
            .background(WuxiaTheme.cardBackground)
        }
    }

    private func triggerTabRefresh(for tab: MudMainTab) {
        switch tab {
        case .jianghu:
            break
        case .pack:
            store.sendCommand("pack", fromAutomation: true)
        case .character:
            store.sendCommand("pack", fromAutomation: true)
            store.sendCommand("score", fromAutomation: true)
            store.sendCommand("score2", fromAutomation: true)
        case .martial:
            store.sendCommand("cha", fromAutomation: true)
        case .mall:
            store.sendCommand("shop", fromAutomation: true)
        case .auction:
            store.sendCommand("pm list", fromAutomation: true)
        case .courtyard:
            store.sendCommand("tasks", fromAutomation: true)
            store.sendCommand("message", fromAutomation: true)
        }
    }
}
