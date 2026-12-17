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
            case .enableSlots: return "激发配招"
            case .allSkills: return "已学武功"
            case .bookshelf: return "随身书架"
            }
        }
    }

    @State private var activeSubTab: SubTab = .enableSlots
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
                        Text("武功上限：\(store.skillLimit) 级")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 3)
                .background(WuxiaTheme.cardBackground)

                Picker("武学分区", selection: $activeSubTab) {
                    ForEach(SubTab.allCases, id: \.rawValue) { t in
                        Text(t.title).tag(t)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: activeSubTab) { _, tab in
                    switch tab {
                    case .enableSlots, .allSkills:
                        store.sendCommand("cha", fromAutomation: true)
                    case .bookshelf:
                        store.sendCommand("sbook", fromAutomation: true)
                    }
                }

                Divider()

                switch activeSubTab {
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
