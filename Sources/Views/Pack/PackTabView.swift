import SwiftUI

/// 随身背包与随身仓库子视图（内嵌于「人物」合并页的「背包 / 仓库」分段下）
struct PackTabView: View {
    enum EmbeddedMode {
        case bagOnly
        case warehouseOnly
    }

    @Bindable var store: MudGameStore
    var embeddedMode: EmbeddedMode = .bagOnly

    @State private var quickDropTarget: (item: MudPackItem, count: Int)?

    private var filteredBagItems: [MudPackItem] {
        if store.activeBagFilterType < 0 { return store.packItems }
        return store.packItems.filter { $0.otype == store.activeBagFilterType }
    }

    var body: some View {
        Group {
            switch embeddedMode {
            case .bagOnly:
                bagSectionView
            case .warehouseOnly:
                warehouseSectionView
            }
        }
        .sheet(item: $store.selectedPackItemForDetail) { item in
            PackItemDetailSheet(
                store: store,
                item: item,
                onOpenCustomForge: { target in
                    store.selectedPackItemForDetail = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        store.customForgeTargetItem = target
                    }
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $store.customForgeTargetItem) { item in
            CustomForgeSheet(store: store, item: item)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert("确认丢弃物品？", isPresented: Binding(
            get: { quickDropTarget != nil },
            set: { if !$0 { quickDropTarget = nil } }
        )) {
            Button("取消", role: .cancel) { quickDropTarget = nil }
            Button("确认丢弃", role: .destructive) {
                if let target = quickDropTarget {
                    store.sendCommand("drop \(target.count) \(target.item.id)")
                }
                quickDropTarget = nil
            }
        } message: {
            if let target = quickDropTarget {
                Text("即将丢弃 \(target.count)\(target.item.unit)「\(target.item.plainName)」，丢弃后无法找回。")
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
                        WuxiaActionChip(label, style: store.activeBagFilterType == code ? .primary : .secondary) {
                            store.activeBagFilterType = code
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button {
                    WuxiaHaptics.lightTap()
                    store.activeCultivationSubTab = .shibing
                    store.selectedTab = .cultivation
                    let sel = store.shibingState.selectedId
                    store.sendCommand(sel.isEmpty ? "shibing" : "shibing select \(sel)", fromAutomation: true)
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "sparkles")
                        Text("本命十兵")
                    }
                    .font(WuxiaTheme.captionFont.weight(.bold))
                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                }

                ForEach(store.hudPackLinks) { linkBtn in
                    Button {
                        WuxiaHaptics.lightTap()
                        if !linkBtn.cmd.isEmpty {
                            store.sendCommand(linkBtn.cmd)
                        }
                        store.executeSduiButtonEffects(linkBtn)
                    } label: {
                        HStack(spacing: 3) {
                            if !linkBtn.icon.isEmpty {
                                Image(systemName: linkBtn.icon)
                            }
                            Text(linkBtn.label)
                        }
                        .font(WuxiaTheme.captionFont.weight(.bold))
                        .foregroundStyle(linkBtn.style == "gold" ? WuxiaTheme.bronzeGold : WuxiaTheme.qiAzure)
                    }
                    .padding(.leading, 8)
                }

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
                                store.selectedPackItemForDetail = item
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

                                        if let customCmd = item.resolvedCustomActionCommand {
                                            let customChipStyle: WuxiaActionChip.Style = {
                                                switch item.customActionStyle {
                                                case "primary": return .primary
                                                case "gold": return .gold
                                                case "danger": return .danger
                                                default: return .secondary
                                                }
                                            }()
                                            WuxiaActionChip(item.primaryUseVerb, style: customChipStyle) {
                                                store.sendCommand(customCmd)
                                            }
                                        } else if item.isCustom {
                                            WuxiaActionChip("锻造", style: .gold) {
                                                store.customForgeTargetItem = item
                                            }
                                        } else if item.canEquip {
                                            WuxiaActionChip("穿戴", style: .primary) {
                                                store.sendCommand("eq \(item.id)")
                                            }
                                        } else if item.canUse {
                                            WuxiaActionChip(item.primaryUseVerb, style: .secondary) {
                                                store.sendCommand("use \(item.id)")
                                            }
                                        }
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if item.canEquip {
                                    Button {
                                        store.sendCommand("eq \(item.id)")
                                    } label: {
                                        Label("穿戴上身", systemImage: "shield.lefthalf.filled")
                                    }
                                }
                                if item.canUse {
                                    Button {
                                        store.sendCommand("use \(item.id)")
                                    } label: {
                                        Label("\(item.primaryUseVerb)一次", systemImage: "sparkles")
                                    }
                                }
                                Button {
                                    store.sendCommand("store \(item.count) \(item.id)")
                                } label: {
                                    Label("存入仓库", systemImage: "archivebox")
                                }
                                Button {
                                    store.sendCommand("lockobj \(item.id)")
                                } label: {
                                    Label(item.isLocked ? "解除锁定" : "锁定保护", systemImage: item.isLocked ? "lock.open" : "lock")
                                }
                                if !item.isLocked {
                                    Divider()
                                    Button(role: .destructive) {
                                        quickDropTarget = (item, 1)
                                    } label: {
                                        Label(item.count > 1 ? "丢弃 1 \(item.unit)" : "丢弃物品", systemImage: "trash")
                                    }
                                    if item.count > 1 {
                                        Button(role: .destructive) {
                                            quickDropTarget = (item, item.count)
                                        } label: {
                                            Label("全部丢弃（\(item.count)\(item.unit)）", systemImage: "trash.fill")
                                        }
                                    }
                                }
                            }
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
        VStack(spacing: 0) {
            HStack {
                Text("库容：\(store.warehouseUsedCount)/\(store.warehouseMaxCount)")
                    .font(WuxiaTheme.captionFont.weight(.semibold))
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                Spacer()
                Text("取物需身处钱庄或住宅内")
                    .font(.caption2)
                    .foregroundStyle(WuxiaTheme.mutedInk)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)

            if store.warehouseMaxCount > 200 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        let cats: [(Int, String)] = [(0, "丹药"), (1, "秘籍"), (2, "宝石"), (3, "材料"), (4, "装备")]
                        ForEach(cats, id: \.0) { cat in
                            WuxiaActionChip(
                                cat.1,
                                style: store.warehouseCategory == cat.0 ? .primary : .secondary
                            ) {
                                store.warehouseCategory = cat.0
                                store.sendCommand("store \(cat.0)", fromAutomation: true)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            ScrollView {
                LazyVStack(spacing: 8) {
                    if store.warehouseItems.isEmpty {
                        Text("仓库当前分类暂无存物")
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
}

/// 单个物品端详、批量使用 (`use <count> <id>` / `use all <id>`)、分解确认、精炼镶嵌抽屉
struct PackItemDetailSheet: View {
    @Bindable var store: MudGameStore
    let item: MudPackItem
    let onOpenCustomForge: (MudPackItem) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var batchUseCount: Double = 1
    @State private var confirmDecompose = false
    @State private var confirmDropSingle = false
    @State private var showDropMultiSheet = false
    @State private var confirmUnjinglian = false

    private var liveItem: MudPackItem {
        store.packItems.first(where: { $0.id == item.id }) ?? item
    }

    var body: some View {
        let curItem = liveItem
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                GradeTagBadge(grade: curItem.grade)
                                Text(MudRichText.parse(curItem.rawName).attributed)
                                    .font(WuxiaTheme.titleSerifFont)
                                Spacer()
                                Text("×\(curItem.count)")
                                    .font(WuxiaTheme.monoNumberFont)
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                            }

                            if let detail = store.inspectedPackItem, detail.id == curItem.id {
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
                                            store.sendCommand("jinglian \(curItem.id) ok")
                                            store.sendCommand("checkobj \(curItem.id) from item", fromAutomation: true)
                                            store.sendCommand("jinglian \(curItem.id)", fromAutomation: true)
                                        }
                                        WuxiaActionChip("一键满星", style: .gold) {
                                            store.sendCommand("jinglian \(curItem.id) full")
                                            store.sendCommand("checkobj \(curItem.id) from item", fromAutomation: true)
                                            store.sendCommand("jinglian \(curItem.id)", fromAutomation: true)
                                        }
                                    }
                                }

                                if let xq = detail.xiangqianDesc {
                                    Divider()
                                    Text(MudRichText.parse(xq).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                    ForEach(detail.inlayStones) { stone in
                                        WuxiaActionChip("镶嵌 \(stone.name)", style: .gold) {
                                            store.sendCommand("xiangqian \(curItem.id) \(stone.cmd)")
                                            store.sendCommand("pack", fromAutomation: true)
                                            store.sendCommand("checkobj \(curItem.id) from item", fromAutomation: true)
                                            store.sendCommand("xiangqian \(curItem.id)", fromAutomation: true)
                                        }
                                    }
                                }

                                if !detail.commands.isEmpty {
                                    Divider()
                                    HStack(spacing: 8) {
                                        ForEach(detail.commands) { act in
                                            WuxiaActionChip(act.name, style: .gold) {
                                                store.sendCommand("packitem \(act.cmd) \(curItem.id)")
                                                dismiss()
                                            }
                                        }
                                    }
                                }
                            } else {
                                ProgressView("正在查验器物详情…")
                                    .font(WuxiaTheme.captionFont)
                            }
                        }
                    }

                    if curItem.canUse && curItem.count > 1 {
                        let verb = curItem.primaryUseVerb
                        WuxiaCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text(verb == "使用" ? "批量服用/使用：\(Int(batchUseCount)) \(curItem.unit)" : "批量\(verb)：\(Int(batchUseCount)) \(curItem.unit)")
                                        .font(WuxiaTheme.subheadlineFont)
                                    Spacer()
                                    WuxiaActionChip("全部\(verb)", style: .gold) {
                                        store.sendCommand("use all \(curItem.id)")
                                        dismiss()
                                    }
                                }
                                Slider(value: $batchUseCount, in: 1...Double(max(2, curItem.count)), step: 1)
                                    .tint(WuxiaTheme.cinnabarRed)
                                WuxiaActionChip("确认\(verb) \(Int(batchUseCount)) \(curItem.unit)", style: .primary) {
                                    store.sendCommand("use \(Int(batchUseCount)) \(curItem.id)")
                                    dismiss()
                                }
                            }
                        }
                    }

                    if curItem.isCustom {
                        Button {
                            onOpenCustomForge(curItem)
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
                        if curItem.canEquip {
                            WuxiaActionChip("穿戴上身", style: .primary) {
                                store.sendCommand("eq \(curItem.id)"); dismiss()
                            }
                            WuxiaActionChip("精炼升星", style: .gold) {
                                store.sendCommand("jinglian \(curItem.id)")
                            }
                            WuxiaActionChip("宝石镶嵌", style: .gold) {
                                store.sendCommand("xiangqian \(curItem.id)")
                            }
                            WuxiaActionChip("清除精炼", style: .secondary) {
                                confirmUnjinglian = true
                            }
                            WuxiaActionChip("摘除宝石", style: .secondary) {
                                store.sendCommand("unxiangqian \(curItem.id) all")
                                store.sendCommand("pack", fromAutomation: true)
                                dismiss()
                            }
                        }
                        if curItem.canUse {
                            WuxiaActionChip("\(curItem.primaryUseVerb)一次", style: .primary) {
                                store.sendCommand("use \(curItem.id)"); dismiss()
                            }
                            WuxiaActionChip("设为快捷", style: .secondary) {
                                store.sendCommand("shortcut \(curItem.id)"); dismiss()
                            }
                        }
                        if curItem.canStudy {
                            WuxiaActionChip("研读秘籍", style: .primary) {
                                store.sendCommand("study \(curItem.id)"); dismiss()
                            }
                        }
                        if curItem.canOpen {
                            WuxiaActionChip("开启礼包", style: .primary) {
                                store.sendCommand("open \(curItem.id)"); dismiss()
                            }
                        }
                        if curItem.canCombine {
                            WuxiaActionChip("合成 1 次", style: .gold) {
                                store.sendCommand("combine \(curItem.id)"); dismiss()
                            }
                            let maxBatch = curItem.combineCount > 0 ? (curItem.count / curItem.combineCount) : 1
                            if maxBatch > 1 {
                                WuxiaActionChip("全部合成 (\(maxBatch)次)", style: .primary) {
                                    store.sendCommand("combine \(curItem.id) \(maxBatch)"); dismiss()
                                }
                            }
                        }
                        WuxiaActionChip(curItem.isLocked ? "解除锁定" : "锁定保护", style: .secondary) {
                            store.sendCommand("lockobj \(curItem.id)"); dismiss()
                        }
                        WuxiaActionChip("存入仓库", style: .secondary) {
                            store.sendCommand("store \(curItem.count) \(curItem.id)"); dismiss()
                        }
                        if curItem.canEquip && !curItem.isLocked {
                            WuxiaActionChip("分解装备", style: .danger) {
                                if curItem.grade >= 5 {
                                    confirmDecompose = true
                                } else {
                                    store.sendCommand("fenjie \(curItem.id)"); dismiss()
                                }
                            }
                        }
                        if !curItem.isLocked {
                            WuxiaActionChip("丢弃物品", style: .danger) {
                                if curItem.count > 1 {
                                    showDropMultiSheet = true
                                } else {
                                    confirmDropSingle = true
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
            .alert("确认清除精炼等级？", isPresented: $confirmUnjinglian) {
                Button("取消", role: .cancel) {}
                Button("确认清除", role: .destructive) {
                    store.sendCommand("unjinglian \(item.id)")
                    dismiss()
                }
            } message: {
                Text("清除后装备恢复初始星级，并全额退还已投入的玄晶或元晶（需扣除少量银两手续费）。")
            }
            .alert("确认丢弃该物品？", isPresented: $confirmDropSingle) {
                Button("取消", role: .cancel) {}
                Button("确认丢弃", role: .destructive) {
                    store.sendCommand("drop 1 \(item.id)")
                    dismiss()
                }
            } message: {
                Text("即将丢弃 1\(item.unit)「\(item.plainName)」，丢弃后无法找回。")
            }
            .confirmationDialog("选择丢弃「\(item.plainName)」的数量", isPresented: $showDropMultiSheet, titleVisibility: .visible) {
                Button("丢弃 1 \(item.unit)", role: .destructive) {
                    store.sendCommand("drop 1 \(item.id)")
                    dismiss()
                }
                let sliderCnt = Int(batchUseCount)
                if sliderCnt > 1 && sliderCnt < item.count {
                    Button("丢弃 \(sliderCnt) \(item.unit)", role: .destructive) {
                        store.sendCommand("drop \(sliderCnt) \(item.id)")
                        dismiss()
                    }
                }
                Button("全部丢弃（共 \(item.count) \(item.unit)）", role: .destructive) {
                    store.sendCommand("drop \(item.count) \(item.id)")
                    dismiss()
                }
                Button("取消", role: .cancel) {}
            }
        }
    }
}
