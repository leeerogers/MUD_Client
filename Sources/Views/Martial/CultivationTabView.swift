import SwiftUI

/// 「养成」武道进阶中心：统一整合「大小周天经脉」「宗师自创武功」「铸剑庐本命十兵」三大养成体系
struct CultivationTabView: View {
    @Bindable var store: MudGameStore

    var body: some View {
        VStack(spacing: 0) {
            // 顶栏常驻显示可用潜能、最大内力与当前境界
            HStack(spacing: 10) {
                HStack(spacing: 3) {
                    Text("潜能：")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                    Text("\(store.myScore.pot)")
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(WuxiaTheme.jadeGreen)
                }

                Spacer(minLength: 6)

                HStack(spacing: 3) {
                    Text("内力：")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                    Text("\(store.myScore.maxMp)")
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(WuxiaTheme.qiAzure)
                }

                Text("·")
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.mutedInk)

                Text(WuxiaTheme.realmName(for: store.myScore.level))
                    .font(WuxiaTheme.captionFont.weight(.bold))
                    .foregroundStyle(WuxiaTheme.bronzeGold)
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 3)
            .background(WuxiaTheme.cardBackground)

            Picker("养成体系", selection: $store.activeCultivationSubTab) {
                ForEach(MudCultivationSubTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(WuxiaTheme.cardBackground)
            .onChange(of: store.activeCultivationSubTab) { _, tab in
                refreshSubTab(tab)
            }

            Divider()

            switch store.activeCultivationSubTab {
            case .meridian:
                MeridianCultivationView(store: store)
            case .zichuang:
                ZichuangMartialView(store: store)
            case .shibing:
                ScrollView {
                    ShibingSoulPanelView(
                        store: store,
                        onNavigateToJianghu: {
                            store.selectedTab = .jianghu
                        }
                    )
                    .padding(14)
                }
                .background(WuxiaTheme.canvasBackground)
            }
        }
        .background(WuxiaTheme.canvasBackground)
        .onAppear {
            refreshSubTab(store.activeCultivationSubTab)
        }
    }

    private func refreshSubTab(_ tab: MudCultivationSubTab) {
        switch tab {
        case .meridian:
            store.sendCommand("jingmai", fromAutomation: true)
        case .zichuang:
            store.sendCommand("zichuang", fromAutomation: true)
        case .shibing:
            let sel = store.shibingState.selectedId
            store.sendCommand(sel.isEmpty ? "shibing" : "shibing select \(sel)", fromAutomation: true)
            store.sendCommand("pack", fromAutomation: true)
        }
    }
}
