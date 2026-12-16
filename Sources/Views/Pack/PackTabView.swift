import SwiftUI

/// 「行囊」总览页：随身背包 | 11 部位穿戴纸娃娃 | 仓库与商铺 | 全服拍卖行 | 奇珍商城
struct PackTabView: View {
    @Bindable var store: MudGameStore

    enum SectionTab: Int, CaseIterable {
        case bag = 0
        case equipped = 1
        case storeAndVendor = 2
        case auction = 3
        case mall = 4

        var title: String {
            switch self {
            case .bag: return "背包"
            case .equipped: return "穿戴"
            case .storeAndVendor: return "库铺"
            case .auction: return "拍卖"
            case .mall: return "商城"
            }
        }
    }

    @State private var activeSection: SectionTab = .bag
    @State private var bagFilterType: Int = -1 // -1 全部, 4 装备, 0 道具, 1 秘籍, 2 宝石, 3 资源
    @State private var storeSubMode: Int = 0 // 0 随身仓库, 1 当前商铺
    @State private var mallSubTab: Int = 0
    @State private var selectedItemForSheet: MudPackItem?
    @State private var customForgeTarget: MudPackItem?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("行囊分区", selection: $activeSection) {
                    ForEach(SectionTab.allCases, id: \.rawValue) { sec in
                        Text(sec.title).tag(sec)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: activeSection) { _, newSec in
                    switch newSec {
                    case .bag, .equipped:
                        store.sendCommand("pack", fromAutomation: true)
                    case .storeAndVendor:
                        if storeSubMode == 0 {
                            store.sendCommand("store", fromAutomation: true)
                        }
                    case .auction:
                        store.sendCommand("pm list", fromAutomation: true)
                    case .mall:
                        store.sendCommand("shop", fromAutomation: true)
                    }
                }

                Divider()

                switch activeSection {
                case .bag:
                    bagSectionView
                case .equipped:
                    equippedPaperdollView
                case .storeAndVendor:
                    storeAndVendorView
                case .auction:
                    auctionHouseView
                case .mall:
                    mallShopView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("行囊百宝")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Text(MudCurrencyFormatter.formatCopper(store.copperMoney))
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                }
            }
            .sheet(item: $selectedItemForSheet) { item in
                PackItemDetailSheet(
                    store: store,
                    item: item,
                    onOpenCustomForge: { target in
                        selectedItemForSheet = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            customForgeTarget = target
                        }
                    }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(item: $customForgeTarget) { item in
                CustomForgeSheet(store: store, item: item)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: - 1. 背包物品列表与分类筛选

    private var filteredBagItems: [MudPackItem] {
        if bagFilterType < 0 { return store.packItems }
        return store.packItems.filter { $0.otype == bagFilterType }
    }

    private var bagSectionView: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    let filters: [(Int, String)] = [(-1, "全部"), (4, "装备"), (0, "丹药"), (1, "秘籍"), (2, "宝石"), (3, "材料")]
                    ForEach(0..<filters.count, id: \.self) { idx in
                        let code = filters[idx].0
                        let label = filters[idx].1
                        WuxiaActionChip(label, style: bagFilterType == code ? .primary : .secondary) {
                            bagFilterType = code
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("负重：\(store.packItems.count) / \(store.maxPackCapacity)")
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                Spacer()
                Button("一键入库") {
                    store.sendCommand("store all")
                }
                .font(WuxiaTheme.captionFont.weight(.semibold))
                .foregroundStyle(WuxiaTheme.bronzeGold)
                .padding(.trailing, 10)

                Button("出售杂物") {
                    store.sendCommand("sell all")
                }
                .font(WuxiaTheme.captionFont.weight(.semibold))
                .foregroundStyle(WuxiaTheme.cinnabarRed)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)

            ScrollView {
                LazyVStack(spacing: 9) {
                    if filteredBagItems.isEmpty {
                        Text("行囊空空如也")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                            .padding(.top, 48)
                    } else {
                        ForEach(filteredBagItems) { item in
                            Button {
                                WuxiaHaptics.lightTap()
                                store.inspectedPackItem = nil
                                store.sendCommand("checkobj \(item.id) from item", fromAutomation: true)
                                selectedItemForSheet = item
                            } label: {
                                WuxiaCard(padding: 12) {
                                    HStack(spacing: 10) {
                                        GradeTagBadge(grade: item.grade)

                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 5) {
                                                Text(MudRichText.parse(item.rawName).attributed)
                                                    .font(WuxiaTheme.subheadlineFont)
                                                if item.isLocked {
                                                    Image(systemName: "lock.fill")
                                                        .font(.caption2)
                                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                                }
                                                if item.isCustom {
                                                    Text("自制")
                                                        .font(.caption2.weight(.bold))
                                                        .foregroundStyle(.white)
                                                        .padding(.horizontal, 5)
                                                        .padding(.vertical, 1)
                                                        .background(WuxiaTheme.cinnabarRed, in: RoundedRectangle(cornerRadius: 4))
                                                }
                                            }
                                            Text("数量：\(item.count)\(item.unit) · 估值 \(MudCurrencyFormatter.formatCopper(item.value))")
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }

                                        Spacer()

                                        if item.isCustom {
                                            WuxiaActionChip("锻造", style: .gold) {
                                                customForgeTarget = item
                                            }
                                        } else if item.canEquip {
                                            WuxiaActionChip("穿戴", style: .primary) {
                                                store.sendCommand("eq \(item.id)")
                                            }
                                        } else if item.canUse {
                                            WuxiaActionChip("使用", style: .secondary) {
                                                store.sendCommand("use \(item.id)")
                                            }
                                        }
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 20)
            }
        }
    }

    // MARK: - 2. 11 部位穿戴纸娃娃 + 3 套装备预设 (`eqgroup 0..2`)

    private var equippedPaperdollView: some View {
        ScrollView {
            VStack(spacing: 14) {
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
                .padding(.top, 8)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(MudEquipSlot.allCases) { slot in
                        let equipped = store.equippedSlots[slot.rawValue]
                        WuxiaCard(padding: 12) {
                            VStack(alignment: .leading, spacing: 8) {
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
                                    Text(MudRichText.parse(eq.rawName).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                        .lineLimit(1)

                                    HStack(spacing: 8) {
                                        WuxiaActionChip("卸下", style: .secondary) {
                                            store.sendCommand("uneq \(eq.id)")
                                        }
                                        Button {
                                            store.sendCommand("lockobj \(eq.id)")
                                        } label: {
                                            Image(systemName: eq.isLocked ? "lock.fill" : "lock.open")
                                                .foregroundStyle(eq.isLocked ? WuxiaTheme.bronzeGold : WuxiaTheme.mutedInk)
                                                .frame(width: 44, height: 44)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                } else {
                                    Text("未穿戴")
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                        .frame(minHeight: 44)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 24)
        }
    }

    // MARK: - 3. 随身仓库与 NPC 商铺 (`dialog: "list"`)

    private var storeAndVendorView: some View {
        VStack(spacing: 0) {
            Picker("库铺切换", selection: $storeSubMode) {
                Text("随身仓库 (\(store.warehouseUsedCount)/\(store.warehouseMaxCount))").tag(0)
                Text(store.vendorSellerId == nil ? "NPC商铺" : store.vendorTitle).tag(1)
            }
            .pickerStyle(.segmented)
            .padding(12)
            .onChange(of: storeSubMode) { _, mode in
                if mode == 0 {
                    store.sendCommand("store", fromAutomation: true)
                }
            }

            if storeSubMode == 0 {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        if store.warehouseItems.isEmpty {
                            Text("仓库内暂无存物")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .padding(.top, 40)
                        } else {
                            ForEach(store.warehouseItems) { item in
                                WuxiaCard(padding: 12) {
                                    HStack {
                                        GradeTagBadge(grade: item.grade)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(MudRichText.parse(item.rawName).attributed)
                                                .font(WuxiaTheme.subheadlineFont)
                                            Text("库存：\(item.count)\(item.unit)")
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }
                                        Spacer()
                                        WuxiaActionChip("取出一件", style: .secondary) {
                                            store.sendCommand("qu 1 \(item.id)")
                                        }
                                        if item.count > 1 {
                                            WuxiaActionChip("全取", style: .primary) {
                                                store.sendCommand("qu \(item.count) \(item.id)")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        if let hint = store.vendorCurrencyHint {
                            Text(hint)
                                .font(WuxiaTheme.captionFont.weight(.bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                                .padding(.vertical, 4)
                        }
                        if store.vendorItems.isEmpty || store.vendorSellerId == nil {
                            Text("请在江湖房间内点击商人/军需官选择「购买/兑换」打开商铺")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .multilineTextAlignment(.center)
                                .padding(32)
                        } else {
                            ForEach(store.vendorItems) { v in
                                WuxiaCard(padding: 12) {
                                    HStack {
                                        GradeTagBadge(grade: v.grade)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(MudRichText.parse(v.rawName).attributed)
                                                .font(WuxiaTheme.subheadlineFont)
                                            Text("单价：\(MudCurrencyFormatter.formatCopper(v.price))\(v.stockCount >= 0 ? " · 余 \(v.stockCount)" : "")")
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }
                                        Spacer()
                                        if let seller = store.vendorSellerId {
                                            WuxiaActionChip("购买", style: .primary) {
                                                store.sendCommand("buy 1 \(v.id) from \(seller)")
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }
            }
        }
    }

    // MARK: - 4. 全服拍卖行 (`dialog: "pm"`)

    private var auctionHouseView: some View {
        VStack(spacing: 8) {
            HStack {
                Text("全服珍宝竞拍（秒级倒计时）")
                    .font(WuxiaTheme.captionFont.weight(.semibold))
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                Spacer()
                WuxiaActionChip("刷新拍品", systemImage: "arrow.clockwise", style: .secondary) {
                    store.sendCommand("pm list")
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)

            TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if store.auctionItems.isEmpty {
                            Text("当前拍卖行暂无在拍珍品")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .padding(.top, 40)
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
                                            Text("领先者：\(lot.currentBidder ?? "暂无出价")")
                                                .font(WuxiaTheme.captionFont)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }

                                        HStack(spacing: 8) {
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
                    .padding(.horizontal, 14)
                    .padding(.bottom, 20)
                }
            }
        }
    }

    // MARK: - 5. 奇珍商城 (`dialog: "shop"`)

    private var mallShopView: some View {
        VStack(spacing: 8) {
            HStack {
                Text("元宝：\(store.mallYuanbao)")
                    .font(WuxiaTheme.captionFont.weight(.bold))
                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                Text("· 铜钱：\(MudCurrencyFormatter.formatCopper(store.mallCopper))")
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

            Picker("商城分页", selection: $mallSubTab) {
                Text("金币坊").tag(0)
                Text("元宝阁").tag(1)
                Text("奇珍兑").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)

            let currentList = (mallSubTab < store.mallTabs.count) ? store.mallTabs[mallSubTab] : []
            ScrollView {
                LazyVStack(spacing: 9) {
                    ForEach(currentList) { entry in
                        WuxiaCard(padding: 12) {
                            HStack {
                                GradeTagBadge(grade: entry.grade)
                                VStack(alignment: .leading, spacing: 3) {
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
                .padding(.horizontal, 14)
                .padding(.bottom, 20)
            }
        }
    }
}

/// 单个物品端详、批量使用 (`use <count> <id>` / `use all <id>`)、分解确认、精炼镶嵌抽屉
struct PackItemDetailSheet: View {
    @Bindable var store: MudGameStore
    let item: MudPackItem
    let onOpenCustomForge: (MudPackItem) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var batchUseCount: Double = 1
    @State private var confirmDecompose = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                GradeTagBadge(grade: item.grade)
                                Text(MudRichText.parse(item.rawName).attributed)
                                    .font(WuxiaTheme.titleSerifFont)
                                Spacer()
                                Text("×\(item.count)")
                                    .font(WuxiaTheme.monoNumberFont)
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                            }

                            if let detail = store.inspectedPackItem, detail.id == item.id {
                                Divider()
                                Text(MudRichText.parse(detail.rawDesc).attributed)
                                    .font(WuxiaTheme.logBodyFont)
                                    .lineSpacing(3)

                                if let jl = detail.jinglianDesc {
                                    Divider()
                                    Text(MudRichText.parse(jl).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                    HStack(spacing: 10) {
                                        WuxiaActionChip("精炼一级", style: .primary) {
                                            store.sendCommand("jinglian \(item.id) ok")
                                        }
                                        WuxiaActionChip("一键满星", style: .gold) {
                                            store.sendCommand("jinglian \(item.id) full")
                                        }
                                    }
                                }

                                if let xq = detail.xiangqianDesc {
                                    Divider()
                                    Text(MudRichText.parse(xq).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                    ForEach(detail.inlayStones) { stone in
                                        WuxiaActionChip("镶嵌 \(stone.name)", style: .gold) {
                                            store.sendCommand("xiangqian \(item.id) \(stone.cmd)")
                                        }
                                    }
                                }
                            } else {
                                ProgressView("正在查验器物详情…")
                                    .font(WuxiaTheme.captionFont)
                            }
                        }
                    }

                    // 批量使用滑动条（对接 Batch 1 新增 `use <数量> <id>` 与 `use all <id>`）
                    if item.canUse && item.count > 1 {
                        WuxiaCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("批量服用/使用：\(Int(batchUseCount)) \(item.unit)")
                                        .font(WuxiaTheme.subheadlineFont)
                                    Spacer()
                                    WuxiaActionChip("全部使用", style: .gold) {
                                        store.sendCommand("use all \(item.id)")
                                        dismiss()
                                    }
                                }
                                Slider(value: $batchUseCount, in: 1...Double(max(2, item.count)), step: 1)
                                    .tint(WuxiaTheme.cinnabarRed)
                                WuxiaActionChip("确认使用 \(Int(batchUseCount)) \(item.unit)", style: .primary) {
                                    store.sendCommand("use \(Int(batchUseCount)) \(item.id)")
                                    dismiss()
                                }
                            }
                        }
                    }

                    if item.isCustom {
                        Button {
                            onOpenCustomForge(item)
                        } label: {
                            Label("进入神兵锻造工坊（洗练 · 升阳 · 神材熔铸 · 题名）", systemImage: "flame.fill")
                                .font(.system(.subheadline, design: .serif, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(WuxiaTheme.cinnabarRed, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }

                    // 常用操作矩阵
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        if item.canEquip {
                            WuxiaActionChip("穿戴上身", style: .primary) {
                                store.sendCommand("eq \(item.id)"); dismiss()
                            }
                            WuxiaActionChip("精炼升星", style: .gold) {
                                store.sendCommand("jinglian \(item.id)")
                            }
                            WuxiaActionChip("宝石镶嵌", style: .gold) {
                                store.sendCommand("xiangqian \(item.id)")
                            }
                        }
                        if item.canUse {
                            WuxiaActionChip("使用一次", style: .primary) {
                                store.sendCommand("use \(item.id)"); dismiss()
                            }
                            WuxiaActionChip("设为快捷", style: .secondary) {
                                store.sendCommand("shortcut \(item.id)"); dismiss()
                            }
                        }
                        if item.canStudy {
                            WuxiaActionChip("研读秘籍", style: .primary) {
                                store.sendCommand("study \(item.id)"); dismiss()
                            }
                        }
                        if item.canOpen {
                            WuxiaActionChip("开启礼包", style: .primary) {
                                store.sendCommand("open \(item.id)"); dismiss()
                            }
                        }
                        if item.canCombine {
                            WuxiaActionChip("合成宝石", style: .gold) {
                                store.sendCommand("combine \(item.id)"); dismiss()
                            }
                        }
                        WuxiaActionChip(item.isLocked ? "解除锁定" : "锁定保护", style: .secondary) {
                            store.sendCommand("lockobj \(item.id)"); dismiss()
                        }
                        WuxiaActionChip("存入仓库", style: .secondary) {
                            store.sendCommand("store \(item.count) \(item.id)"); dismiss()
                        }
                        if item.canEquip && !item.isLocked {
                            WuxiaActionChip("分解装备", style: .danger) {
                                if item.grade >= 5 {
                                    confirmDecompose = true
                                } else {
                                    store.sendCommand("fenjie \(item.id)"); dismiss()
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("器物端详")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .alert("确认分解高阶珍宝？", isPresented: $confirmDecompose) {
                Button("取消", role: .cancel) {}
                Button("确认分解", role: .destructive) {
                    store.sendCommand("fenjie \(item.id) ok")
                    dismiss()
                }
            } message: {
                Text("该装备为橙/红高阶神兵，分解后装备将销毁并按星级退还玄晶/元晶。")
            }
        }
    }
}
