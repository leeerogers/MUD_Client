import SwiftUI

/// 「行囊」纯净页：仅包含随身背包与随身仓库（穿戴装备、奇珍商城、拍卖行已拆为独立底部一级分页；NPC 商铺已改为就地弹窗）
struct PackTabView: View {
    @Bindable var store: MudGameStore

    @State private var mode: Int = 0 // 0 随身背包, 1 随身仓库
    @State private var bagFilterType: Int = -1
    @State private var selectedItemForSheet: MudPackItem?
    @State private var customForgeTarget: MudPackItem?

    private var filteredBagItems: [MudPackItem] {
        if bagFilterType < 0 { return store.packItems }
        return store.packItems.filter { $0.otype == bagFilterType }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("行囊切换", selection: $mode) {
                    Text("随身背包 (\(store.packItems.count)/\(store.maxPackCapacity))").tag(0)
                    Text("随身仓库 (\(store.warehouseUsedCount)/\(store.warehouseMaxCount))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: mode) { _, newMode in
                    if newMode == 0 {
                        store.sendCommand("pack", fromAutomation: true)
                    } else {
                        store.sendCommand("store", fromAutomation: true)
                    }
                }

                Divider()

                if mode == 0 {
                    bagSectionView
                } else {
                    warehouseSectionView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("随身行囊")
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

    // MARK: - 1. 随身背包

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
                Text("点击物品可端详属性、批量服用或精炼镶嵌")
                    .font(.caption2)
                    .foregroundStyle(WuxiaTheme.mutedInk)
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
                LazyVStack(spacing: 8) {
                    if filteredBagItems.isEmpty {
                        Text("行囊内暂无该类物品")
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
                                WuxiaCard(padding: 11) {
                                    HStack(spacing: 10) {
                                        GradeTagBadge(grade: item.grade)

                                        VStack(alignment: .leading, spacing: 2) {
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
                .padding(.bottom, 16)
            }
        }
    }

    // MARK: - 2. 随身仓库

    private var warehouseSectionView: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                if store.warehouseItems.isEmpty {
                    Text("仓库内暂无存物")
                        .font(WuxiaTheme.subheadlineFont)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                        .padding(.top, 48)
                } else {
                    ForEach(store.warehouseItems) { item in
                        WuxiaCard(padding: 11) {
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
                                WuxiaActionChip("取1件", style: .secondary) {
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
            .padding(14)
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
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .background(WuxiaTheme.cinnabarRed, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }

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
