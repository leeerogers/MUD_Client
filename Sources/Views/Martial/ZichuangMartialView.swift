import SwiftUI

fileprivate func validateZichuangChineseTitle(_ raw: String, label: String) -> String? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty {
        return "请填写\(label)（2~6 个纯中文汉字）。"
    }
    let count = trimmed.count
    if count < 2 || count > 6 {
        return "\(label)长度须为 2~6 个纯中文汉字（当前 \(count) 字）。"
    }
    for scalar in trimmed.unicodeScalars {
        if !(scalar.value >= 0x4E00 && scalar.value <= 0x9FA5) {
            return "\(label)仅允许使用纯中文汉字，不可包含空格、数字、标点或符号。"
        }
    }
    return nil
}

/// 「武学 → 创武」宗师闭关自创武功与自编绝招管理视图（创始人绝对独占）
struct ZichuangMartialView: View {
    @Bindable var store: MudGameStore

    private struct PfmSheetTarget: Identifiable {
        let skill: MudZichuangCreatedSkill
        let slotKey: String
        var id: String { "\(skill.id)_\(slotKey)" }
    }

    @State private var isShowingCreateWizard: Bool = false
    @State private var preselectedSlotForWizard: String? = nil
    @State private var pfmSheetTarget: PfmSheetTarget? = nil
    @State private var editSheetSkill: MudZichuangCreatedSkill? = nil
    @State private var confirmingUpgradeSkill: MudZichuangCreatedSkill? = nil
    @State private var confirmingAbolishSkill: MudZichuangCreatedSkill? = nil
    @State private var expandedActionSkillIds: Set<String> = []

