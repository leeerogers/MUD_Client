import SwiftUI

/// 「武学」总览页：角色气脉属性 (`score`/`score2`/`title`) | 武学激发与闭关练习 (`skills`) | 书架研读与师承请教 (`sbook`/`master`)
struct MartialTabView: View {
    @Bindable var store: MudGameStore

    enum SubTab: Int, CaseIterable {
        case score = 0
        case skills = 1
        case booksAndMaster = 2

        var title: String {
            switch self {
            case .score: return "属性"
            case .skills: return "武学"
            case .booksAndMaster: return "授业"
            }
        }
    }

    @State private var activeSubTab: SubTab = .score
    @State private var showFollowerScore: Bool = false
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
        NavigationStack {
            VStack(spacing: 0) {
                Picker("武学分区", selection: $activeSubTab) {
                    ForEach(SubTab.allCases, id: \.rawValue) { t in
                        Text(t.title).tag(t)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: activeSubTab) { _, tab in
                    switch tab {
                    case .score:
                        store.sendCommand("score", fromAutomation: true)
                        store.sendCommand("score2", fromAutomation: true)
                    case .skills:
                        store.sendCommand("cha", fromAutomation: true)
                    case .booksAndMaster:
                        store.sendCommand("sbook", fromAutomation: true)
                    }
                }

                Divider()

                switch activeSubTab {
                case .score:
                    characterScoreView
                case .skills:
                    skillsOverviewView
                case .booksAndMaster:
                    booksAndMasterView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("武道修行")
            .navigationBarTitleDisplayMode(.inline)
            .alert("确认遗忘该门武学？", isPresented: Binding(
                get: { skillPendingAbandon != nil },
                set: { if !$0 { skillPendingAbandon = nil } }
            )) {
                Button("取消", role: .cancel) { skillPendingAbandon = nil }
                Button("确认遗忘", role: .destructive) {
                    if let sk = skillPendingAbandon {
                        store.sendCommand("fangqi \(sk.id)")
                    }
                    skillPendingAbandon = nil
                }
            } message: {
                Text("遗忘「\(skillPendingAbandon?.plainName ?? "")」将清空该武功全部等级与熟练度，请谨慎抉择！")
            }
        }
    }

    // MARK: - 1. 角色属性面板 (`score` + `score2` + `titles`)

    private var characterScoreView: some View {
        let sc = (showFollowerScore ? store.followerScore : nil) ?? store.myScore
        return ScrollView {
            VStack(spacing: 14) {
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

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            kvCell("武道经验", "\(sc.exp)")
                            kvCell("可用潜能", "\(sc.pot)")
                            kvCell("内力极限", "\(sc.limitMp)")
                            kvCell("门派功绩", "\(sc.gongji)")
                            kvCell("先天/后天臂力", "\(sc.str) (+\(sc.strAdd))")
                            kvCell("先天/后天根骨", "\(sc.con) (+\(sc.conAdd))")
                            kvCell("先天/后天身法", "\(sc.dex) (+\(sc.dexAdd))")
                            kvCell("先天/后天悟性", "\(sc.intStat) (+\(sc.intAdd))")
                        }
                    }
                }

                WuxiaCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("实战攻防与修炼加成")
                            .font(WuxiaTheme.sectionSerifFont)
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            kvCell("攻击力", "\(sc.gj)")
                            kvCell("防御力", "\(sc.fy)")
                            kvCell("命中值", "\(sc.mz)")
                            kvCell("躲闪值", "\(sc.ds)")
                            kvCell("招架值", "\(sc.zj)")
                            kvCell("暴击率", sc.bj)
                            kvCell("最终增伤", sc.addSh)
                            kvCell("忽视防御", sc.diffFy)
                            kvCell("伤害减免", sc.diffSh)
                            kvCell("冷却缩减", sc.distime)
                            kvCell("打坐效率", sc.dazuoPer)
                            kvCell("学习/练习", "\(sc.studyPer) / \(sc.lianxiPer)")
                        }
                    }
                }

                if !sc.titles.isEmpty {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("江湖称号")
                                .font(WuxiaTheme.sectionSerifFont)
                                .foregroundStyle(WuxiaTheme.primaryInk)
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
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - 2. 武学总纲、激发配招与闭关练习 (`dialog: "skills"`)

    private var skillsOverviewView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 3 套武学预设一键切换 (`skgroup 0..2`)
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { idx in
                        let names = ["武学壹", "武学贰", "武学叁"]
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

                // 激发槽位矩阵（点击立刻切换激发武功）
                WuxiaCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("十路基础激发槽位")
                            .font(WuxiaTheme.sectionSerifFont)
                            .foregroundStyle(WuxiaTheme.primaryInk)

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
                                            .padding(.horizontal, 12)
                                            .frame(minHeight: 44)
                                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))
                                    }
                                }
                            }
                            Divider()
                        }
                    }
                }

                // 武功详情卡片（点击 `checkskill` 时展示）
                if let info = store.inspectedSkillDesc {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("武学要诀")
                                    .font(WuxiaTheme.sectionSerifFont)
                                Spacer()
                                Button("收起") { store.inspectedSkillDesc = nil }
                                    .font(WuxiaTheme.captionFont)
                            }
                            Text(MudRichText.parse(info.rawDesc).attributed)
                                .font(WuxiaTheme.subheadlineFont)
                        }
                    }
                }

                // 全部已学进阶武功
                Text("已习得全部武学 (\(store.learnedSkills.count))")
                    .font(WuxiaTheme.sectionSerifFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)

                ForEach(store.learnedSkills) { sk in
                    WuxiaCard(padding: 12) {
                        VStack(alignment: .leading, spacing: 8) {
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
                                WuxiaActionChip("要诀", style: .secondary) {
                                    store.sendCommand("checkskill \(sk.id)")
                                }
                                if !sk.canEnables.isEmpty {
                                    WuxiaActionChip("闭关练习", style: .primary) {
                                        store.sendCommand("lianxi \(sk.id)")
                                    }
                                }
                                Spacer()
                                Button {
                                    skillPendingAbandon = sk
                                } label: {
                                    Text("遗忘")
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                                        .frame(minWidth: 44, minHeight: 44)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    // MARK: - 3. 藏书阁秘籍研读与师父授业 (`sbook` & `master`)

    private var booksAndMasterView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !store.masterSkills.isEmpty {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(store.masterOrFollowerTitle.isEmpty ? "师承授业" : store.masterOrFollowerTitle)
                                .font(WuxiaTheme.sectionSerifFont)
                                .foregroundStyle(WuxiaTheme.primaryInk)

                            ForEach(store.masterSkills) { msk in
                                HStack {
                                    GradeTagBadge(grade: msk.grade)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(MudRichText.parse(msk.rawName).attributed)
                                            .font(WuxiaTheme.subheadlineFont)
                                        Text("师父境界：Lv.\(msk.level)")
                                            .font(.caption2)
                                            .foregroundStyle(WuxiaTheme.secondaryInk)
                                    }
                                    Spacer()
                                    if let mid = store.activeMasterId {
                                        WuxiaActionChip("请教", style: .primary) {
                                            store.sendCommand("xue \(msk.id) from \(mid)")
                                        }
                                    } else if let fid = store.activeFollowerSkillOwnerId {
                                        WuxiaActionChip("指点练习", style: .gold) {
                                            store.sendCommand("dc \(fid) lianxi \(msk.id)")
                                        }
                                    }
                                }
                                Divider()
                            }
                        }
                    }
                }

                WuxiaCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("随身书架秘籍")
                                .font(WuxiaTheme.sectionSerifFont)
                                .foregroundStyle(WuxiaTheme.primaryInk)
                            Spacer()
                            WuxiaActionChip("刷新书架", style: .secondary) {
                                store.sendCommand("sbook")
                            }
                        }

                        if store.bookshelfItems.isEmpty {
                            Text("书架中暂无秘籍，可在门派后勤或副本中获取秘籍放入书架。")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                        } else {
                            ForEach(store.bookshelfItems) { book in
                                HStack {
                                    GradeTagBadge(grade: book.grade)
                                    Text(MudRichText.parse(book.rawName).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                    Spacer()
                                    WuxiaActionChip("研读", style: .primary) {
                                        store.sendCommand("study \(book.index)")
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
