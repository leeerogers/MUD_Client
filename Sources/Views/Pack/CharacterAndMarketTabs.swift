import SwiftUI

// MARK: - 1. 「人物」独立一级分页（11 部位穿戴纸娃娃 + 角色气脉属性 + 江湖称号）

struct CharacterTabView: View {
    @Bindable var store: MudGameStore

    @State private var subTab: Int = 0 // 0 穿戴装备, 1 气脉属性
    @State private var showFollowerScore: Bool = false
    @State private var inspectedEqSlot: MudEquippedSlotItem?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("人物视图", selection: $subTab) {
                    Text("穿戴装备 (11部位)").tag(0)
                    Text("气脉属性与称号").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: subTab) { _, idx in
                    if idx == 0 {
                        store.sendCommand("pack", fromAutomation: true)
                    } else {
                        store.sendCommand("score", fromAutomation: true)
                        store.sendCommand("score2", fromAutomation: true)
                    }
                }

                Divider()

                if subTab == 0 {
                    equippedPaperdollView
                } else {
                    characterScoreView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle(store.playerName.isEmpty ? "侠客人物" : store.playerName)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $inspectedEqSlot) { eq in
                EquippedSlotDetailSheet(store: store, equipped: eq)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private var equippedPaperdollView: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { idx in
                        let names = ["套装壹", "套装贰", "套装叁"]
                        WuxiaActionChip(
                            names[idx],
                            systemImage: store.activeEqGroup == idx ? "checkmark.seal.fill" : nil,
                            style: store.activeEqGroup == idx ? .primary : .secondary
                        ) {
                            store.sendCommand("eqgroup \(idx)")
                        }
                    }
                }
                .padding(.top, 6)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
                    ForEach(MudEquipSlot.allCases) { slot in
                        let equipped = store.equippedSlots[slot.rawValue]
                        WuxiaCard(padding: 11) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Label(slot.label, systemImage: slot.sfSymbol)
                                        .font(WuxiaTheme.captionFont.weight(.bold))
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                    Spacer()
                                    if let eq = equipped {
                                        GradeTagBadge(grade: eq.grade)
                                    }
                                }

                                if let eq = equipped {
                                    Button {
                                        store.inspectedPackItem = nil
                                        store.sendCommand("checkobj \(eq.id) from eq", fromAutomation: true)
                                        inspectedEqSlot = eq
                                    } label: {
                                        Text(MudRichText.parse(eq.rawName).attributed)
                                            .font(WuxiaTheme.subheadlineFont)
                                            .lineLimit(1)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)

                                    HStack(spacing: 6) {
                                        WuxiaActionChip("端详", style: .gold) {
                                            store.inspectedPackItem = nil
                                            store.sendCommand("checkobj \(eq.id) from eq", fromAutomation: true)
                                            inspectedEqSlot = eq
                                        }
                                        WuxiaActionChip("卸下", style: .secondary) {
                                            store.sendCommand("uneq \(eq.id)")
                                        }
                                    }
                                } else {
                                    Text("未穿戴")
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                        .frame(minHeight: 40)
                                }
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    private var characterScoreView: some View {
        let sc = (showFollowerScore ? store.followerScore : nil) ?? store.myScore
        return ScrollView {
            VStack(spacing: 12) {
                if store.followerScore != nil {
                    Picker("查看对象", selection: $showFollowerScore) {
                        Text("侠客本体").tag(false)
                        Text("随从面板").tag(true)
                    }
                    .pickerStyle(.segmented)
                }

                WuxiaCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            SealStatusBadge(String(sc.name.isEmpty ? "侠" : sc.name.prefix(1)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(sc.name.isEmpty ? store.playerName : sc.name)
                                    .font(WuxiaTheme.titleSerifFont)
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                Text("\(WuxiaTheme.realmName(for: sc.level)) · \(sc.family) · 师承 \(sc.master)")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                            }
                            Spacer()
                            WuxiaActionChip("刷新", style: .secondary) {
                                store.sendCommand("score")
                                store.sendCommand("score2")
                                store.sendCommand("score title")
                            }
                        }

                        Divider()

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
                            kvCell("武道经验", "\(sc.exp)")
                            kvCell("可用潜能", "\(sc.pot)")
                            kvCell("内力极限", "\(sc.limitMp)")
                            kvCell("门派功绩", "\(sc.gongji)")
                            kvCell("臂力", "\(sc.str) (+\(sc.strAdd))")
                            kvCell("根骨", "\(sc.con) (+\(sc.conAdd))")
                            kvCell("身法", "\(sc.dex) (+\(sc.dexAdd))")
                            kvCell("悟性", "\(sc.intStat) (+\(sc.intAdd))")
                        }
                    }
                }

                WuxiaCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("实战攻防与修炼效率")
                            .font(WuxiaTheme.sectionSerifFont)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
                            kvCell("攻击", "\(sc.gj)")
                            kvCell("防御", "\(sc.fy)")
                            kvCell("命中", "\(sc.mz)")
                            kvCell("躲闪", "\(sc.ds)")
                            kvCell("招架", "\(sc.zj)")
                            kvCell("暴击", sc.bj)
                            kvCell("最终增伤", sc.addSh)
                            kvCell("忽视防御", sc.diffFy)
                            kvCell("伤害减免", sc.diffSh)
                            kvCell("冷却缩减", sc.distime)
                            kvCell("打坐效率", sc.dazuoPer)
                            kvCell("学/练效率", "\(sc.studyPer)/\(sc.lianxiPer)")
                        }
                    }
                }

                if !sc.titles.isEmpty {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("江湖称号")
                                .font(WuxiaTheme.sectionSerifFont)
                            ForEach(Array(sc.titles.enumerated()), id: \.offset) { idx, t in
                                HStack {
                                    Text(t.title)
                                        .font(WuxiaTheme.subheadlineFont)
                                        .foregroundStyle(t.isActive ? WuxiaTheme.cinnabarRed : WuxiaTheme.primaryInk)
                                    Spacer()
                                    WuxiaActionChip(t.isActive ? "佩戴中" : "佩戴", style: t.isActive ? .gold : .secondary) {
                                        store.sendCommand("title \(idx)")
                                    }
                                }
                            }
                        }
                    }
                } else {
                    WuxiaActionChip("加载江湖称号库", systemImage: "rosette", style: .gold) {
                        store.sendCommand("score title")
                    }
                }
            }
            .padding(14)
        }
    }

    private func kvCell(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k)
                .font(.caption2)
                .foregroundStyle(WuxiaTheme.secondaryInk)
            Spacer()
            Text(v)
                .font(WuxiaTheme.monoNumberFont)
                .foregroundStyle(WuxiaTheme.primaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
    }
}

struct EquippedSlotDetailSheet: View {
    @Bindable var store: MudGameStore
    let equipped: MudEquippedSlotItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                GradeTagBadge(grade: equipped.grade)
                                Text(MudRichText.parse(equipped.rawName).attributed)
                                    .font(WuxiaTheme.titleSerifFont)
                            }
                            if let detail = store.inspectedPackItem, detail.id == equipped.id {
                                Divider()
                                Text(MudRichText.parse(detail.rawDesc).attributed)
                                    .font(WuxiaTheme.logBodyFont)
                                    .lineSpacing(3)
                            } else {
                                ProgressView("正在读取穿戴神兵属性…")
                                    .font(WuxiaTheme.captionFont)
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        WuxiaActionChip("卸回背包", style: .primary) {
                            store.sendCommand("uneq \(equipped.id)")
                            dismiss()
                        }
                        WuxiaActionChip(equipped.isLocked ? "解除锁定" : "锁定保护", style: .secondary) {
                            store.sendCommand("lockobj \(equipped.id)")
                            dismiss()
                        }
                    }
                }
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("已穿戴装备")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 2. 「商城」独立一级分页 (`dialog: "shop"`)

