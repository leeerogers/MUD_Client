import SwiftUI

/// 自制神兵专属工坊抽屉（对接 Batch 3：`xilian` 词条洗练锁定、`ronglian` 5 阳升星与 20 种神材晋升红装、`rename` 汉字题名）
struct CustomForgeSheet: View {
    @Bindable var store: MudGameStore
    let item: MudPackItem
    @Environment(\.dismiss) private var dismiss

    enum ForgeTab: Int, CaseIterable {
        case xilian = 0
        case ronglian = 1
        case rename = 2
        case shibing = 3

        var title: String {
            switch self {
            case .xilian: return "洗练"
            case .ronglian: return "升阳神材"
            case .rename: return "题名"
            case .shibing: return "本命十兵"
            }
        }
    }

    @State private var activeTab: ForgeTab = .xilian
    @State private var customTitleDraft: String = ""

    private var liveItem: MudPackItem {
        store.packItems.first(where: { $0.id == item.id }) ?? item
    }

    var body: some View {
        let curItem = liveItem
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    WuxiaCard {
                        HStack {
                            GradeTagBadge(grade: curItem.grade)
                            Text(MudRichText.parse(curItem.rawName).attributed)
                                .font(WuxiaTheme.titleSerifFont)
                            Spacer()
                            Text("自制神兵")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                        }
                    }

                    Picker("锻造工序", selection: $activeTab) {
                        ForEach(ForgeTab.allCases, id: \.rawValue) { t in
                            Text(t.title).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: activeTab) { _, tab in
                        triggerPanelRefresh(for: tab)
                    }

                    switch activeTab {
                    case .xilian, .ronglian:
                        liveForgeInteractivePanel
                    case .rename:
                        renamePanel
                    case .shibing:
                        ShibingSoulPanelView(
                            store: store,
                            preferredWeaponId: item.id,
                            onNavigateToJianghu: {
                                dismiss()
                                store.selectedTab = .jianghu
                            }
                        )
                    }
                }
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("铸剑庐 · 神兵工坊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        store.sendCommand("ronglian close", fromAutomation: true)
                        store.sendCommand("pack", fromAutomation: true)
                        dismiss()
                    }
                }
            }
            .onAppear {
                triggerPanelRefresh(for: activeTab)
            }
        }
    }

    private func triggerPanelRefresh(for tab: ForgeTab) {
        store.forgeConsoleLines.removeAll()
        store.latestContextCommands.removeAll()
        switch tab {
        case .xilian:
            store.sendCommand("xilian \(item.id)")
        case .ronglian:
            store.sendCommand("ronglian \(item.id)")
        case .rename:
            store.sendCommand("ronglian close", fromAutomation: true)
        case .shibing:
            store.sendCommand("ronglian close", fromAutomation: true)
            store.sendCommand("shibing select \(item.id)", fromAutomation: true)
        }
    }

    private var liveForgeInteractivePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            WuxiaCard {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(activeTab == .xilian ? "当前词条与锁定状态" : "词条升阳 (1~5☀) 与神材觉醒")
                            .font(WuxiaTheme.sectionSerifFont)
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        Spacer()
                        Button("刷新面板") {
                            triggerPanelRefresh(for: activeTab)
                        }
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                    }
                    Divider()

                    if store.forgeConsoleLines.isEmpty {
                        Text("正在同步炉火词条状态…（请确保装备已卸下置于背包中）")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    } else {
                        ForEach(Array(store.forgeConsoleLines.suffix(12))) { line in
                            Text(line.parsed.attributed)
                                .font(WuxiaTheme.subheadlineFont)
                        }
                    }
                }
            }

            // 服务端下发的实时交互按钮（按当前分栏严格隔离 `xilian ` 与 `ronglian ` 指令，杜绝串栏）
            let expectedPrefix = (activeTab == .xilian) ? "xilian " : "ronglian "
            let relevantCmds = store.latestContextCommands.filter {
                $0.cmd.hasPrefix(expectedPrefix)
            }
            if !relevantCmds.isEmpty {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(relevantCmds) { btn in
                        let isPrimary = btn.cmd == "xilian do" || btn.cmd.contains("forge_")
                        WuxiaActionChip(btn.name, style: isPrimary ? .primary : .gold) {
                            store.forgeConsoleLines.removeAll()
                            store.sendCommand(btn.cmd)
                        }
                    }
                }
            } else if activeTab == .xilian {
                WuxiaActionChip("重铸词条 (xilian do)", systemImage: "sparkles", style: .primary) {
                    store.sendCommand("xilian do")
                }
            }
        }
    }

    private var renamePanel: some View {
        WuxiaCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("赋予神兵传世名号")
                    .font(WuxiaTheme.sectionSerifFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)
                Text("请输入 2~6 个纯汉字（需先将装备卸下放入背包），题名后装备描述将镌刻你的侠名。")
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                TextField("例如：赤霄太阿 / 玄天龙渊", text: $customTitleDraft)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 46)
                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))

                WuxiaActionChip("镌刻题名", systemImage: "pencil.and.outline", style: .primary) {
                    store.renameCustomEquipment(itemId: item.id, newChineseName: customTitleDraft)
                    customTitleDraft = ""
                }
            }
        }
    }
}
