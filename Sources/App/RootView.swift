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

/// 四栏原生底部标签栏（严格遵循 Apple HIG：4 栏纯导航、系统原生半透明/Liquid Glass 材质、带未读红点角标）
struct MainTabShellView: View {
    @Bindable var store: MudGameStore

    var body: some View {
        TabView(selection: $store.selectedTab) {
            JianghuTabView(store: store)
                .tabItem {
                    Label(MudMainTab.jianghu.title, systemImage: MudMainTab.jianghu.sfSymbol)
                }
                .tag(MudMainTab.jianghu)

            PackTabView(store: store)
                .tabItem {
                    Label(MudMainTab.pack.title, systemImage: MudMainTab.pack.sfSymbol)
                }
                .tag(MudMainTab.pack)

            MartialTabView(store: store)
                .tabItem {
                    Label(MudMainTab.martial.title, systemImage: MudMainTab.martial.sfSymbol)
                }
                .tag(MudMainTab.martial)

            CourtyardTabView(store: store)
                .tabItem {
                    Label(MudMainTab.courtyard.title, systemImage: MudMainTab.courtyard.sfSymbol)
                }
                .badge(store.unreadMailCount + (store.hasUnreadEventBadge ? 1 : 0))
                .tag(MudMainTab.courtyard)
        }
        .tint(WuxiaTheme.cinnabarRed)
        .onChange(of: store.selectedTab) { _, newTab in
            switch newTab {
            case .jianghu:
                break
            case .pack:
                store.sendCommand("pack", fromAutomation: true)
            case .martial:
                store.sendCommand("score", fromAutomation: true)
                store.sendCommand("cha", fromAutomation: true)
            case .courtyard:
                store.sendCommand("tasks", fromAutomation: true)
                store.sendCommand("message", fromAutomation: true)
            }
        }
    }
}
