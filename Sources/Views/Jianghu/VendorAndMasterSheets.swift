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
        if let unit = store.vendorCurrencyUnit, !unit.isEmpty {
            return "\(price) \(unit)"
        }
        return MudCurrencyFormatter.formatCopper(price)
    }
}

/// 师父授业 / 随从武学指点 / 人物武学察看居中弹窗内容体
struct MasterTeachingSheet: View {
    @Bindable var store: MudGameStore
    var onClose: () -> Void = {}

    @State private var followerSubTab: Int = 0 // 0 随从武功, 1 书架研读
    @State private var followerSkillPendingAbandon: MudSkillEntry?
    @State private var showAllInspectedSkills: Bool = false
    @State private var inspectExpandScope: String = "enables"

    private static let baseSlotNameMap: [String: String] = [
        "force": "基本内功",
        "dodge": "基本轻功",
        "parry": "基本招架",
        "unarmed": "基本拳脚",
        "sword": "基本剑法",
        "blade": "基本刀法",
        "club": "基本棍法",
        "staff": "基本杖法",
        "whip": "基本鞭法",
        "throwing": "基本暗器"
    ]

    private var skillOwnerId: String? {
        store.activeMasterId ?? store.activeFollowerSkillOwnerId ?? store.activeInspectNpcId
    }

    private var isFollowerMode: Bool {
        store.activeMasterId == nil && store.activeFollowerSkillOwnerId != nil
    }

    private var isInspectMode: Bool {
        store.activeInspectNpcId != nil && store.activeMasterId == nil && store.activeFollowerSkillOwnerId == nil
    }

