import SwiftUI

/// NPC 商铺 / 军需官 / 门派后勤就地交互抽屉（点击 NPC「购买/兑换」时直接在当前界面弹出，不强跳背包）
struct VendorShopSheet: View {
    @Bindable var store: MudGameStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode: Int = 0 // 0 购买/兑换, 1 出售背包物品
    @State private var inspectedVendorItemId: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 顶部银两与特殊货币（襄阳军功 / 门派功绩）状态栏
                HStack {
                    Text("银两：\(MudCurrencyFormatter.formatCopper(store.copperMoney))")
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                    Spacer()
                    if let hint = store.vendorCurrencyHint {
                        Text(hint)
                            .font(WuxiaTheme.captionFont.weight(.bold))
                            .foregroundStyle(WuxiaTheme.cinnabarRed)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)

                Picker("交易方向", selection: $mode) {
                    Text("购买商品 (\(store.vendorItems.count))").tag(0)
                    Text("向其出售 (\(sellableBagItems.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: mode) { _, newMode in
                    if newMode == 1 {
                        store.sendCommand("pack", fromAutomation: true)
                    }
                }

                Divider()

                if mode == 0 {
                    buyListView
                } else {
                    sellListView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle(store.vendorTitle.isEmpty ? "江湖商铺" : store.vendorTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private var sellableBagItems: [MudPackItem] {
        store.packItems.filter { !$0.isLocked && $0.value > 0 }
    }

    private var buyListView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 9) {
                    if store.vendorItems.isEmpty {
                        Text("商铺货架暂空")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                            .padding(.top, 40)
                    } else {
                        ForEach(store.vendorItems) { v in
                            let isExpanded = inspectedVendorItemId == v.id && store.inspectedPackItem?.id == v.id
                            WuxiaCard(padding: 11) {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 8) {
                                        GradeTagBadge(grade: v.grade)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(MudRichText.parse(v.rawName).attributed)
                                                .font(WuxiaTheme.subheadlineFont)
                                            Text("单价：\(priceText(v.price))\(v.stockCount >= 0 ? " · 库存 \(v.stockCount)\(v.unit)" : "")")
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }

                                        Spacer(minLength: 4)

                                        if let seller = store.vendorSellerId {
                                            WuxiaActionChip(
                                                isExpanded ? "收起" : "信息",
                                                systemImage: isExpanded ? "chevron.up" : "info.circle",
                                                style: .secondary
                                            ) {
                                                if isExpanded {
                                                    withAnimation(.easeInOut(duration: 0.16)) {
                                                        inspectedVendorItemId = nil
                                                    }
                                                } else {
                                                    inspectedVendorItemId = v.id
                                                    store.sendCommand("checkobj \(v.id) from \(seller)", fromAutomation: true)
                                                }
                                            }
                                            WuxiaActionChip("买1", style: .primary) {
                                                store.sendCommand("buy 1 \(v.id) from \(seller)")
                                            }
                                            if v.stockCount < 0 || v.stockCount >= 10 {
                                                WuxiaActionChip("×10", style: .gold) {
                                                    store.sendCommand("buy 10 \(v.id) from \(seller)")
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
                            .id(v.id)
                        }
                    }
                }
                .padding(14)
            }
            .onChange(of: store.inspectedPackItem?.id) { _, newId in
                guard let newId, newId == inspectedVendorItemId else { return }
                DispatchQueue.main.async {
                    withAnimation(.easeOut(duration: 0.18)) {
                        proxy.scrollTo(newId)
                    }
                }
            }
        }
    }

    private var sellListView: some View {
        ScrollView {
            LazyVStack(spacing: 9) {
                HStack {
                    Text("仅显示未锁定的可售物品")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                    Spacer()
                    WuxiaActionChip("一键清理杂物", style: .danger) {
                        store.sendCommand("sell all")
                    }
                }

                if sellableBagItems.isEmpty {
                    Text("背包中没有可出售的未锁定物品")
                        .font(WuxiaTheme.subheadlineFont)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                        .padding(.top, 36)
                } else {
                    ForEach(sellableBagItems) { item in
                        WuxiaCard(padding: 11) {
                            HStack {
                                GradeTagBadge(grade: item.grade)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(MudRichText.parse(item.rawName).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                    Text("持有 \(item.count)\(item.unit) · 估值 \(MudCurrencyFormatter.formatCopper(item.value))")
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                }
                                Spacer()
                                if let seller = store.vendorSellerId {
                                    WuxiaActionChip("出售", style: .secondary) {
                                        store.sendCommand("sell 1 \(item.id) to \(seller)")
                                    }
                                    if item.count > 1 {
                                        WuxiaActionChip("全卖", style: .danger) {
                                            store.sendCommand("sell \(item.count) \(item.id) to \(seller)")
                                        }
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

    private func priceText(_ price: Int) -> String {
        if let hint = store.vendorCurrencyHint {
            if hint.contains("军功") { return "\(price) 军功" }
            if hint.contains("功绩") { return "\(price) 功绩" }
        }
        return MudCurrencyFormatter.formatCopper(price)
    }
}

/// 师父授业 / 随从武学指点就地弹出抽屉（点击师父「查看技能/请教」时直接在当前界面弹出，详情在被点技能正下方展开）
struct MasterTeachingSheet: View {
    @Bindable var store: MudGameStore
    @Environment(\.dismiss) private var dismiss

    private var skillOwnerId: String? {
        store.activeMasterId ?? store.activeFollowerSkillOwnerId
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("可用潜能：\(store.myScore.pot)")
                                .font(WuxiaTheme.captionFont.weight(.semibold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                            Spacer()
                            if store.skillLimit > 0 {
                                Text("当前等级上限：\(store.skillLimit)")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                            }
                        }
                        .padding(.horizontal, 4)

                        ForEach(store.masterSkills) { msk in
                            let isExpanded = store.inspectedSkillDesc?.id == msk.id
                            WuxiaCard(padding: 11) {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 8) {
                                        GradeTagBadge(grade: msk.grade)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(MudRichText.parse(msk.rawName).attributed)
                                                .font(WuxiaTheme.subheadlineFont)
                                            Text("境界：Lv.\(msk.level)")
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
                                                withAnimation(.easeInOut(duration: 0.16)) {
                                                    store.inspectedSkillDesc = nil
                                                }
                                            } else if let oid = skillOwnerId, !oid.isEmpty {
                                                store.sendCommand("checkskill \(msk.id) \(oid)", fromAutomation: true)
                                            } else {
                                                store.sendCommand("checkskill \(msk.id)", fromAutomation: true)
                                            }
                                        }

                                        if let mid = store.activeMasterId {
                                            WuxiaActionChip("请教", style: .primary) {
                                                store.sendCommand("xue \(msk.id) from \(mid)")
                                                dismiss()
                                            }
                                        } else if let fid = store.activeFollowerSkillOwnerId {
                                            WuxiaActionChip("指点练习", style: .gold) {
                                                store.sendCommand("dc \(fid) lianxi \(msk.id)")
                                                dismiss()
                                            }
                                        }
                                    }

                                    if let info = store.inspectedSkillDesc, info.id == msk.id {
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
                            .id(msk.id)
                        }
                    }
                    .padding(14)
                }
                .onChange(of: store.inspectedSkillDesc?.id) { _, newId in
                    guard let newId else { return }
                    DispatchQueue.main.async {
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(newId)
                        }
                    }
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle(store.masterOrFollowerTitle.isEmpty ? "师承授业" : store.masterOrFollowerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                store.inspectedSkillDesc = nil
                store.sendCommand("score", fromAutomation: true)
            }
            .onDisappear {
                store.inspectedSkillDesc = nil
            }
        }
    }
}
