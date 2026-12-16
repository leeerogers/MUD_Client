import SwiftUI

// MARK: - 1. NPC / 随从「给予」物品与银两交互抽屉 (`dialog: "trade"`)

struct NpcGiveTradeSheet: View {
    @Bindable var store: MudGameStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Int = 0 // 0 赠予物品, 1 赠予银两
    @State private var goldAmountText: String = ""
    @State private var silverAmountText: String = ""
    @State private var copperAmountText: String = ""
    @State private var inspectedItemId: String?

    private var giveableItems: [MudPackItem] {
        store.packItems.filter { !$0.isLocked }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text("随身银两：\(MudCurrencyFormatter.formatCopper(store.copperMoney))")
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                    Spacer()
                    Text("对象：\(store.tradeTargetName)")
                        .font(WuxiaTheme.captionFont.weight(.bold))
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)

                Picker("给予类型", selection: $mode) {
                    Text("交付物品 (\(giveableItems.count))").tag(0)
                    Text("交付银两").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .background(WuxiaTheme.cardBackground)

                Divider()

                if mode == 0 {
                    giveItemsListView
                } else {
                    giveMoneyView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("给予 · \(store.tradeTargetName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                store.sendCommand("pack", fromAutomation: true)
            }
        }
    }

    private var giveItemsListView: some View {
        ScrollView {
            LazyVStack(spacing: 9) {
                if giveableItems.isEmpty {
                    Text("行囊中暂无可交付的未锁定物品")
                        .font(WuxiaTheme.subheadlineFont)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                        .padding(.top, 42)
                } else {
                    ForEach(giveableItems) { item in
                        let isExpanded = inspectedItemId == item.id && store.inspectedPackItem?.id == item.id
                        WuxiaCard(padding: 11) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    GradeTagBadge(grade: item.grade)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(MudRichText.parse(item.rawName).attributed)
                                            .font(WuxiaTheme.subheadlineFont)
                                        Text("持有 \(item.count)\(item.unit)")
                                            .font(.caption2)
                                            .foregroundStyle(WuxiaTheme.secondaryInk)
                                    }

                                    Spacer(minLength: 4)

                                    WuxiaActionChip(
                                        isExpanded ? "收起" : "信息",
                                        systemImage: isExpanded ? "chevron.up" : "info.circle",
                                        style: .secondary
                                    ) {
                                        if isExpanded {
                                            inspectedItemId = nil
                                        } else {
                                            inspectedItemId = item.id
                                            store.sendCommand("checkobj \(item.id) from item", fromAutomation: true)
                                        }
                                    }

                                    if let targetId = store.tradeTargetId {
                                        WuxiaActionChip("给1", style: .primary) {
                                            store.sendCommand("give \(targetId) 1 \(item.id)")
                                        }
                                        if item.count > 1 {
                                            WuxiaActionChip("全给", style: .gold) {
                                                store.sendCommand("give \(targetId) \(item.count) \(item.id)")
                                            }
                                        }
                                    }
                                }

                                if isExpanded, let detail = store.inspectedPackItem {
                                    Divider()
                                    Text(MudRichText.parse(detail.rawDesc).attributed)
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
                    }
                }
            }
            .padding(14)
        }
    }

    private var giveMoneyView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                WuxiaCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("快捷赠予银两（购置宅院 / 任务交付）")
                            .font(WuxiaTheme.sectionSerifFont)

                        let presets: [(label: String, copper: Int)] = [
                            ("1两白银", 100),
                            ("10两白银", 1_000),
                            ("1两黄金", 10_000),
                            ("10两黄金", 100_000),
                            ("50两黄金", 500_000),
                            ("200两黄金", 2_000_000)
                        ]

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(0..<presets.count, id: \.self) { idx in
                                let p = presets[idx]
                                WuxiaActionChip(p.label, style: .gold) {
                                    giveCopper(p.copper)
                                }
                            }
                        }
                    }
                }

                WuxiaCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("自定义数额（1两黄金 = 100两白银 = 10000铜钱）")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)

                        HStack(spacing: 8) {
                            moneyInputBox(title: "黄金(两)", text: $goldAmountText)
                            moneyInputBox(title: "白银(两)", text: $silverAmountText)
                            moneyInputBox(title: "铜钱(文)", text: $copperAmountText)
                        }

                        WuxiaActionChip("确认交付银两", systemImage: "banknote.fill", style: .primary) {
                            let g = max(0, Int(goldAmountText.trimmingCharacters(in: .whitespaces)) ?? 0)
                            let s = max(0, Int(silverAmountText.trimmingCharacters(in: .whitespaces)) ?? 0)
                            let c = max(0, Int(copperAmountText.trimmingCharacters(in: .whitespaces)) ?? 0)
                            let total = g * 10_000 + s * 100 + c
                            guard total > 0 else { return }
                            giveCopper(total)
                            goldAmountText = ""
                            silverAmountText = ""
                            copperAmountText = ""
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    private func moneyInputBox(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(WuxiaTheme.secondaryInk)
            TextField("0", text: text)
                .keyboardType(.numberPad)
                .font(WuxiaTheme.monoNumberFont)
                .padding(.horizontal, 10)
                .frame(minHeight: 40)
                .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func giveCopper(_ copper: Int) {
        guard let targetId = store.tradeTargetId, copper > 0 else { return }
        store.sendCommand("give \(targetId) \(copper) money")
    }
}

// MARK: - 2. 随从背包与 11 部位穿戴管理抽屉 (`dialog: "pack2"`)

struct FollowerPackSheet: View {
    @Bindable var store: MudGameStore
    @Environment(\.dismiss) private var dismiss

    @State private var section: Int = 0 // 0 随从行囊, 1 随从穿戴
    @State private var inspectedId: String?
    @State private var itemPendingDrop: MudPackItem?

    private var followerId: String {
        store.followerPackOwnerId ?? ""
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Text("负重：\(store.followerPackItems.count)/\(store.followerPackMaxCapacity)")
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    if store.followerPackMoney > 0 {
                        Text("· \(MudCurrencyFormatter.formatCopper(store.followerPackMoney))")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                    }
                    Spacer()
                    if !followerId.isEmpty {
                        Button {
                            let fid = followerId
                            let fname = store.followerPackOwnerName.isEmpty ? "随从" : store.followerPackOwnerName
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                store.tradeTargetId = fid
                                store.tradeTargetName = fname
                                store.sendCommand("pack", fromAutomation: true)
                                store.isShowingTradeSheet = true
                            }
                        } label: {
                            Label("交付物品", systemImage: "tray.and.arrow.down.fill")
                                .font(WuxiaTheme.captionFont.weight(.bold))
                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)

                Picker("随从装备与行囊", selection: $section) {
                    Text("随从行囊 (\(store.followerPackItems.count))").tag(0)
                    Text("穿戴装备 (\(store.followerEquippedSlots.count)/11)").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .background(WuxiaTheme.cardBackground)

                Divider()

                if section == 0 {
                    followerBagView
                } else {
                    followerEquippedGridView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle(store.followerPackOwnerName.isEmpty ? "随从行囊" : "\(store.followerPackOwnerName) · 行囊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        if !followerId.isEmpty {
                            store.sendCommand("pack \(followerId)", fromAutomation: true)
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .alert("丢弃随从物品？", isPresented: Binding(
                get: { itemPendingDrop != nil },
                set: { if !$0 { itemPendingDrop = nil } }
            )) {
                Button("取消", role: .cancel) { itemPendingDrop = nil }
                if let item = itemPendingDrop {
                    Button("丢弃 1 \(item.unit)", role: .destructive) {
                        runFollowerCmd("drop 1 \(item.id)")
                        itemPendingDrop = nil
                    }
                    if item.count > 1 {
                        Button("全部丢弃 (\(item.count)\(item.unit))", role: .destructive) {
                            runFollowerCmd("drop \(item.count) \(item.id)")
                            itemPendingDrop = nil
                        }
                    }
                }
            } message: {
                Text("确定让随从丢弃「\(itemPendingDrop?.plainName ?? "")」吗？")
            }
        }
    }

    private var followerBagView: some View {
        ScrollView {
            LazyVStack(spacing: 9) {
                if store.followerPackItems.isEmpty {
                    Text("随从行囊空空如也，可点击右上角「交付物品」赐予装备或工具。")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                        .multilineTextAlignment(.center)
                        .padding(.top, 42)
                        .padding(.horizontal, 20)
                } else {
                    ForEach(store.followerPackItems) { item in
                        let isExpanded = inspectedId == item.id && store.inspectedPackItem?.id == item.id
                        WuxiaCard(padding: 11) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    GradeTagBadge(grade: item.grade)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 4) {
                                            Text(MudRichText.parse(item.rawName).attributed)
                                                .font(WuxiaTheme.subheadlineFont)
                                            if item.isLocked {
                                                Image(systemName: "lock.fill")
                                                    .font(.caption2)
                                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                            }
                                        }
                                        Text("数量：\(item.count)\(item.unit)")
                                            .font(.caption2)
                                            .foregroundStyle(WuxiaTheme.secondaryInk)
                                    }
                                    Spacer()
                                    WuxiaActionChip(
                                        isExpanded ? "收起" : "信息",
                                        systemImage: isExpanded ? "chevron.up" : "info.circle",
                                        style: .secondary
                                    ) {
                                        if isExpanded {
                                            inspectedId = nil
                                        } else {
                                            inspectedId = item.id
                                            store.sendCommand("dc \(followerId) checkobj \(item.id) from item", fromAutomation: true)
                                        }
                                    }
                                }

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 7) {
                                        if item.canEquip {
                                            WuxiaActionChip("装备", style: .primary) {
                                                runFollowerCmd("eq \(item.id)")
                                            }
                                        }
                                        if item.canUse {
                                            WuxiaActionChip("使用", style: .primary) {
                                                runFollowerCmd("use \(item.id)")
                                            }
                                        }
                                        if item.canStudy {
                                            WuxiaActionChip("研读", style: .gold) {
                                                runFollowerCmd("study \(item.id)")
                                            }
                                        }
                                        if !store.playerId.isEmpty {
                                            WuxiaActionChip("取回", style: .gold) {
                                                runFollowerCmd("give \(store.playerId) 1 \(item.id)", alsoReloadSelfPack: true)
                                            }
                                            if item.count > 1 {
                                                WuxiaActionChip("全取", style: .gold) {
                                                    runFollowerCmd("give \(store.playerId) \(item.count) \(item.id)", alsoReloadSelfPack: true)
                                                }
                                            }
                                        }
                                        WuxiaActionChip(item.isLocked ? "解锁" : "锁定", style: .secondary) {
                                            store.sendCommand("lockobj \(item.id)")
                                            refreshFollowerPack()
                                        }
                                        if !item.isLocked {
                                            WuxiaActionChip("丢弃", style: .danger) {
                                                itemPendingDrop = item
                                            }
                                        }
                                    }
                                }

                                if isExpanded, let detail = store.inspectedPackItem {
                                    Divider()
                                    Text(MudRichText.parse(detail.rawDesc).attributed)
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
                    }
                }
            }
            .padding(14)
        }
    }

    private var followerEquippedGridView: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(MudEquipSlot.allCases) { slot in
                    let equipped = store.followerEquippedSlots[slot.rawValue]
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
                                let isExpanded = inspectedId == eq.id && store.inspectedPackItem?.id == eq.id
                                HStack(spacing: 4) {
                                    Text(MudRichText.parse(eq.rawName).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                        .lineLimit(1)
                                    if eq.isLocked {
                                        Image(systemName: "lock.fill")
                                            .font(.caption2)
                                            .foregroundStyle(WuxiaTheme.bronzeGold)
                                    }
                                }

                                HStack(spacing: 6) {
                                    WuxiaActionChip(isExpanded ? "收起" : "信息", style: .secondary) {
                                        if isExpanded {
                                            inspectedId = nil
                                        } else {
                                            inspectedId = eq.id
                                            store.sendCommand("dc \(followerId) checkobj \(eq.id) from eq", fromAutomation: true)
                                        }
                                    }
                                    WuxiaActionChip("卸下", style: .primary) {
                                        runFollowerCmd("uneq \(eq.id)")
                                    }
                                }

                                if isExpanded, let detail = store.inspectedPackItem {
                                    Divider()
                                    Text(MudRichText.parse(detail.rawDesc).attributed)
                                        .font(.caption)
                                        .lineSpacing(2)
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
            .padding(12)
        }
    }

    private func runFollowerCmd(_ subCmd: String, alsoReloadSelfPack: Bool = false) {
        guard !followerId.isEmpty else { return }
        store.sendCommand("dc \(followerId) \(subCmd)")
        refreshFollowerPack()
        if alsoReloadSelfPack {
            store.sendCommand("pack", fromAutomation: true)
        }
    }

    private func refreshFollowerPack() {
        guard !followerId.isEmpty else { return }
        store.sendCommand("pack \(followerId)", fromAutomation: true)
    }
}