struct MallTabView: View {
    @Bindable var store: MudGameStore
    @State private var mallSubTab: Int = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text("元宝：\(store.mallYuanbao)")
                        .font(WuxiaTheme.captionFont.weight(.bold))
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                    Text("· 银两：\(MudCurrencyFormatter.formatCopper(store.mallCopper))")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                    Spacer()
                    Button("元宝换金") {
                        store.sendCommand("transmoney")
                    }
                    .font(WuxiaTheme.captionFont.weight(.semibold))
                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)
                .background(WuxiaTheme.cardBackground)

                Picker("商城分页", selection: $mallSubTab) {
                    Text("金币坊").tag(0)
                    Text("元宝阁").tag(1)
                    Text("奇珍兑").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .background(WuxiaTheme.cardBackground)

                Divider()

                let currentList = (mallSubTab < store.mallTabs.count) ? store.mallTabs[mallSubTab] : []
                ScrollView {
                    LazyVStack(spacing: 8) {
                        if currentList.isEmpty {
                            Text("正在加载商城奇珍…")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .padding(.top, 48)
                        } else {
                            ForEach(currentList) { entry in
                                WuxiaCard(padding: 11) {
                                    HStack {
                                        GradeTagBadge(grade: entry.grade)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(MudRichText.parse(entry.rawName).attributed)
                                                .font(WuxiaTheme.subheadlineFont)
                                            if !entry.rawDesc.isEmpty {
                                                Text(MudRichText.stripAllTags(entry.rawDesc))
                                                    .font(.caption2)
                                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                                    .lineLimit(2)
                                            }
                                            Text(mallSubTab == 0 ? MudCurrencyFormatter.formatCopper(entry.price) : "\(entry.price) 元宝")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(WuxiaTheme.bronzeGold)
                                        }
                                        Spacer()
                                        WuxiaActionChip("兑换", style: .primary) {
                                            store.sendCommand("shop \(entry.id) 1")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(14)
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("奇珍商城")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.sendCommand("shop")
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
        }
    }
}

// MARK: - 3. 「拍卖」独立一级分页 (`dialog: "pm"`)

struct AuctionTabView: View {
    @Bindable var store: MudGameStore

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text("持有银两：\(MudCurrencyFormatter.formatCopper(store.copperMoney))")
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                    Spacer()
                    Text("最后3分钟竞价自动顺延")
                        .font(.caption2)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)

                Divider()

                TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            if store.auctionItems.isEmpty {
                                Text("当前拍卖行暂无在拍珍品")
                                    .font(WuxiaTheme.subheadlineFont)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                    .padding(.top, 48)
                            } else {
                                ForEach(store.auctionItems) { lot in
                                    let rem = lot.remainingSeconds(at: timeline.date)
                                    WuxiaCard {
                                        VStack(alignment: .leading, spacing: 8) {
                                            HStack {
                                                Text(MudRichText.parse(lot.rawName).attributed)
                                                    .font(WuxiaTheme.sectionSerifFont)
                                                Spacer()
                                                Text(rem > 0 ? String(format: "%02d:%02d", rem / 60, rem % 60) : "即将结算")
                                                    .font(WuxiaTheme.monoNumberFont)
                                                    .foregroundStyle(rem < 60 ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                                            }

                                            HStack {
                                                Text("当前价：\(MudCurrencyFormatter.formatCopper(lot.currentPriceCopper))")
                                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                                Spacer()
                                                Text("领先：\(lot.currentBidder ?? "暂无出价")")
                                                    .font(WuxiaTheme.captionFont)
                                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                            }

                                            HStack(spacing: 7) {
                                                WuxiaActionChip("察看", style: .secondary) {
                                                    store.sendCommand("pm show \(lot.id)")
                                                }
                                                WuxiaActionChip("+10%", style: .gold) {
                                                    store.sendCommand("pm add \(lot.id) 10")
                                                }
                                                WuxiaActionChip("+50%", style: .gold) {
                                                    store.sendCommand("pm add \(lot.id) 50")
                                                }
                                                WuxiaActionChip("+100%", style: .primary) {
                                                    store.sendCommand("pm add \(lot.id) 100")
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(14)
                    }
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("全服拍卖行")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.sendCommand("pm list")
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
        }
    }
}