    private var zc: MudZichuangState {
        store.zichuangState
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                overviewHeaderCard

                if !zc.notice.isEmpty {
                    WuxiaCard(padding: 10) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: zc.noticeError ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                                .foregroundStyle(zc.noticeError ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                            Text(zc.notice)
                                .font(WuxiaTheme.captionFont.weight(.semibold))
                                .foregroundStyle(zc.noticeError ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                            Spacer()
                        }
                    }
                }

                if !zc.hasLoaded {
                    WuxiaCard {
                        HStack {
                            ProgressView()
                                .padding(.trailing, 6)
                            Text("正在调阅闭关创武阁总纲…")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                            Spacer()
                        }
                    }
                } else {
                    if !zc.created.isEmpty {
                        ForEach(zc.created) { sk in
                            createdSkillCard(sk)
                        }
                    }

                    slotQualificationGridCard
                }
            }
            .padding(14)
        }
        .background(WuxiaTheme.canvasBackground)
        .onAppear {
            store.sendCommand("zichuang", fromAutomation: true)
        }
        .sheet(isPresented: $isShowingCreateWizard) {
            ZichuangCreateWizardSheet(
                store: store,
                initialSlotId: preselectedSlotForWizard
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $pfmSheetTarget) { target in
            ZichuangPfmForgeSheet(
                store: store,
                skill: target.skill,
                slotKey: target.slotKey
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $editSheetSkill) { sk in
            ZichuangEditTextSheet(
                store: store,
                skill: sk
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .confirmationDialog(
            "升华「\(confirmingUpgradeSkill?.name ?? "")」至红品无上神武？",
            isPresented: Binding(
                get: { confirmingUpgradeSkill != nil },
                set: { if !$0 { confirmingUpgradeSkill = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let sk = confirmingUpgradeSkill {
                Button("消耗 \(zc.costs.upgradePot / 10000) 万潜能 + \(zc.costs.upgradeYj) 元晶升华红品") {
                    store.sendCommand("zichuang upgrade \(sk.id)")
                    confirmingUpgradeSkill = nil
                }
            }
            Button("取消", role: .cancel) {
                confirmingUpgradeSkill = nil
            }
        } message: {
            Text("升华时将自动 100% 返还原橙品 100 级以上的修炼潜能并将等级重置回 100 级，同时大幅提升四维攻防成长并解锁第二式自编绝招槽位！")
        }
        .confirmationDialog(
            "彻底废除自创武学「\(confirmingAbolishSkill?.name ?? "")」？",
            isPresented: Binding(
                get: { confirmingAbolishSkill != nil },
                set: { if !$0 { confirmingAbolishSkill = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let sk = confirmingAbolishSkill {
                Button("确认废除并腾出创武槽位", role: .destructive) {
                    store.sendCommand("zichuang abolish \(sk.id) ok")
                    confirmingAbolishSkill = nil
                }
            }
            Button("取消", role: .cancel) {
                confirmingAbolishSkill = nil
            }
        } message: {
            Text("100 级以上投入的修炼潜能将 100% 全额返还；开派消耗的创武潜能与元晶不予退回。")
        }
    }

    // MARK: - 1. 顶部宗师创武总览

    private var overviewHeaderCard: some View {
        let realmTitle = WuxiaTheme.realmName(for: zc.hasLoaded ? zc.realm : store.myScore.level)
        let canOpenMore = zc.created.count < zc.maxCount
        return WuxiaCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "scroll.fill")
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                    Text("闭关创武阁 · 创始人独占")
                        .font(WuxiaTheme.titleSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Spacer()
                    Text("已创 \(zc.created.count) / \(zc.maxCount) 门")
                        .font(WuxiaTheme.captionFont.weight(.bold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                }

                HStack(spacing: 12) {
                    Text("当前境界：\(realmTitle)")
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(zc.realmOk ? WuxiaTheme.jadeGreen : WuxiaTheme.cinnabarRed)
                    Spacer()
                    Text("元晶：\(zc.yuanjing)")
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                }

                Text("踏入【武圣】境界且在某一部位掌握至少 3 门 500 级紫/橙/红绝学后，即可融汇百家自创独门神功（初成直达 100 级，仅创始人本人独占修习，绝不外传）。")
                    .font(.caption2)
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                HStack(spacing: 10) {
                    if canOpenMore {
                        WuxiaActionChip("开创独门绝学", systemImage: "plus.circle.fill", style: .primary) {
                            preselectedSlotForWizard = zc.slots.first(where: { $0.existingSkillId == nil && $0.canCreateG5 })?.id
                                ?? zc.slots.first(where: { $0.existingSkillId == nil })?.id
                            isShowingCreateWizard = true
                        }
                    }
                    WuxiaActionChip("刷新状态", systemImage: "arrow.clockwise", style: .secondary) {
                        store.sendCommand("zichuang")
                    }
                    Spacer()
                }
            }
        }
    }

    // MARK: - 2. 已开创独门绝学卡片

    private func createdSkillCard(_ sk: MudZichuangCreatedSkill) -> some View {
        let isExpanded = expandedActionSkillIds.contains(sk.id)
        return WuxiaCard {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    GradeTagBadge(grade: sk.grade)
                    Text(MudRichText.parse(sk.colorName).attributed)
                        .font(WuxiaTheme.titleSerifFont)
                    Text("独占")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(WuxiaTheme.cinnabarRed.opacity(0.15)))
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                    Spacer()
                    Text(sk.learned ? "Lv.\(sk.level)" : "未在身")
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(sk.learned ? WuxiaTheme.jadeGreen : WuxiaTheme.cinnabarRed)
                }

                HStack {
                    Text("根基：\(sk.slotName) ｜ 流派：\(sk.styleName)")
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                    Spacer()
                    Button(isExpanded ? "收起招式" : "查看招式(\(sk.actions.count))") {
                        if isExpanded {
                            expandedActionSkillIds.remove(sk.id)
                        } else {
                            expandedActionSkillIds.insert(sk.id)
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(WuxiaTheme.qiAzure)
                }

                Text(sk.customDesc)
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                if isExpanded && !sk.actions.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(Array(sk.actions.enumerated()), id: \.offset) { idx, line in
                            HStack(alignment: .top, spacing: 4) {
                                Text("\(idx + 1).")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                Text(MudRichText.parse(line).attributed)
                                    .font(.caption2)
                            }
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(WuxiaTheme.elevatedSlotBackground)
                    )
                }

                Divider()

                // 自编绝招槽位 1
                pfmSlotRow(skill: sk, slotKey: "pfm1", title: "首式绝招", pfm: sk.pfm1, unlockHint: "100 级立即可用")

                // 自编绝招槽位 2（红品解锁）
                if sk.grade >= 6 {
                    pfmSlotRow(skill: sk, slotKey: "pfm2", title: "二式奥义", pfm: sk.pfm2, unlockHint: "500 级解锁施展")
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if !sk.learned {
                            WuxiaActionChip("重拾心法 (免费)", systemImage: "arrow.uturn.backward.circle.fill", style: .primary) {
                                store.sendCommand("zichuang recall \(sk.id)")
                            }
                        } else {
                            WuxiaActionChip("自行练习", systemImage: "figure.martial.arts", style: .primary) {
                                store.sendCommand("lianxi \(sk.id)")
                                store.selectedTab = .jianghu
                            }
                        }

                        WuxiaActionChip("润色招式", systemImage: "pencil.and.outline", style: .secondary) {
                            editSheetSkill = sk
                        }

                        if sk.grade < 6 {
                            WuxiaActionChip(
                                "升华红品神武",
                                systemImage: "sparkles",
                                style: sk.canUpgradeG6 ? .gold : .secondary
                            ) {
                                confirmingUpgradeSkill = sk
                            }
                        }

                        WuxiaActionChip("废功重创", systemImage: "trash", style: .secondary) {
                            confirmingAbolishSkill = sk
                        }
                    }
                }
            }
        }
    }

    private func pfmSlotRow(
        skill: MudZichuangCreatedSkill,
        slotKey: String,
        title: String,
        pfm: MudZichuangPfmSpec?,
        unlockHint: String
    ) -> some View {
        let modelName = zc.pfmModels.first(where: { $0.id == pfm?.model })?.name ?? (pfm?.model ?? "")
        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                if let pfm {
                    Text("\(title)：【\(pfm.name)】 · \(modelName)")
                        .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Text("解锁：\(unlockHint)")
                        .font(.caption2)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                } else {
                    Text("\(title)：尚未推演（\(unlockHint)）")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                }
            }
            Spacer()
            WuxiaActionChip(pfm == nil ? "推演绝招" : "重铸绝招", style: pfm == nil ? .gold : .secondary) {
                pfmSheetTarget = PfmSheetTarget(skill: skill, slotKey: slotKey)
            }
        }
    }

    // MARK: - 3. 八大武道部位创武资质一览

    private var slotQualificationGridCard: some View {
        WuxiaCard {
            VStack(alignment: .leading, spacing: 9) {
                Text("八大武道根基资质一览")
                    .font(WuxiaTheme.sectionSerifFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)

                Text("橙品门槛：对应部位满 500 级的紫/橙/红武功 ≥ 3 门（消耗 \(zc.costs.g5Pot / 10000) 万潜能 + \(zc.costs.g5Yj) 元晶）；红品门槛：额外拥有 1 门 500 级红品神武或 4 门 800 级橙品神功（消耗 \(zc.costs.g6Pot / 10000) 万潜能 + \(zc.costs.g6Yj) 元晶）。")
                    .font(.caption2)
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                ForEach(zc.slots) { slot in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(slot.name)
                                    .font(WuxiaTheme.subheadlineFont.weight(.bold))
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                Text("500级高阶：\(slot.qualifiedCount)/3 门")
                                    .font(.caption2)
                                    .foregroundStyle(slot.qualifiedCount >= 3 ? WuxiaTheme.jadeGreen : WuxiaTheme.secondaryInk)
                            }
                            if !slot.qualifiedSkills.isEmpty {
                                let topNames = slot.qualifiedSkills.prefix(3).map { "\($0.name)(\($0.level))" }.joined(separator: "、")
                                Text("已掌握：\(topNames)")
                                    .font(.caption2)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                        if slot.existingSkillId != nil {
                            Text("已开创")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WuxiaTheme.jadeGreen)
                        } else if zc.created.count < zc.maxCount && slot.canCreateG5 {
                            WuxiaActionChip(slot.canCreateG6 ? "可创红品" : "可创橙品", style: slot.canCreateG6 ? .primary : .gold) {
                                preselectedSlotForWizard = slot.id
                                isShowingCreateWizard = true
                            }
                        } else {
                            Text(zc.realmOk ? "火候未足" : "需至武圣")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                        }
                    }
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(WuxiaTheme.elevatedSlotBackground)
                    )
                }
            }
        }
    }
}