    var body: some View {
        VStack(spacing: 0) {
            if isFollowerMode {
                Picker("随从武学", selection: $followerSubTab) {
                    Text("随从武功 (\(store.masterSkills.count))").tag(0)
                    Text("书架秘籍 (\(store.bookshelfItems.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: followerSubTab) { _, idx in
                    if idx == 1 {
                        store.sendCommand("sbook", fromAutomation: true)
                    } else if let fid = store.activeFollowerSkillOwnerId {
                        store.sendCommand("cha \(fid)", fromAutomation: true)
                    }
                }
                Divider()
            }

            if isInspectMode {
                inspectCompactView
            } else if isFollowerMode && followerSubTab == 1 {
                followerBookshelfView
            } else {
                skillsListView
            }
        }
        .background(WuxiaTheme.canvasBackground)
        .onAppear {
            if !isInspectMode {
                store.sendCommand("score", fromAutomation: true)
            }
            if isFollowerMode {
                store.sendCommand("sbook", fromAutomation: true)
            }
        }
        .onChange(of: store.activeInspectNpcId) { _, _ in
            showAllInspectedSkills = false
            inspectExpandScope = "enables"
        }
        .confirmationDialog(
            "处置随从武学「\(followerSkillPendingAbandon?.plainName ?? "")」",
            isPresented: Binding(
                get: { followerSkillPendingAbandon != nil },
                set: { if !$0 { followerSkillPendingAbandon = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let sk = followerSkillPendingAbandon, let fid = store.activeFollowerSkillOwnerId {
                if sk.level > 100 {
                    Button("重置到 100 级（保留武功并返还潜能）") {
                        store.sendCommand("dc \(fid) fangqi \(sk.id) 100")
                        store.sendCommand("cha \(fid)", fromAutomation: true)
                        followerSkillPendingAbandon = nil
                    }
                }
                Button("彻底遗忘（清空至 0 级）", role: .destructive) {
                    store.sendCommand("dc \(fid) fangqi \(sk.id) ok")
                    store.sendCommand("cha \(fid)", fromAutomation: true)
                    followerSkillPendingAbandon = nil
                }
            }
            Button("取消", role: .cancel) {
                followerSkillPendingAbandon = nil
            }
        }
    }

    private var inspectCompactView: some View {
        VStack(alignment: .leading, spacing: 10) {
            if store.masterSkills.isEmpty {
                WuxiaCard(padding: 18) {
                    VStack(spacing: 8) {
                        Image(systemName: "person.crop.circle.badge.questionmark")
                            .font(.title2)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                        Text("此人不通武艺，并未修习任何武功。")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                WuxiaCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                            Text("当前激发配置")
                                .font(WuxiaTheme.captionFont.weight(.bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                            Spacer()
                            Text("点按武功可查看绝招详情")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                        }

                        if store.masterInspectEnables.isEmpty {
                            Text("暂未激发特殊武学")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                        } else {
                            ForEach(store.masterInspectEnables) { en in
                                let isEnExpanded = (inspectExpandScope == "enables" && store.inspectedSkillDesc?.id == en.id)
                                VStack(alignment: .leading, spacing: 6) {
                                    Button {
                                        WuxiaHaptics.lightTap()
                                        if isEnExpanded {
                                            withAnimation(.easeInOut(duration: 0.16)) {
                                                store.inspectedSkillDesc = nil
                                            }
                                        } else if let oid = skillOwnerId, !oid.isEmpty {
                                            inspectExpandScope = "enables"
                                            store.sendCommand("checkskill \(en.id) \(oid)", fromAutomation: true)
                                        }
                                    } label: {
                                        HStack(spacing: 6) {
                                            Text(en.slots)
                                                .font(.system(size: 10.5, weight: .bold))
                                                .foregroundStyle(en.isPrimary ? .white : WuxiaTheme.bronzeGold)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(
                                                    (en.isPrimary ? WuxiaTheme.cinnabarRed : WuxiaTheme.bronzeGold.opacity(0.16)),
                                                    in: RoundedRectangle(cornerRadius: 5)
                                                )
                                            Text(MudRichText.parse(en.rawName).attributed)
                                                .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                            Spacer(minLength: 4)
                                            Text("Lv.\(en.level)")
                                                .font(.system(.caption, design: .monospaced, weight: .semibold))
                                                .foregroundStyle(WuxiaTheme.primaryInk)
                                            if !en.rawEval.isEmpty {
                                                Text(MudRichText.parse(en.rawEval).attributed)
                                                    .font(.caption2)
                                            }
                                            HStack(spacing: 2) {
                                                Image(systemName: isEnExpanded ? "chevron.up" : "info.circle")
                                                    .font(.system(size: 11, weight: .semibold))
                                                Text(isEnExpanded ? "收起" : "信息")
                                                    .font(.system(size: 11, weight: .semibold))
                                            }
                                            .foregroundStyle(isEnExpanded ? WuxiaTheme.bronzeGold : WuxiaTheme.secondaryInk)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(WuxiaTheme.elevatedSlotBackground, in: Capsule())
                                        }
                                        .padding(.vertical, 4)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    if isEnExpanded, let info = store.inspectedSkillDesc {
                                        Text(MudRichText.parse(info.rawDesc).attributed)
                                            .font(WuxiaTheme.logBodyFont)
                                            .lineSpacing(2)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(10)
                                            .background(
                                                WuxiaTheme.elevatedSlotBackground.opacity(0.8),
                                                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            )
                                    }
                                }
                            }
                        }

                        if !store.masterInspectFallbackNote.isEmpty {
                            Text(store.masterInspectFallbackNote)
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                        }

                        if !store.masterInspectEnables.isEmpty && !store.masterSkills.isEmpty {
                            Divider()
                            Button {
                                WuxiaHaptics.lightTap()
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    showAllInspectedSkills.toggle()
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Text(showAllInspectedSkills ? "收起全部武功明细" : "查看全部修习武功（共 \(store.masterSkills.count) 门）")
                                        .font(WuxiaTheme.captionFont.weight(.semibold))
                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                    Spacer()
                                    Image(systemName: showAllInspectedSkills ? "chevron.up" : "chevron.down")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                }
                                .padding(.top, 2)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if showAllInspectedSkills || store.masterInspectEnables.isEmpty {
                    WuxiaCard(padding: 10) {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(store.masterSkills) { msk in
                                let isExpanded = (inspectExpandScope == "all" && store.inspectedSkillDesc?.id == msk.id)
                                VStack(alignment: .leading, spacing: 5) {
                                    Button {
                                        WuxiaHaptics.lightTap()
                                        if isExpanded {
                                            withAnimation(.easeInOut(duration: 0.16)) {
                                                store.inspectedSkillDesc = nil
                                            }
                                        } else if let oid = skillOwnerId, !oid.isEmpty {
                                            inspectExpandScope = "all"
                                            store.sendCommand("checkskill \(msk.id) \(oid)", fromAutomation: true)
                                        }
                                    } label: {
                                        HStack(spacing: 6) {
                                            GradeTagBadge(grade: msk.grade)
                                            Text(MudRichText.parse(msk.rawName).attributed)
                                                .font(WuxiaTheme.captionFont.weight(.semibold))
                                            if let slots = msk.enabledSlotsLabel, !slots.isEmpty {
                                                Text("[\(slots)]")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(WuxiaTheme.jadeGreen)
                                            }
                                            Spacer(minLength: 4)
                                            Text("Lv.\(msk.level)")
                                                .font(.system(.caption, design: .monospaced, weight: .semibold))
                                                .foregroundStyle(WuxiaTheme.primaryInk)
                                            Image(systemName: isExpanded ? "chevron.up" : "info.circle")
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }
                                        .padding(.vertical, 3)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    if isExpanded, let info = store.inspectedSkillDesc {
                                        Text(MudRichText.parse(info.rawDesc).attributed)
                                            .font(WuxiaTheme.logBodyFont)
                                            .lineSpacing(2)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(9)
                                            .background(
                                                WuxiaTheme.elevatedSlotBackground.opacity(0.8),
                                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            )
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

    private var skillsListView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if !isInspectMode {
                        HStack {
                            let shownPot = isFollowerMode ? store.masterSheetPot : store.myScore.pot
                            let shownLimit = (isFollowerMode && store.masterSheetSkillLimit > 0) ? store.masterSheetSkillLimit : store.skillLimit
                            Text("\(isFollowerMode ? "随从潜能" : "可用潜能")：\(shownPot)")
                                .font(WuxiaTheme.captionFont.weight(.semibold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                            Spacer()
                            if shownLimit > 0 {
                                Text("当前等级上限：\(shownLimit)")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                            }
                        }
                        .padding(.horizontal, 4)
                    } else if store.masterSkills.isEmpty {
                        WuxiaCard(padding: 20) {
                            VStack(spacing: 8) {
                                Image(systemName: "person.crop.circle.badge.questionmark")
                                    .font(.title2)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                Text("此人不通武艺，并未修习任何武功。")
                                    .font(WuxiaTheme.subheadlineFont)
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        WuxiaCard(padding: 12) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    Image(systemName: "sparkles")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                    Text("当前激发配置")
                                        .font(WuxiaTheme.captionFont.weight(.bold))
                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                    Spacer()
                                    Text("共修习 \(store.masterSkills.count) 门")
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                }

                                if store.masterInspectEnables.isEmpty {
                                    Text("暂未激发特殊武学")
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                } else {
                                    ForEach(store.masterInspectEnables) { en in
                                        Button {
                                            WuxiaHaptics.lightTap()
                                            if let oid = skillOwnerId, !oid.isEmpty {
                                                store.sendCommand("checkskill \(en.id) \(oid)", fromAutomation: true)
                                            }
                                        } label: {
                                            HStack(spacing: 6) {
                                                Text(en.slots)
                                                    .font(.system(size: 10.5, weight: .bold))
                                                    .foregroundStyle(en.isPrimary ? .white : WuxiaTheme.bronzeGold)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(
                                                        (en.isPrimary ? WuxiaTheme.cinnabarRed : WuxiaTheme.bronzeGold.opacity(0.16)),
                                                        in: RoundedRectangle(cornerRadius: 5)
                                                    )
                                                Text(MudRichText.parse(en.rawName).attributed)
                                                    .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                                Spacer(minLength: 4)
                                                Text("Lv.\(en.level)")
                                                    .font(.system(.caption, design: .monospaced, weight: .semibold))
                                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                                if !en.rawEval.isEmpty {
                                                    Text(MudRichText.parse(en.rawEval).attributed)
                                                        .font(.caption2)
                                                }
                                            }
                                            .padding(.vertical, 3)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }

                                if !store.masterInspectFallbackNote.isEmpty {
                                    Text(store.masterInspectFallbackNote)
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                }
                            }
                        }
                    }

                    ForEach(store.masterSkills) { msk in
                        let isExpanded = store.inspectedSkillDesc?.id == msk.id
                        WuxiaCard(padding: 11) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    GradeTagBadge(grade: msk.grade)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(MudRichText.parse(msk.rawName).attributed)
                                            .font(WuxiaTheme.subheadlineFont)
                                        if let slots = msk.enabledSlotsLabel, !slots.isEmpty {
                                            Text("Lv.\(msk.level) · ★ 已激发：\(slots)")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(WuxiaTheme.jadeGreen)
                                        } else if (isFollowerMode || isInspectMode), let enId = msk.enabledSkillId,
                                           let enSk = store.masterSkills.first(where: { $0.id == enId }) {
                                            Text("Lv.\(msk.level) · 已激发：\(enSk.plainName)")
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.jadeGreen)
                                        } else {
                                            Text("境界：Lv.\(msk.level)")
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }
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
                                            onClose()
                                        }
                                    } else if let fid = store.activeFollowerSkillOwnerId {
                                        if !msk.canEnables.isEmpty {
                                            Menu {
                                                ForEach(msk.canEnables, id: \.self) { slotId in
                                                    let slotLabel = Self.baseSlotNameMap[slotId] ?? slotId
                                                    let baseSk = store.masterSkills.first(where: { $0.id == slotId })
                                                    if baseSk?.enabledSkillId == msk.id {
                                                        Button("卸下 \(slotLabel)") {
                                                            store.sendCommand("dc \(fid) enable \(slotId) none")
                                                            store.sendCommand("cha \(fid)", fromAutomation: true)
                                                        }
                                                    } else {
                                                        Button("激发为 \(slotLabel)") {
                                                            store.sendCommand("dc \(fid) enable \(slotId) \(msk.id)")
                                                            store.sendCommand("cha \(fid)", fromAutomation: true)
                                                        }
                                                    }
                                                }
                                            } label: {
                                                Text("配招")
                                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                                    .padding(.horizontal, 9)
                                                    .frame(minHeight: 34)
                                                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                                            }
                                        }

                                        WuxiaActionChip("练习", style: .gold) {
                                            store.sendCommand("dc \(fid) lianxi \(msk.id)")
                                            onClose()
                                        }

                                        if msk.grade >= 1 {
                                            Button {
                                                followerSkillPendingAbandon = msk
                                            } label: {
                                                Text("遗忘")
                                                    .font(.caption)
                                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                                                    .padding(.horizontal, 4)
                                            }
                                            .buttonStyle(.plain)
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
    }

    private var followerBookshelfView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    if store.bookshelfItems.isEmpty {
                        Text("主公随身书架暂无秘籍")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                            .padding(.top, 36)
                            .frame(maxWidth: .infinity, alignment: .center)
                    } else if let fid = store.activeFollowerSkillOwnerId {
                        ForEach(store.bookshelfItems) { book in
                            let isExpanded = store.inspectedBookDesc?.index == book.index
                            WuxiaCard(padding: 11) {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        GradeTagBadge(grade: book.grade)
                                        Text(MudRichText.parse(book.rawName).attributed)
                                            .font(WuxiaTheme.subheadlineFont)
                                        Spacer()
                                        WuxiaActionChip(
                                            isExpanded ? "收起" : "信息",
                                            systemImage: isExpanded ? "chevron.up" : "info.circle",
                                            style: .secondary
                                        ) {
                                            if isExpanded {
                                                withAnimation(.easeInOut(duration: 0.16)) {
                                                    store.inspectedBookDesc = nil
                                                }
                                            } else {
                                                store.sendCommand("sbook \(book.index) inline", fromAutomation: true)
                                            }
                                        }
                                        WuxiaActionChip("令其研读", style: .primary) {
                                            store.sendCommand("dc \(fid) study \(book.index)")
                                            onClose()
                                        }
                                    }

                                    if let info = store.inspectedBookDesc, info.index == book.index {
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
                            .id(book.index)
                        }
                    }
                }
                .padding(14)
            }
            .onChange(of: store.inspectedBookDesc?.index) { _, newIdx in
                guard let newIdx else { return }
                DispatchQueue.main.async {
                    withAnimation(.easeOut(duration: 0.18)) {
                        proxy.scrollTo(newIdx)
                    }
                }
            }
        }
    }
}
