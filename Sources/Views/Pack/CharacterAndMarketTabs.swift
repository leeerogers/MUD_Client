import SwiftUI

// MARK: - 1. 「人物」合并页（随身背包 | 11部位穿戴 | 气脉属性与称号 | 随身仓库）

struct CharacterPackTabView: View {
    @Bindable var store: MudGameStore

    enum SubSection: Int, CaseIterable {
        case bag = 0
        case equipped = 1
        case score = 2
        case warehouse = 3

        var title: String {
            switch self {
            case .bag: return "背包"
            case .equipped: return "穿戴"
            case .score: return "属性"
            case .warehouse: return "仓库"
            }
        }
    }

    @State private var showFollowerScore: Bool = false
    @State private var inspectedEqSlot: MudEquippedSlotItem?

    var body: some View {
        VStack(spacing: 0) {
            // 顶部常驻：境界 · 潜能 · 负重 · 银两 一览条
            HStack(spacing: 10) {
                    Text(WuxiaTheme.realmName(for: store.realmLevel))
                        .font(WuxiaTheme.captionFont.weight(.bold))
                        .foregroundStyle(WuxiaTheme.cinnabarRed)

                    HStack(spacing: 3) {
                        Text("潜能")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Text("\(store.myScore.pot)")
                            .font(WuxiaTheme.monoNumberFont)
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                    }

                    HStack(spacing: 3) {
                        Text("负重")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Text("\(store.packItems.count)/\(store.maxPackCapacity)")
                            .font(WuxiaTheme.monoNumberFont)
                            .foregroundStyle(WuxiaTheme.primaryInk)
                    }

                    Spacer(minLength: 4)

                    Text(MudCurrencyFormatter.formatCopper(store.copperMoney))
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .padding(.bottom, 4)
                .background(WuxiaTheme.cardBackground)

                Picker("人物与行囊", selection: $store.activeCharacterSection) {
                    ForEach(SubSection.allCases, id: \.rawValue) { sec in
                        Text(sec.title).tag(sec.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.bottom, 7)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: store.activeCharacterSection) { _, rawSec in
                    switch SubSection(rawValue: rawSec) ?? .bag {
                    case .bag, .equipped:
                        store.sendCommand("pack", fromAutomation: true)
                    case .score:
                        store.sendCommand("score", fromAutomation: true)
                        store.sendCommand("score2", fromAutomation: true)
                        store.sendCommand("score title", fromAutomation: true)
                    case .warehouse:
                        let cmd = store.warehouseMaxCount > 200 ? "store \(store.warehouseCategory)" : "store"
                        store.sendCommand(cmd, fromAutomation: true)
                    }
                }

                Divider()

                switch SubSection(rawValue: store.activeCharacterSection) ?? .bag {
                case .bag:
                    PackTabView(store: store, embeddedMode: .bagOnly)
                case .equipped:
                    equippedPaperdollView
                case .score:
                    characterScoreView
                case .warehouse:
                    PackTabView(store: store, embeddedMode: .warehouseOnly)
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .sheet(item: $inspectedEqSlot) { eq in
                EquippedSlotDetailSheet(store: store, equipped: eq)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
    }

    private var equippedPaperdollView: some View {
        ScrollView {
            VStack(spacing: 10) {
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
                .padding(.top, 4)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(MudEquipSlot.allCases) { slot in
                        let equipped = store.equippedSlots[slot.rawValue]
                        WuxiaCard(padding: 10) {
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
                                        .frame(minHeight: 36)
                                }
                            }
                        }
                    }
                }
            }
            .padding(12)
        }
    }

    private var characterScoreView: some View {
        let sc = (showFollowerScore ? store.followerScore : nil) ?? store.myScore
        return ScrollView {
            VStack(spacing: 10) {
                if store.followerScore != nil {
                    Picker("查看对象", selection: $showFollowerScore) {
                        Text("侠客本体").tag(false)
                        Text("随从面板").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: showFollowerScore) { _, isFlw in
                        if isFlw, let fid = store.followerScore?.id, !fid.isEmpty {
                            store.sendCommand("score \(fid)", fromAutomation: true)
                            store.sendCommand("score2 \(fid)", fromAutomation: true)
                        } else {
                            store.sendCommand("score", fromAutomation: true)
                            store.sendCommand("score2", fromAutomation: true)
                            store.sendCommand("score title", fromAutomation: true)
                        }
                    }
                }

                WuxiaCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        let realmLabel = sc.levelTitle.isEmpty ? WuxiaTheme.realmName(for: sc.level) : sc.levelTitle
                        HStack {
                            SealStatusBadge(String(sc.name.isEmpty ? "侠" : sc.name.prefix(1)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(sc.name.isEmpty ? store.playerName : sc.name)
                                    .font(WuxiaTheme.titleSerifFont)
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                Text("\(realmLabel) · \(sc.family) · 师承 \(sc.master)")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                            }
                            Spacer()
                            if !showFollowerScore {
                                WuxiaActionChip("分配先天", style: .gold) {
                                    store.sendCommand("fenpei")
                                }
                            }
                            WuxiaActionChip("刷新", style: .secondary) {
                                if showFollowerScore, let fid = store.followerScore?.id, !fid.isEmpty {
                                    store.sendCommand("score \(fid)")
                                    store.sendCommand("score2 \(fid)")
                                } else {
                                    store.sendCommand("score")
                                    store.sendCommand("score2")
                                    store.sendCommand("score title")
                                }
                            }
                        }

                        Divider()

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            kvCell("可用潜能", "\(sc.pot)")
                            kvCell("武道经验", "\(sc.exp)")
                            kvCell("内力极限", "\(sc.limitMp)")
                            kvCell("当前精力", sc.jingliText.isEmpty ? "\(sc.jingli)" : sc.jingliText)
                            kvCell("门派功绩", "\(sc.gongji)")
                            kvCell("年岁容貌", "\(sc.age) · 貌\(sc.per)")
                            kvCell("臂力", "\(sc.str) (+\(sc.strAdd))")
                            kvCell("根骨", "\(sc.con) (+\(sc.conAdd))")
                            kvCell("身法", "\(sc.dex) (+\(sc.dexAdd))")
                            kvCell("悟性", "\(sc.intStat) (+\(sc.intAdd))")
                        }
                    }
                }

                WuxiaCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("实战攻防与修炼效率")
                            .font(WuxiaTheme.sectionSerifFont)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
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
                    WuxiaCard(padding: 12) {
                        VStack(alignment: .leading, spacing: 7) {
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
                                        store.sendCommand("score title", fromAutomation: true)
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
            .padding(12)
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
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 7))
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
                                    .lineSpacing(2)
                            } else {
                                ProgressView("正在读取穿戴神兵属性…")
                                    .font(WuxiaTheme.captionFont)
                            }
                        }
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        WuxiaActionChip("卸回背包", style: .primary) {
                            store.sendCommand("uneq \(equipped.id)")
                            dismiss()
                        }
                        WuxiaActionChip(equipped.isLocked ? "解除锁定" : "锁定保护", style: .secondary) {
                            store.sendCommand("lockobj \(equipped.id)")
                            dismiss()
                        }
                        if equipped.canUse {
                            WuxiaActionChip("施展主动效果", style: .gold) {
                                store.sendCommand("use \(equipped.id)")
                                dismiss()
                            }
                        }
                        if equipped.slotIndex == MudEquipSlot.weapon.rawValue || equipped.canUse {
                            WuxiaActionChip("设为快捷动作", style: .gold) {
                                store.sendCommand("shortcut \(equipped.id)")
                                dismiss()
                            }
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

// MARK: - 2. 「坊市」合并页（奇珍商城 + 全服拍卖行）

struct MarketTabView: View {
    @Bindable var store: MudGameStore

    var body: some View {
        VStack(spacing: 0) {
            Picker("坊市切换", selection: $store.activeMarketMode) {
                Text("奇珍商城").tag(0)
                Text("全服拍卖行").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(WuxiaTheme.cardBackground)
            .onChange(of: store.activeMarketMode) { _, mode in
                if mode == 0 {
                    store.sendCommand("shop", fromAutomation: true)
                } else {
                    store.sendCommand("pm list", fromAutomation: true)
                }
            }

            Divider()

            if store.activeMarketMode == 0 {
                mallContentView
            } else {
                auctionContentView
            }
        }
        .background(WuxiaTheme.canvasBackground)
    }

    private var mallContentView: some View {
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
            .padding(.vertical, 7)

            Picker("商城分类", selection: $store.activeMallSubTab) {
                Text("金币坊").tag(0)
                Text("元宝阁").tag(1)
                Text("奇珍兑").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .padding(.bottom, 7)

            let currentList = (store.activeMallSubTab < store.mallTabs.count) ? store.mallTabs[store.activeMallSubTab] : []
            ScrollView {
                LazyVStack(spacing: 8) {
                    if currentList.isEmpty {
                        if store.activeMallSubTab == 2 {
                            VStack(spacing: 8) {
                                Image(systemName: "sparkles.rectangle.stack")
                                    .font(.title2)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                Text("暂未开启")
                                    .font(WuxiaTheme.sectionSerifFont)
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                Text("奇珍兑换与限时活动坊市将于后续开放")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 52)
                        } else {
                            Text(store.hasLoadedMallShop ? "当前分类暂无上架商品" : "正在加载商城商品…")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .padding(.top, 44)
                        }
                    } else {
                        ForEach(currentList) { entry in
                            let bought = entry.boughtCount ?? 0
                            let isSoldOut = (entry.limitCount ?? 0) > 0 && bought >= (entry.limitCount ?? 0)
                            WuxiaCard(padding: 10) {
                                HStack {
                                    GradeTagBadge(grade: entry.grade)
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(MudRichText.parse(entry.rawName).attributed)
                                                .font(WuxiaTheme.subheadlineFont)
                                            if let lim = entry.limitCount, lim > 0 {
                                                Text("(\(bought)/\(lim))")
                                                    .font(.caption2.monospacedDigit())
                                                    .foregroundStyle(isSoldOut ? WuxiaTheme.cinnabarRed : WuxiaTheme.secondaryInk)
                                            }
                                        }
                                        if !entry.rawDesc.isEmpty {
                                            Text(MudRichText.stripAllTags(entry.rawDesc))
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                                .lineLimit(2)
                                        }
                                        mallPriceLabel(for: entry, tab: store.activeMallSubTab)
                                    }
                                    Spacer()
                                    if isSoldOut {
                                        Text("已售罄")
                                            .font(WuxiaTheme.captionFont.weight(.semibold))
                                            .foregroundStyle(WuxiaTheme.mutedInk)
                                            .padding(.horizontal, 8)
                                    } else {
                                        WuxiaActionChip("兑换", style: .primary) {
                                            store.sendCommand("shop \(entry.id) 1")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
            }
        }
    }

    @ViewBuilder
    private func mallPriceLabel(for entry: MudMallEntry, tab: Int) -> some View {
        let hasDiscount = entry.discountRatio < 0.999
        if tab == 0 {
            // 服务端金币坊 `value` 单位为「两黄金」(1 两黄金 = 10000 铜钱，支持 0.5 两黄金 = 50 两白银等小数定价)
            let origCopper = max(1, Int((entry.price * 10000.0).rounded()))
            let finalCopper = max(1, Int((Double(origCopper) * entry.discountRatio).rounded(.down)))
            HStack(spacing: 6) {
                Text(MudCurrencyFormatter.formatCopper(finalCopper))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                if hasDiscount {
                    Text(MudCurrencyFormatter.formatCopper(origCopper))
                        .font(.caption2)
                        .strikethrough()
                        .foregroundStyle(WuxiaTheme.mutedInk)
                }
            }
        } else if tab == 1 {
            let origYb = max(1, Int(entry.price.rounded()))
            let finalYb = max(1, Int((entry.price * entry.discountRatio).rounded(.down)))
            HStack(spacing: 6) {
                Text("\(finalYb) 元宝")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                if hasDiscount {
                    Text("\(origYb) 元宝")
                        .font(.caption2)
                        .strikethrough()
                        .foregroundStyle(WuxiaTheme.mutedInk)
                }
            }
        } else {
            let finalAct = max(1, Int((entry.price * entry.discountRatio).rounded(.down)))
            Text("\(finalAct) \(store.mallActCurrencyName)")
                .font(.caption2.weight(.bold))
                .foregroundStyle(WuxiaTheme.jadeGreen)
        }
    }

    private var auctionContentView: some View {
        let paimaiSummary = store.mailSummaries.first(where: { $0.id == "paimai" })
        let paimaiUnclaimed = paimaiSummary?.unclaimedCount ?? 0

        return VStack(spacing: 0) {
            HStack {
                Text("银两：\(MudCurrencyFormatter.formatCopper(store.copperMoney))")
                    .font(WuxiaTheme.captionFont.weight(.semibold))
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                Spacer()
                Text("最后3分钟竞价顺延 · 成交发往信箱")
                    .font(.caption2)
                    .foregroundStyle(WuxiaTheme.mutedInk)
            }
            .padding(.horizontal, 16)
            .padding(.top, 7)
            .padding(.bottom, 5)

            HStack(spacing: 8) {
                Image(systemName: paimaiUnclaimed > 0 ? "envelope.badge.fill" : "envelope")
                    .font(.caption)
                    .foregroundStyle(paimaiUnclaimed > 0 ? WuxiaTheme.bronzeGold : WuxiaTheme.secondaryInk)
                Text(paimaiUnclaimed > 0 ? "有 \(paimaiUnclaimed) 件拍得珍品已在信箱候领" : "竞拍成交物品将由飞鸽送至「信箱」查收")
                    .font(.caption2.weight(paimaiUnclaimed > 0 ? .semibold : .regular))
                    .foregroundStyle(paimaiUnclaimed > 0 ? WuxiaTheme.bronzeGold : WuxiaTheme.secondaryInk)
                    .lineLimit(1)
                Spacer(minLength: 4)
                WuxiaActionChip(
                    paimaiUnclaimed > 0 ? "前往信箱(\(paimaiUnclaimed))" : "前往信箱",
                    systemImage: "envelope.open",
                    style: paimaiUnclaimed > 0 ? .gold : .secondary
                ) {
                    let hasPaimai = (paimaiSummary != nil)
                    store.selectedMailSenderId = hasPaimai ? "paimai" : nil
                    store.selectedTab = .mail
                    store.sendCommand("message", fromAutomation: true)
                    if hasPaimai {
                        store.sendCommand("message paimai", fromAutomation: true)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)

            if let notice = store.auctionNotice {
                HStack(spacing: 6) {
                    Image(systemName: notice.isError ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                        .font(.caption)
                    Text(MudRichText.stripAllTags(notice.text))
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                    Spacer()
                }
                .foregroundStyle(notice.isError ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 9) {
                        if store.auctionItems.isEmpty {
                            Text("当前拍卖行暂无在拍珍品")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .padding(.top, 44)
                        } else {
                            ForEach(store.auctionItems) { lot in
                                let isExpanded = store.inspectedAuctionDesc?.id == lot.id
                                WuxiaCard(padding: 11) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack {
                                            Text(MudRichText.parse(lot.rawName).attributed)
                                                .font(WuxiaTheme.sectionSerifFont)
                                            Spacer()
                                            TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
                                                let rem = lot.remainingSeconds(at: timeline.date)
                                                Text(rem > 0 ? String(format: "%02d:%02d", rem / 60, rem % 60) : "即将结算")
                                                    .font(WuxiaTheme.monoNumberFont)
                                                    .foregroundStyle(rem < 60 ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                                            }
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

                                        HStack(spacing: 6) {
                                            WuxiaActionChip(
                                                isExpanded ? "收起" : "信息",
                                                systemImage: isExpanded ? "chevron.up" : "info.circle",
                                                style: .secondary
                                            ) {
                                                if isExpanded {
                                                    withAnimation(.easeInOut(duration: 0.16)) {
                                                        store.inspectedAuctionDesc = nil
                                                    }
                                                } else {
                                                    store.sendCommand("pm show \(lot.id) inline", fromAutomation: true)
                                                }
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

                                        if let info = store.inspectedAuctionDesc, info.id == lot.id {
                                            Divider()
                                            Text(MudRichText.parse(info.rawDesc).attributed)
                                                .font(WuxiaTheme.logBodyFont)
                                                .lineSpacing(2)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .padding(10)
                                                .background(
                                                    WuxiaTheme.elevatedSlotBackground.opacity(0.75),
                                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                )
                                        }
                                    }
                                }
                                .id(lot.id)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)
                }
                .onChange(of: store.inspectedAuctionDesc?.id) { _, newId in
                    guard let newId else { return }
                    DispatchQueue.main.async {
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(newId)
                        }
                    }
                }
            }
        }
    }
}