// MARK: - 开创独门绝学向导 Sheet

struct ZichuangCreateWizardSheet: View {
    @Bindable var store: MudGameStore
    var initialSlotId: String? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var selectedSlotId: String = "sword"
    @State private var selectedGrade: Int = 5
    @State private var selectedStyleId: String = "pojun"
    @State private var skillNameDraft: String = ""
    @State private var descDraft: String = ""
    @State private var actionsDraftText: String = ""
    @State private var includeInitialPfm: Bool = true
    @State private var pfmNameDraft: String = ""
    @State private var pfmModelId: String = "lianji"
    @State private var pfmMsgDraft: String = ""
    @State private var validationError: String = ""

    private var zc: MudZichuangState {
        store.zichuangState
    }

    private var currentSlot: MudZichuangSlotInfo? {
        zc.slots.first(where: { $0.id == selectedSlotId }) ?? zc.slots.first
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // 第一步：选择部位与品阶
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("壹 · 择定武道根基与品阶")
                                .font(WuxiaTheme.sectionSerifFont)
                                .foregroundStyle(WuxiaTheme.primaryInk)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(zc.slots) { s in
                                        let disabled = s.existingSkillId != nil
                                        WuxiaActionChip(
                                            "\(s.name)\(disabled ? "(已创)" : "(\(s.qualifiedCount)/3)")",
                                            style: selectedSlotId == s.id ? .primary : (s.canCreateG5 ? .gold : .secondary)
                                        ) {
                                            selectedSlotId = s.id
                                            if !s.canCreateG6 && selectedGrade == 6 {
                                                selectedGrade = 5
                                            }
                                            applyClassicalTemplate(overwriteName: false)
                                        }
                                    }
                                }
                            }

                            if let slot = currentSlot {
                                HStack(spacing: 10) {
                                    WuxiaActionChip(
                                        "橙品神功 (\(zc.costs.g5Pot / 10000)万潜+\(zc.costs.g5Yj)元晶)",
                                        style: selectedGrade == 5 ? .primary : .secondary
                                    ) {
                                        selectedGrade = 5
                                    }
                                    WuxiaActionChip(
                                        "红品神武 (\(zc.costs.g6Pot / 10000)万潜+\(zc.costs.g6Yj)元晶)",
                                        systemImage: slot.canCreateG6 ? "sparkles" : "lock.fill",
                                        style: selectedGrade == 6 ? .primary : .secondary
                                    ) {
                                        selectedGrade = 6
                                    }
                                }
                                if !slot.canCreateG5 {
                                    Text("当前「\(slot.name)」满 500 级紫/橙/红绝学共 \(slot.qualifiedCount) 门（需满 3 门方可开派）。")
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                                } else if selectedGrade == 6 && !slot.canCreateG6 {
                                    Text("直创红品需「\(slot.name)」至少 1 门 500 级红品神武或 4 门 800 级橙品神功（可先创橙品，日后补差额升华红品）。")
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                                }
                            }
                        }
                    }

                    // 第二步：武学名号、流派与招式文本
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("贰 · 拟定名号、流派与出招气象")
                                    .font(WuxiaTheme.sectionSerifFont)
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                Spacer()
                                Button("一键生成古典招式") {
                                    applyClassicalTemplate(overwriteName: false)
                                }
                                .font(WuxiaTheme.captionFont.weight(.bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                            }

                            TextField("输入 2~6 字纯中文武学名（如：太玄惊鸿剑）", text: $skillNameDraft)
                                .textFieldStyle(.roundedBorder)
                                .font(WuxiaTheme.subheadlineFont)

                            ForEach(zc.styles) { st in
                                Button {
                                    WuxiaHaptics.lightTap()
                                    let prevStyleDesc = zc.presets[selectedSlotId]?.styleDescs[selectedStyleId] ?? zc.presets[selectedSlotId]?.desc ?? ""
                                    selectedStyleId = st.id
                                    if let nextStyleDesc = zc.presets[selectedSlotId]?.styleDescs[st.id],
                                       (descDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || descDraft == prevStyleDesc) {
                                        descDraft = nextStyleDesc
                                    }
                                } label: {
                                    HStack {
                                        Image(systemName: selectedStyleId == st.id ? "largecircle.fill.circle" : "circle")
                                            .foregroundStyle(selectedStyleId == st.id ? WuxiaTheme.cinnabarRed : WuxiaTheme.mutedInk)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(st.name)
                                                .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                                .foregroundStyle(WuxiaTheme.primaryInk)
                                            Text(st.summary)
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }
                                        Spacer()
                                    }
                                    .padding(8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(WuxiaTheme.elevatedSlotBackground)
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            Text("心法总纲描述（最多 80 字）：")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                            TextField("武学渊源与气机意境描述", text: $descDraft)
                                .textFieldStyle(.roundedBorder)
                                .font(WuxiaTheme.captionFont)

                            Text(selectedSlotId == "dodge"
                                 ? "轻功闪避招式（每行 1 式，3~6 行；$n=自己，$N=攻敌）："
                                 : "普攻交锋招式（每行 1 式，3~6 行；$N=自己，$n=目标，$w=兵刃，$l=部位）：")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.secondaryInk)

                            TextEditor(text: $actionsDraftText)
                                .font(WuxiaTheme.captionFont)
                                .frame(minHeight: 115)
                                .padding(6)
                                .scrollContentBackground(.hidden)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(WuxiaTheme.elevatedSlotBackground)
                                )
                        }
                    }

                    // 第三步：同步附带首式自编绝招（免额外 50 万潜能）
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle(isOn: $includeInitialPfm) {
                                Text("叁 · 同步开创首式自编绝招（开派附赠）")
                                    .font(WuxiaTheme.sectionSerifFont)
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                            }
                            .tint(WuxiaTheme.cinnabarRed)

                            if includeInitialPfm {
                                TextField("输入 2~6 字纯中文绝招名（如：万剑归宗）", text: $pfmNameDraft)
                                    .textFieldStyle(.roundedBorder)
                                    .font(WuxiaTheme.subheadlineFont)

                                ForEach(zc.pfmModels) { pm in
                                    Button {
                                        WuxiaHaptics.lightTap()
                                        pfmModelId = pm.id
                                        refreshPfmTemplateOnly()
                                    } label: {
                                        HStack {
                                            Image(systemName: pfmModelId == pm.id ? "checkmark.circle.fill" : "circle")
                                                .foregroundStyle(pfmModelId == pm.id ? WuxiaTheme.cinnabarRed : WuxiaTheme.mutedInk)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text("\(pm.name)（冷却 \(pm.distime / 1000)s · 基准内力 \(pm.mp)）")
                                                    .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                                Text(pm.summary)
                                                    .font(.caption2)
                                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                            }
                                            Spacer()
                                        }
                                        .padding(8)
                                        .background(
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .fill(WuxiaTheme.elevatedSlotBackground)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }

                                Text("绝招施展吟唱文本（支持 <HIY>/<HIC>/<ORD> 色彩标签）：")
                                    .font(.caption2)
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                TextField("绝招出手全房广播描述", text: $pfmMsgDraft)
                                    .textFieldStyle(.roundedBorder)
                                    .font(WuxiaTheme.captionFont)
                            }
                        }
                    }

                    if !validationError.isEmpty {
                        WuxiaCard(padding: 10) {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                                Text(validationError)
                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                                Spacer()
                            }
                        }
                    }

                    Button {
                        submitCreate()
                    } label: {
                        HStack {
                            Spacer()
                            Image(systemName: "seal.fill")
                            Text("闭关开宗立派 · 创出独门神功")
                                .font(WuxiaTheme.titleSerifFont)
                            Spacer()
                        }
                        .padding(.vertical, 13)
                        .foregroundStyle(Color.white)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(WuxiaTheme.cinnabarRed)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("闭关创武 · 开宗立派")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                if let initSlot = initialSlotId, zc.slots.contains(where: { $0.id == initSlot }) {
                    selectedSlotId = initSlot
                } else if let firstReady = zc.slots.first(where: { $0.existingSkillId == nil && $0.canCreateG5 }) {
                    selectedSlotId = firstReady.id
                }
                if let slot = zc.slots.first(where: { $0.id == selectedSlotId }), slot.canCreateG6 {
                    selectedGrade = 6
                }
                applyClassicalTemplate(overwriteName: false)
            }
        }
    }

    private func applyClassicalTemplate(overwriteName: Bool) {
        let slotNoun = currentSlot?.weaponNoun ?? "$w"
        let cleanTitle = skillNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = cleanTitle.isEmpty ? "太初神功" : cleanTitle

        if let preset = zc.presets[selectedSlotId] {
            descDraft = preset.styleDescs[selectedStyleId] ?? preset.desc
            let replaced = preset.actions.map { line in
                line.replacingOccurrences(of: "太初剑", with: title)
                    .replacingOccurrences(of: "太初刀", with: title)
                    .replacingOccurrences(of: "太初掌", with: title)
                    .replacingOccurrences(of: "太初棍", with: title)
                    .replacingOccurrences(of: "太初杖", with: title)
                    .replacingOccurrences(of: "太初鞭", with: title)
                    .replacingOccurrences(of: "太初诀", with: title)
                    .replacingOccurrences(of: "太初步", with: title)
            }
            actionsDraftText = replaced.joined(separator: "\n")
        } else if selectedSlotId == "dodge" {
            descDraft = "融汇百家身法精髓，动若惊鸿掠影，静若寒潭映月。"
            actionsDraftText = [
                "$n足尖一点，施展<HIC>「\(title)·踏月」</HIC>，身形从$N攻势缝隙中飘然滑出！",
                "$n衣袂微扬，一式<HIY>「\(title)·流云」</HIY>毫厘之间避开了$N的杀招！",
                "$n幻出三道虚影围绕$N倏忽一绕，令$N这一击尽数落入空处！"
            ].joined(separator: "\n")
        } else {
            descDraft = "集百家杀伐奥义于一炉，招式大开大阖，劲力霸道绝伦。"
            actionsDraftText = [
                "$N凝神运气，一式<HIC>「\(title)·起势」</HIC>，\(slotNoun)挟着森然劲风直取$n的$l！",
                "$N步法陡变，施展<HIY>「\(title)·破虚」</HIY>，\(slotNoun)化作数道寒芒罩向$n的$l！",
                "$N真气贯注周身，一招<HIO>「\(title)·归元」</HIO>，\(slotNoun)如长虹贯日般轰向$n的$l！"
            ].joined(separator: "\n")
        }

        if overwriteName || pfmNameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let presetPfm = zc.presets[selectedSlotId]?.pfm[pfmModelId] {
                pfmNameDraft = presetPfm.name
            } else {
                pfmNameDraft = pfmModelId == "pojun" ? "天地同寂" : (pfmModelId == "hunyuan" ? "混元封天" : "万象连环")
            }
        }
        refreshPfmTemplateOnly()
    }

    private func refreshPfmTemplateOnly() {
        let slotNoun = currentSlot?.weaponNoun ?? "$w"
        let title = skillNameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "独门神功" : skillNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let pTitle = pfmNameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "绝学奥义" : pfmNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if selectedSlotId == "dodge" {
            pfmMsgDraft = "<HIY>$N将\(title)催动至极致，施展身法绝技「\(pTitle)」，身化残影围绕$n连环奇袭！</HIY>"
        } else {
            pfmMsgDraft = "<ORD>$N真气冲霄，施展\(title)无上绝技「\(pTitle)」，\(slotNoun)挟毁天灭地之威直取$n！</ORD>"
        }
    }

    private func submitCreate() {
        validationError = ""
        if !zc.realmOk {
            validationError = "需武道境界达到【武圣】及以上方可闭关自创武学。"
            return
        }
        if let slot = currentSlot {
            if slot.existingSkillId != nil {
                validationError = "你在「\(slot.name)」一道已创有独门绝学，不可重复开创。"
                return
            }
            if !slot.canCreateG5 {
                validationError = "「\(slot.name)」满 500 级紫/橙/红武功未满 3 门（当前 \(slot.qualifiedCount)/3），暂不可开派。"
                return
            }
            if selectedGrade == 6 && !slot.canCreateG6 {
                validationError = "当前尚未满足直创红品【无上神武】资质，请先选择橙品神功开创。"
                return
            }
        }
        let cleanName = skillNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if let err = validateZichuangChineseTitle(cleanName, label: "自创武学名称") {
            validationError = err
            return
        }
        if includeInitialPfm {
            let pName = pfmNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            if !pName.isEmpty, let err = validateZichuangChineseTitle(pName, label: "自编绝招名称") {
                validationError = err
                return
            }
        }
        let needPot = selectedGrade >= 6 ? zc.costs.g6Pot : zc.costs.g5Pot
        let needYj = selectedGrade >= 6 ? zc.costs.g6Yj : zc.costs.g5Yj
        if zc.pot < needPot {
            validationError = "潜能不足：开创此功需 \(needPot / 10000) 万潜能（当前 \(zc.pot)）。"
            return
        }
        if zc.yuanjing < needYj {
            validationError = "未锁定元晶不足：开创此功需 \(needYj) 枚元晶（当前可用 \(zc.yuanjing) 枚）。"
            return
        }

        let lines = actionsDraftText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var payload: [String: Any] = [
            "slot": selectedSlotId,
            "grade": selectedGrade,
            "style": selectedStyleId,
            "name": cleanName,
            "desc": descDraft.trimmingCharacters(in: .whitespacesAndNewlines),
            "actions": lines
        ]
        if includeInitialPfm {
            let pName = pfmNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            if !pName.isEmpty {
                payload["pfmName"] = pName
                payload["pfmModel"] = pfmModelId
                payload["pfmMsg"] = pfmMsgDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        store.sendZichuangPayload("create", payload: payload)
        dismiss()
    }
}

// MARK: - 推演 / 重铸自编绝招 Sheet

struct ZichuangPfmForgeSheet: View {
    @Bindable var store: MudGameStore
    let skill: MudZichuangCreatedSkill
    let slotKey: String
    @Environment(\.dismiss) private var dismiss

    @State private var pfmNameDraft: String = ""
    @State private var selectedModelId: String = "lianji"
    @State private var castMsgDraft: String = ""
    @State private var validationError: String = ""

    private var zc: MudZichuangState {
        store.zichuangState
    }

    private var otherSlotModel: String? {
        slotKey == "pfm1" ? skill.pfm2?.model : skill.pfm1?.model
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(skill.name) · \(slotKey == "pfm2" ? "第二式奥义（500级解锁）" : "第一式绝招")")
                                .font(WuxiaTheme.titleSerifFont)
                                .foregroundStyle(WuxiaTheme.primaryInk)
                            Text("消耗：\(zc.costs.pfmPot / 10000) 万潜能（同一武学的两式绝招须选用不同流派模型，不可重复叠加同模型）")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                    }

                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("绝招名号（2~6 个中文汉字）")
                                    .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                Spacer()
                                Button("一键生成吟唱词") {
                                    generateCastMsg()
                                }
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                            }
                            TextField("例如：剑开天门", text: $pfmNameDraft)
                                .textFieldStyle(.roundedBorder)

                            ForEach(zc.pfmModels) { pm in
                                let conflict = (otherSlotModel == pm.id)
                                Button {
                                    guard !conflict else { return }
                                    WuxiaHaptics.lightTap()
                                    selectedModelId = pm.id
                                    generateCastMsg()
                                } label: {
                                    HStack {
                                        Image(systemName: selectedModelId == pm.id ? "checkmark.circle.fill" : (conflict ? "xmark.circle" : "circle"))
                                            .foregroundStyle(conflict ? WuxiaTheme.mutedInk : (selectedModelId == pm.id ? WuxiaTheme.cinnabarRed : WuxiaTheme.secondaryInk))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("\(pm.name)\(conflict ? "（另一式已占用）" : "")")
                                                .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                                .foregroundStyle(conflict ? WuxiaTheme.mutedInk : WuxiaTheme.primaryInk)
                                            Text("冷却 \(pm.distime / 1000)s · 基准内力 \(pm.mp) ｜ \(pm.summary)")
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }
                                        Spacer()
                                    }
                                    .padding(8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(WuxiaTheme.elevatedSlotBackground)
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            Text("施展广播文本（$N=自己，$n=目标）：")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                            TextField("绝招出手描述", text: $castMsgDraft)
                                .textFieldStyle(.roundedBorder)
                                .font(WuxiaTheme.captionFont)
                        }
                    }

                    if !validationError.isEmpty {
                        WuxiaCard(padding: 10) {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                                Text(validationError)
                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                                Spacer()
                            }
                        }
                    }

                    Button {
                        let cleanName = pfmNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        if let err = validateZichuangChineseTitle(cleanName, label: "自编绝招名称") {
                            validationError = err
                            return
                        }
                        let otherName = (slotKey == "pfm1" ? skill.pfm2?.name : skill.pfm1?.name) ?? ""
                        if !otherName.isEmpty && otherName == cleanName {
                            validationError = "同一门自创武学的两式绝招名称不可相同。"
                            return
                        }
                        if otherSlotModel == selectedModelId {
                            validationError = "两式绝招须选用不同的流派模型，不可重复叠加同模型。"
                            return
                        }
                        if zc.pot < zc.costs.pfmPot {
                            validationError = "潜能不足：推演绝招需 \(zc.costs.pfmPot / 10000) 万潜能（当前 \(zc.pot)）。"
                            return
                        }
                        validationError = ""
                        let payload: [String: Any] = [
                            "id": skill.id,
                            "slotKey": slotKey,
                            "name": cleanName,
                            "model": selectedModelId,
                            "castMsg": castMsgDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        ]
                        store.sendZichuangPayload("pfm", payload: payload)
                        dismiss()
                    } label: {
                        HStack {
                            Spacer()
                            Text("确认推演绝招 (-\(zc.costs.pfmPot / 10000)万潜能)")
                                .font(WuxiaTheme.titleSerifFont)
                            Spacer()
                        }
                        .padding(.vertical, 12)
                        .foregroundStyle(Color.white)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(WuxiaTheme.cinnabarRed)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("推演自编绝招")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                let existing = (slotKey == "pfm2" ? skill.pfm2 : skill.pfm1)
                if let existing {
                    pfmNameDraft = existing.name
                    selectedModelId = existing.model
                    castMsgDraft = existing.castMsg
                } else {
                    if let avail = zc.pfmModels.first(where: { $0.id != otherSlotModel }) {
                        selectedModelId = avail.id
                    }
                    pfmNameDraft = selectedModelId == "pojun" ? "破军绝式" : (selectedModelId == "hunyuan" ? "混元锁脉" : "流云叠影")
                    generateCastMsg()
                }
            }
        }
    }

    private func generateCastMsg() {
        let pTitle = pfmNameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "无上绝技" : pfmNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        let noun = skill.slot == "unarmed" ? "双掌" : (skill.slot == "throwing" ? "$T" : (skill.slot == "dodge" ? "身形" : "$w"))
        if skill.slot == "dodge" {
            castMsgDraft = "<HIC>$N运使\(skill.name)玄妙步法，一式「\(pTitle)」化作流光残影掠向$n！</HIC>"
        } else {
            castMsgDraft = "<ORD>$N真元激荡，施展\(skill.name)杀招「\(pTitle)」，\(noun)迸发赫赫神芒直击$n！</ORD>"
        }
    }
}

