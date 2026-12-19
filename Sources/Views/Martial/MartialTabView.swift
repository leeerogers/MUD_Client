import SwiftUI

/// 「武学」纯净页：十路激发配招 | 全部已学武学练习 | 随身书架秘籍（气脉属性已独立至「人物」页，师父请教已改为就地弹窗）
struct MartialTabView: View {
    @Bindable var store: MudGameStore

    enum SubTab: Int, CaseIterable {
        case enableSlots = 0
        case allSkills = 1
        case bookshelf = 2

        var title: String {
            switch self {
            case .enableSlots: return "配招"
            case .allSkills: return "武功"
            case .bookshelf: return "书架"
            }
        }
    }

    @State private var skillPendingAbandon: MudSkillEntry?

    private static let baseSlotLabels: [(id: String, name: String)] = [
        ("force", "基本内功"),
        ("dodge", "基本轻功"),
        ("parry", "基本招架"),
        ("unarmed", "基本拳脚"),
        ("sword", "基本剑法"),
        ("blade", "基本刀法"),
        ("club", "基本棍法"),
        ("staff", "基本杖法"),
        ("whip", "基本鞭法"),
        ("throwing", "基本暗器")
    ]

    var body: some View {
        VStack(spacing: 0) {
            // 武学页顶栏常驻显示可用潜能与等级上限
            HStack {
                    HStack(spacing: 4) {
                        Text("可用潜能：")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Text("\(store.myScore.pot)")
                            .font(WuxiaTheme.monoNumberFont)
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                    }
                    Spacer()
                    if store.skillLimit > 0 {
                        Text("上限：\(store.skillLimit)级")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 3)
                .background(WuxiaTheme.cardBackground)

                Picker("武学分区", selection: $store.activeMartialSubTab) {
                    ForEach(SubTab.allCases, id: \.rawValue) { t in
                        Text(t.title).tag(t.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: store.activeMartialSubTab) { _, rawTab in
                    switch SubTab(rawValue: rawTab) ?? .enableSlots {
                    case .enableSlots, .allSkills:
                        store.sendCommand("cha", fromAutomation: true)
                    case .bookshelf:
                        store.sendCommand("sbook", fromAutomation: true)
                    }
                }

                Divider()

                switch SubTab(rawValue: store.activeMartialSubTab) ?? .enableSlots {
                case .enableSlots:
                    enableSlotsView
                case .allSkills:
                    allLearnedSkillsView
                case .bookshelf:
                    bookshelfView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .confirmationDialog(
                "处置武学「\(skillPendingAbandon?.plainName ?? "")」",
                isPresented: Binding(
                    get: { skillPendingAbandon != nil },
                    set: { if !$0 { skillPendingAbandon = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let sk = skillPendingAbandon {
                    if sk.level > 100 {
                        Button("重置到 100 级（保留武功并全额返还潜能）") {
                            store.sendCommand("fangqi \(sk.id) 100")
                            skillPendingAbandon = nil
                        }
                    }
                    if sk.level > 3000 {
                        Button("重置到 3000 级（返还超出部分潜能）") {
                            store.sendCommand("fangqi \(sk.id) 3000")
                            skillPendingAbandon = nil
                        }
                    }
                    Button("彻底遗忘（清空至 0 级）", role: .destructive) {
                        store.sendCommand("fangqi \(sk.id) ok")
                        skillPendingAbandon = nil
                    }
                }
                Button("取消", role: .cancel) {
                    skillPendingAbandon = nil
                }
            } message: {
                Text("100 级以上投入的潜能将按品阶全额返还。")
            }
    }

    // MARK: - 1. 十路激发槽位与 3 套武学预设

    private var enableSlotsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { idx in
                        let names = ["预设壹", "预设贰", "预设叁"]
                        WuxiaActionChip(
                            names[idx],
                            systemImage: store.activeSkillGroup == idx ? "checkmark.seal.fill" : nil,
                            style: store.activeSkillGroup == idx ? .primary : .secondary
                        ) {
                            store.sendCommand("skgroup \(idx)")
                        }
                    }
                    Spacer()
                    if store.skillLimit > 0 {
                        Text("上限 \(store.skillLimit) 级")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                    }
                }

                WuxiaCard {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(0..<Self.baseSlotLabels.count, id: \.self) { sIdx in
                            let slot = Self.baseSlotLabels[sIdx]
                            let baseSkill = store.learnedSkills.first(where: { $0.id == slot.id })
                            let enabledId = baseSkill?.enabledSkillId
                            let enabledSkill = store.learnedSkills.first(where: { $0.id == enabledId })
                            let candidates = store.learnedSkills.filter { $0.canEnables.contains(slot.id) }

                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(slot.name) · Lv.\(baseSkill?.level ?? 0)")
                                        .font(WuxiaTheme.subheadlineFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                    Text(enabledSkill.map { "已激发：\($0.plainName) (Lv.\($0.level))" } ?? "未激发进阶武学")
                                        .font(.caption2)
                                        .foregroundStyle(enabledSkill == nil ? WuxiaTheme.mutedInk : WuxiaTheme.jadeGreen)
                                }
                                Spacer()
                                if !candidates.isEmpty {
                                    Menu {
                                        Button("卸下激发") {
                                            store.sendCommand("enable \(slot.id) none")
                                        }
                                        ForEach(candidates) { cand in
                                            Button("\(cand.plainName) (Lv.\(cand.level))") {
                                                store.sendCommand("enable \(slot.id) \(cand.id)")
                                            }
                                        }
                                    } label: {
                                        Label("配招", systemImage: "slider.horizontal.3")
                                            .font(WuxiaTheme.captionFont.weight(.semibold))
                                            .foregroundStyle(WuxiaTheme.bronzeGold)
                                            .padding(.horizontal, 11)
                                            .frame(minHeight: 38)
                                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))
                                    }
                                }
                            }
                            if sIdx < Self.baseSlotLabels.count - 1 {
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    // MARK: - 2. 全部已学武学与闭关练习（点击独立「信息」按钮在该武功正下方展开详情）

    private var allLearnedSkillsView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(store.learnedSkills) { sk in
                        let isExpanded = store.inspectedSkillDesc?.id == sk.id
                        WuxiaCard(padding: 11) {
                            VStack(alignment: .leading, spacing: 7) {
                                HStack {
                                    GradeTagBadge(grade: sk.grade)
                                    Text(MudRichText.parse(sk.rawName).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                    Spacer()
                                    Text("Lv.\(sk.level) (\(sk.expPercent)%)")
                                        .font(WuxiaTheme.monoNumberFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                }

                                ProgressView(value: Double(min(100, max(0, sk.expPercent))), total: 100.0)
                                    .tint(WuxiaTheme.gradeColor(sk.grade))

                                HStack(spacing: 8) {
                                    WuxiaActionChip(
                                        isExpanded ? "收起" : "信息",
                                        systemImage: isExpanded ? "chevron.up" : "info.circle",
                                        style: .secondary
                                    ) {
                                        if isExpanded {
                                            withAnimation(.easeInOut(duration: 0.16)) {
                                                store.inspectedSkillDesc = nil
                                            }
                                        } else {
                                            store.sendCommand("checkskill \(sk.id)", fromAutomation: true)
                                        }
                                    }
                                    if !sk.canEnables.isEmpty {
                                        WuxiaActionChip("闭关练习", style: .primary) {
                                            store.sendCommand("lianxi \(sk.id)")
                                        }
                                    }
                                    Spacer()
                                    if sk.grade >= 1 {
                                        Button {
                                            skillPendingAbandon = sk
                                        } label: {
                                            Text(sk.level > 100 ? "重置/遗忘" : "遗忘")
                                                .font(WuxiaTheme.captionFont)
                                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                                                .frame(minWidth: 44, minHeight: 38)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }

                                if let info = store.inspectedSkillDesc, info.id == sk.id {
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
                        .id(sk.id)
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

    // MARK: - 3. 随身书架

    private var bookshelfView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("随身秘籍书架")
                            .font(WuxiaTheme.sectionSerifFont)
                        Spacer()
                        WuxiaActionChip("取回基础秘籍", style: .gold) {
                            store.sendCommand("sbook clear")
                        }
                        WuxiaActionChip("刷新", style: .secondary) {
                            store.sendCommand("sbook")
                        }
                    }

                    if store.bookshelfItems.isEmpty {
                        Text("书架中暂无秘籍，可在背包点开秘籍选择「存到技能仓库」放入书架。")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                            .padding(.top, 28)
                    } else {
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
                                        WuxiaActionChip("研读", style: .primary) {
                                            store.sendCommand("study \(book.index)")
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

// MARK: - 4. 大小周天二十一脉 · 四百七十九穴可视化经脉页

struct MeridianCultivationView: View {
    @Bindable var store: MudGameStore
    @State private var activeTier: Int = 1
    @State private var inspectedAcupointIndex: Int?
    @State private var showFullBonusSummary: Bool = false

    private let meridianColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    private let acupointColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        let jm = store.meridianState
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                overviewCard(jm)
                tierSelectorAndGrid(jm)
                if let sel = jm.selected {
                    selectedControlCard(jm: jm, sel: sel)
                    acupointAtlasCard(sel: sel)
                } else if !jm.hasLoaded {
                    WuxiaCard {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("正在调阅体内周天经络气脉……")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 12)
                    }
                }
            }
            .padding(14)
        }
        .onAppear {
            if !store.meridianState.hasLoaded {
                store.sendCommand("jingmai", fromAutomation: true)
            } else if let selTier = store.meridianState.selected?.tier {
                activeTier = selTier
            }
        }
        .onChange(of: store.meridianState.selected?.id) { _, _ in
            inspectedAcupointIndex = nil
            if let selTier = store.meridianState.selected?.tier {
                activeTier = selTier
            }
        }
    }

    private func overviewCard(_ jm: MudMeridianState) -> some View {
        WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 6) {
                    Text("周天总脉象")
                        .font(WuxiaTheme.sectionSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Text("\(jm.totalDone)/\(jm.totalMax) 穴")
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(WuxiaTheme.jadeGreen)
                    if jm.daDone {
                        Text("周天大圆满")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(WuxiaTheme.cinnabarRed, in: Capsule())
                    } else if jm.xiaoDone {
                        Text("小周天贯通")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(WuxiaTheme.bronzeGold.opacity(0.16), in: Capsule())
                    }
                    Spacer()
                    WuxiaActionChip("刷新", style: .secondary) {
                        store.sendCommand("jingmai", fromAutomation: true)
                    }
                }

                VStack(spacing: 6) {
                    HStack {
                        Text("小周天 · 奇经九脉")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Spacer()
                        Text("\(jm.tier1Done) / \(jm.tier1Total)")
                            .font(WuxiaTheme.monoNumberFont)
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                    }
                    ProgressView(value: Double(jm.tier1Done), total: Double(max(1, jm.tier1Total)))
                        .tint(WuxiaTheme.jadeGreen)

                    HStack {
                        Text("大周天 · 十二正经")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Spacer()
                        if jm.tier2Unlocked || jm.tier2Done > 0 {
                            Text("\(jm.tier2Done) / \(jm.tier2Total)")
                                .font(WuxiaTheme.monoNumberFont)
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                        } else {
                            Text("小周天满且达宗师开启 (\(jm.tier2Done)/\(jm.tier2Total))")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                        }
                    }
                    ProgressView(value: Double(jm.tier2Done), total: Double(max(1, jm.tier2Total)))
                        .tint(WuxiaTheme.bronzeGold)
                }

                let forceMet = jm.forceLv >= jm.reqForce
                HStack(spacing: 10) {
                    Label(
                        "内功 \(jm.forceLv)/\(jm.reqForce)",
                        systemImage: forceMet ? "checkmark.circle.fill" : "exclamationmark.circle"
                    )
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(forceMet ? WuxiaTheme.jadeGreen : WuxiaTheme.cinnabarRed)

                    Text("经络学 Lv.\(jm.jingluoLv)")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.qiAzure)

                    Spacer()

                    Text("小铜人 \(jm.jinzhenCount) · 大铜人 \(jm.tongrenCount)")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                }

                if !jm.daDone && (jm.xtongrenCount + jm.dtongrenCount > 0) {
                    let canAppraiseNow = jm.xiaoDone
                        ? (jm.dtongrenCount > 0 || jm.xtongrenCount >= 5)
                        : (jm.xtongrenCount > 0)
                    let appraiseBannerText: String = {
                        if !jm.xiaoDone {
                            if jm.xtongrenCount > 0 {
                                let holdNote = jm.dtongrenCount > 0 ? "（大铜人×\(jm.dtongrenCount)留待大周天）" : ""
                                return "小周天待开光：无名小铜人 ×\(jm.xtongrenCount)\(holdNote)"
                            } else {
                                return "无名大铜人 ×\(jm.dtongrenCount)（当前为小周天，留待大周天开光）"
                            }
                        } else {
                            let conv = jm.xtongrenCount / 5
                            let smallNote: String
                            if jm.xtongrenCount == 0 {
                                smallNote = ""
                            } else if conv > 0 {
                                smallNote = " · 小铜人×\(jm.xtongrenCount)（自动升炼×\(conv)）"
                            } else {
                                smallNote = " · 小铜人×\(jm.xtongrenCount)（满5尊升炼）"
                            }
                            return "大周天待开光：无名大铜人 ×\(jm.dtongrenCount)\(smallNote)"
                        }
                    }()
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.caption)
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                        Text(appraiseBannerText)
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(canAppraiseNow ? WuxiaTheme.primaryInk : WuxiaTheme.secondaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 4)
                        if canAppraiseNow {
                            WuxiaActionChip(jm.xiaoDone ? "大周天开光" : "小周天开光", style: .gold) {
                                store.sendCommand("jingmai appraise")
                            }
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        WuxiaTheme.bronzeGold.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                }

                if !jm.bonusSummary.isEmpty {
                    Divider()
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showFullBonusSummary.toggle()
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("已激活经脉总增益")
                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                Spacer()
                                Image(systemName: showFullBonusSummary ? "chevron.up" : "chevron.down")
                                    .font(.caption2)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                            }
                            Text(MudRichText.stripAllTags(jm.bonusSummary))
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .lineLimit(showFullBonusSummary ? nil : 2)
                                .multilineTextAlignment(.leading)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func tierSelectorAndGrid(_ jm: MudMeridianState) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                WuxiaActionChip(
                    "小周天 · 九脉 (\(jm.tier1Done)/\(jm.tier1Total))",
                    systemImage: activeTier == 1 ? "sparkles" : nil,
                    style: activeTier == 1 ? .primary : .secondary
                ) {
                    activeTier = 1
                    if let first = jm.meridians.first(where: { $0.tier == 1 }), jm.selected?.tier != 1 {
                        store.sendCommand("jingmai select \(first.id)", fromAutomation: true)
                    }
                }

                WuxiaActionChip(
                    "大周天 · 十二正经 (\(jm.tier2Done)/\(jm.tier2Total))",
                    systemImage: activeTier == 2 ? "sun.max.fill" : (jm.tier2Unlocked ? nil : "lock.fill"),
                    style: activeTier == 2 ? .gold : .secondary
                ) {
                    activeTier = 2
                    if let first = jm.meridians.first(where: { $0.tier == 2 }), jm.selected?.tier != 2 {
                        store.sendCommand("jingmai select \(first.id)", fromAutomation: true)
                    }
                }
                Spacer(minLength: 0)
            }

            let list = jm.meridians.filter { $0.tier == activeTier }
            LazyVGrid(columns: meridianColumns, spacing: 8) {
                ForEach(list) { m in
                    let isSelected = jm.selected?.id == m.id
                    let isRushing = jm.rushingId == m.id
                    Button {
                        WuxiaHaptics.lightTap()
                        store.sendCommand("jingmai select \(m.id)", fromAutomation: true)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 3) {
                                Text(m.name)
                                    .font(.system(size: 12.5, weight: .bold, design: .serif))
                                    .foregroundStyle(m.unlocked ? WuxiaTheme.primaryInk : WuxiaTheme.mutedInk)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Spacer(minLength: 2)
                                if isRushing {
                                    Image(systemName: "bolt.circle.fill")
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                                } else if m.isCompleted {
                                    Image(systemName: "checkmark.seal.fill")
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.jadeGreen)
                                } else if !m.unlocked {
                                    Image(systemName: "lock.fill")
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                }
                            }

                            Text(m.focus)
                                .font(.system(size: 10.5))
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .lineLimit(1)

                            HStack(spacing: 4) {
                                Text("\(m.done)/\(m.total) 穴")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(m.isCompleted ? WuxiaTheme.jadeGreen : (m.done > 0 ? WuxiaTheme.bronzeGold : WuxiaTheme.mutedInk))
                                Spacer(minLength: 2)
                                if m.itemCount > 0 && !m.isCompleted {
                                    Text("铜×\(m.itemCount)")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundStyle(WuxiaTheme.jadeGreen)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(WuxiaTheme.jadeGreen.opacity(0.14), in: Capsule())
                                }
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? WuxiaTheme.bronzeGold.opacity(0.14) : WuxiaTheme.cardBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(
                                    isSelected ? WuxiaTheme.bronzeGold : (m.isCompleted ? WuxiaTheme.jadeGreen.opacity(0.45) : WuxiaTheme.hairlineBorder),
                                    lineWidth: isSelected ? 1.5 : 0.8
                                )
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func selectedControlCard(jm: MudMeridianState, sel: MudMeridianDetail) -> some View {
        let isRushingThis = jm.rushingId == sel.id
        return WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("【\(sel.name)】")
                        .font(WuxiaTheme.titleSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Text(sel.tier == 1 ? "小周天" : "大周天")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(sel.tier == 1 ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            (sel.tier == 1 ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold).opacity(0.14),
                            in: Capsule()
                        )
                    Spacer()
                    Text("已通 \(sel.done)/\(sel.total) 穴")
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(sel.isCompleted ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold)
                }

                Text(sel.desc)
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("◆ 单穴加成：\(MudRichText.stripAllTags(sel.perPointText))")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.jadeGreen)
                    Text("★ 整脉贯通：\(MudRichText.stripAllTags(sel.completeText))")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    WuxiaTheme.elevatedSlotBackground.opacity(0.75),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )

                Divider()

                if sel.isCompleted {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                        Text("此脉 \(sel.total) 处要穴已圆满贯通，周天真气运转无碍。")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                    }
                } else if !sel.unlocked {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "lock.shield.fill")
                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                            Text("尚未满足冲脉条件：\(sel.unlockHint)")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                        }
                        HStack(spacing: 8) {
                            WuxiaActionChip("前往扬州药铺找平一指", systemImage: "cross.case.fill", style: .gold) {
                                store.sendCommand("shenxing go yz/yaopu")
                                store.selectedTab = .jianghu
                            }
                            Text("（购《针灸铜人图经》、无名铜人或请教经络学）")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("当前待冲：")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                            Text("第 \(sel.done + 1) 穴 ·「\(sel.nextName)」")
                                .font(WuxiaTheme.subheadlineFont.weight(.bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                            Spacer()
                            Text("成功率 \(sel.effRate)%")
                                .font(WuxiaTheme.monoNumberFont)
                                .foregroundStyle(sel.effRate >= 100 ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold)
                        }

                        HStack(spacing: 12) {
                            Text("需潜能：\(sel.nextPot)")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(jm.pot >= sel.nextPot ? WuxiaTheme.secondaryInk : WuxiaTheme.cinnabarRed)
                            Text("需真气：\(sel.nextMp)（当前 \(jm.mp)）")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(jm.mp >= sel.nextMp ? WuxiaTheme.qiAzure : WuxiaTheme.cinnabarRed)
                            Spacer()
                        }

                        HStack(spacing: 8) {
                            Button {
                                WuxiaHaptics.lightTap()
                                store.sendCommand("jingmai toggle_item", fromAutomation: true)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: jm.useItem ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(jm.useItem ? WuxiaTheme.jadeGreen : WuxiaTheme.mutedInk)
                                    Text("辅以\(sel.itemName)稳通（余 \(sel.itemCount)）")
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                }
                                .frame(minHeight: 36)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Spacer()

                            Button {
                                WuxiaHaptics.lightTap()
                                store.sendCommand("shenxing go yz/yaopu")
                                store.selectedTab = .jianghu
                            } label: {
                                Text("去药铺补给")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                    .frame(minHeight: 36)
                            }
                            .buttonStyle(.plain)
                        }

                        TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
                            let remSec: Int = {
                                guard let end = jm.cdEndDate else { return 0 }
                                return max(0, Int(ceil(end.timeIntervalSince(timeline.date))))
                            }()
                            let isCoolingDown = remSec > 0

                            VStack(alignment: .leading, spacing: 8) {
                                if isCoolingDown {
                                    let h = remSec / 3600
                                    let m = (remSec % 3600) / 60
                                    let s = remSec % 60
                                    let timeStr = String(format: "%02d:%02d:%02d", h, m, s)
                                    let ptLabel = jm.cdPoint.isEmpty ? "周天要穴" : jm.cdPoint

                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack {
                                            Image(systemName: "waveform.path.ecg")
                                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                                            Text("气脉余震未平 · 静养调息中")
                                                .font(WuxiaTheme.captionFont.weight(.bold))
                                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                                            Spacer()
                                            Text(timeStr)
                                                .font(WuxiaTheme.monoNumberFont.weight(.bold))
                                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                                        }
                                        Text("先前未借铜人强冲「\(ptLabel)」致真气逆冲，奇经八脉暗伤未愈，贸然催动真元恐走火入魔。须静待气脉平复后方可再度冲穴。")
                                            .font(.caption2)
                                            .foregroundStyle(WuxiaTheme.secondaryInk)
                                    }
                                    .padding(9)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(WuxiaTheme.cinnabarRed.opacity(0.10))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(WuxiaTheme.cinnabarRed.opacity(0.45), lineWidth: 0.9)
                                    )
                                } else if sel.effRate < 100 {
                                    Text("谨慎行功：当前未借铜人导气（成功率 \(sel.effRate)%），一旦强冲受阻致真气逆反，经络震荡须静养调息 2 小时方可再冲。")
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.cinnabarRed.opacity(0.9))
                                }

                                HStack(spacing: 10) {
                                    WuxiaActionChip(
                                        "单次冲穴",
                                        systemImage: "sparkles",
                                        style: isCoolingDown ? .secondary : .gold
                                    ) {
                                        store.sendCommand("jingmai once \(sel.id)")
                                    }

                                    if isRushingThis {
                                        WuxiaActionChip(
                                            "停止行功（冲脉中…）",
                                            systemImage: "stop.circle.fill",
                                            style: .danger
                                        ) {
                                            store.sendCommand("jingmai stop")
                                        }
                                    } else {
                                        WuxiaActionChip(
                                            "挂机连续冲脉",
                                            systemImage: "figure.mind.and.body",
                                            style: isCoolingDown ? .secondary : .primary
                                        ) {
                                            store.sendCommand("jingmai auto \(sel.id)")
                                        }
                                    }

                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func acupointAtlasCard(sel: MudMeridianDetail) -> some View {
        WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("【\(sel.name)】经络穴位图谱（共 \(sel.points.count) 穴）")
                        .font(WuxiaTheme.sectionSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Spacer()
                    HStack(spacing: 8) {
                        HStack(spacing: 3) {
                            Circle().fill(WuxiaTheme.jadeGreen).frame(width: 7, height: 7)
                            Text("已通").font(.system(size: 10.5)).foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                        HStack(spacing: 3) {
                            Circle().fill(WuxiaTheme.bronzeGold).frame(width: 7, height: 7)
                            Text("待冲").font(.system(size: 10.5)).foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                    }
                }

                if let idx = inspectedAcupointIndex, idx >= 0, idx < sel.points.count {
                    let ptName = sel.points[idx]
                    let statusLabel = idx < sel.done ? "已冲通" : (idx == sel.done ? "当前待冲击要穴" : "尚未冲通")
                    let statusColor = idx < sel.done ? WuxiaTheme.jadeGreen : (idx == sel.done ? WuxiaTheme.bronzeGold : WuxiaTheme.mutedInk)
                    HStack(spacing: 6) {
                        Text("第 \(String(format: "%02d", idx + 1)) 穴 · \(ptName)")
                            .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        Text(statusLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(statusColor)
                        Spacer()
                        Text(MudRichText.stripAllTags(sel.perPointText))
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                    .padding(8)
                    .background(
                        WuxiaTheme.elevatedSlotBackground,
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                }

                LazyVGrid(columns: acupointColumns, spacing: 7) {
                    ForEach(Array(sel.points.enumerated()), id: \.offset) { idx, ptName in
                        let isDone = idx < sel.done
                        let isCurrent = idx == sel.done && sel.unlocked && !sel.isCompleted
                        let isInspected = inspectedAcupointIndex == idx
                        Button {
                            WuxiaHaptics.lightTap()
                            withAnimation(.easeInOut(duration: 0.14)) {
                                inspectedAcupointIndex = (inspectedAcupointIndex == idx) ? nil : idx
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: isDone ? "circle.fill" : (isCurrent ? "target" : "circle.dotted"))
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(isDone ? WuxiaTheme.jadeGreen : (isCurrent ? WuxiaTheme.bronzeGold : WuxiaTheme.mutedInk))

                                Text(String(format: "%02d", idx + 1))
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(WuxiaTheme.mutedInk)

                                Text(ptName)
                                    .font(.system(size: 12, weight: isDone || isCurrent ? .semibold : .regular))
                                    .foregroundStyle(isDone ? WuxiaTheme.jadeGreen : (isCurrent ? WuxiaTheme.bronzeGold : WuxiaTheme.secondaryInk))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)

                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 7)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(
                                        isCurrent
                                            ? WuxiaTheme.bronzeGold.opacity(0.15)
                                            : (isDone ? WuxiaTheme.jadeGreen.opacity(0.09) : WuxiaTheme.elevatedSlotBackground.opacity(0.55))
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(
                                        isInspected
                                            ? WuxiaTheme.cinnabarRed
                                            : (isCurrent ? WuxiaTheme.bronzeGold : (isDone ? WuxiaTheme.jadeGreen.opacity(0.4) : WuxiaTheme.hairlineBorder)),
                                        lineWidth: (isCurrent || isInspected) ? 1.3 : 0.7
                                    )
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