// MARK: - 润色招式与心法总纲 Sheet

struct ZichuangEditTextSheet: View {
    @Bindable var store: MudGameStore
    let skill: MudZichuangCreatedSkill
    @Environment(\.dismiss) private var dismiss

    @State private var descDraft: String = ""
    @State private var actionsTextDraft: String = ""
    @State private var validationError: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("润色《\(skill.name)》心法与招式")
                                .font(WuxiaTheme.titleSerifFont)
                                .foregroundStyle(WuxiaTheme.primaryInk)
                            Text("修订心法描述与 3~6 式交锋文本需消耗 \(store.zichuangState.costs.editPot / 10000) 万潜能。")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.secondaryInk)

                            TextField("心法总纲描述（最多 80 字）", text: $descDraft)
                                .textFieldStyle(.roundedBorder)
                                .font(WuxiaTheme.captionFont)

                            Text("交锋招式文本（每行 1 式，建议 3~6 行）：")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.secondaryInk)

                            TextEditor(text: $actionsTextDraft)
                                .font(WuxiaTheme.captionFont)
                                .frame(minHeight: 160)
                                .padding(6)
                                .scrollContentBackground(.hidden)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(WuxiaTheme.elevatedSlotBackground)
                                )
                        }
                    }

                    if !validationError.isEmpty {
                        WuxiaCard(padding: 10) {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                                Text(validationError)
                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                                Spacer()
                            }
                        }
                    }

                    Button {
                        let needPot = store.zichuangState.costs.editPot
                        if store.zichuangState.pot < needPot {
                            validationError = "潜能不足：润色修订心法与招式需 \(needPot / 10000) 万潜能（当前 \(store.zichuangState.pot)）。"
                            return
                        }
                        validationError = ""
                        let lines = actionsTextDraft
                            .components(separatedBy: .newlines)
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }
                        store.sendZichuangPayload("edit", payload: [
                            "id": skill.id,
                            "desc": descDraft.trimmingCharacters(in: .whitespacesAndNewlines),
                            "actions": lines
                        ])
                        dismiss()
                    } label: {
                        HStack {
                            Spacer()
                            Text("保存招式总纲 (-\(store.zichuangState.costs.editPot / 10000)万潜能)")
                                .font(WuxiaTheme.titleSerifFont)
                            Spacer()
                        }
                        .padding(.vertical, 12)
                        .foregroundStyle(Color.white)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(WuxiaTheme.cinnabarRed)
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("润色招式总纲")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                descDraft = skill.customDesc
                actionsTextDraft = skill.actions.joined(separator: "\n")
            }
        }
    }
}
