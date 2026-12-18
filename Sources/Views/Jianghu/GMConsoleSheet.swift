import SwiftUI

/// 仅管理员可见的随身 GM 快捷控制台与全服流水审计抽屉
struct GMConsoleSheet: View {
    @Bindable var store: MudGameStore
    @Environment(\.dismiss) private var dismiss

    @State private var sectionTab: Int = 0 // 0 快捷属性, 1 物品武功, 2 传送指令, 3 流水审计

    @State private var selectedAttrKey: String = "pot"
    @State private var attrValueDraft: String = "100000"
    @State private var isPostnatalProp: Bool = false

    @State private var itemPathDraft: String = "drug/age"
    @State private var itemCountDraft: String = "10"

    @State private var skillIdDraft: String = "literate"
    @State private var skillLevelDraft: String = "500"

    @State private var roomPathDraft: String = "yz/wumiao"
    @State private var rawGmCommandDraft: String = ""
    @State private var lastActionToast: String?

    // 流水审计筛选与分页状态
    @State private var auditRoleId: String = ""
    @State private var auditCat: Int? = nil
    @State private var auditAct: Int? = nil
    @State private var auditMinGrade: Int = 0
    @State private var auditKeywordDraft: String = ""
    private let auditPageSize: Int = 25

    private let baseAttrOptions: [(key: String, label: String, isProp: Bool)] = [
        ("pot", "潜能 (pot)", false),
        ("exp", "经验 (exp)", false),
        ("money", "铜钱 (money)", false),
        ("cash_money", "元宝 (cash_money)", false),
        ("str", "先天臂力 (str)", false),
        ("con", "先天根骨 (con)", false),
        ("dex", "先天身法 (dex)", false),
        ("int", "先天悟性 (int)", false),
        ("per", "容貌 (per)", false),
        ("kar", "福缘 (kar)", false),
        ("limit_mp", "内力上限 (limit_mp)", false),
        ("max_item_count", "背包格数", false),
        ("max_store_count", "仓库格数", false),
        ("add_sh_per", "最终伤害% (后天)", true),
        ("diff_fy_per", "忽视防御% (后天)", true),
        ("add_bjsh_per", "暴击伤害% (后天)", true),
        ("study_per", "学习效率% (后天)", true),
        ("lianxi_per", "练习效率% (后天)", true)
    ]

    private let realmOptions: [(lv: Int, name: String)] = [
        (0, "普通百姓"), (1, "武士"), (2, "武师"),
        (3, "宗师"), (4, "武圣"), (5, "武帝"), (6, "武神")
    ]

    private let familyOptions: [(id: String, name: String)] = [
        ("NONE", "无门派"), ("HUASHAN", "华山"), ("WUDANG", "武当"),
        ("SHAOLIN", "少林"), ("EMEI", "峨眉"), ("GAIBANG", "丐帮"),
        ("XIAOYAO", "逍遥"), ("SHASHOU", "杀手楼")
    ]

    private let quickItems: [(label: String, cmd: String)] = [
        ("叛师符", "gm give cash/tuoli 1"),
        ("驻颜丹×10", "gm give drug/age 10"),
        ("小铜人×20", "gm give drug/xtongren 20"),
        ("大铜人×20", "gm give drug/dtongren 20"),
        ("进阶残页×100", "gm give book/up 100"),
        ("玄晶×100", "gm give st/xuanjing 100"),
        ("元晶×50", "gm give st/yuanjing 50")
    ]

    private let quickSkills: [(label: String, id: String, lv: Int)] = [
        ("基本内功 500", "force", 500),
        ("基本轻功 500", "dodge", 500),
        ("基本招架 500", "parry", 500),
        ("基本剑法 500", "sword", 500),
        ("基本拳脚 500", "unarmed", 500),
        ("读书写字 500", "literate", 500)
    ]

    private let quickRooms: [(label: String, path: String)] = [
        ("扬州武庙", "yz/wumiao"),
        ("铸剑庐", "yz/zhujianlu"),
        ("武道塔门", "wudao/men"),
        ("华山绝顶", "huashan/jueding"),
        ("华山镇岳宫", "huashan/zhenyue"),
        ("华山客厅", "huashan/keting"),
        ("武当三清殿", "wd/sanqing"),
        ("少林广场", "shaolin/guangchang"),
        ("峨眉庙门", "emei/miaomen"),
        ("丐帮树洞", "gaibang/shudongxia"),
        ("逍遥木屋", "xiaoyao/muwu2"),
        ("杀手楼大厅", "shashou/datang")
    ]

    private let auditCatOptions: [(code: Int, label: String)] = [
        (1, "修为(经验/潜能)"),
        (2, "银两黄金"),
        (3, "特殊货币"),
        (4, "物品获得"),
        (5, "物品消耗"),
        (6, "挂机汇总"),
        (7, "破境养成"),
        (8, "交易社交"),
        (9, "GM管理")
    ]

    private let auditActOptions: [(code: Int, label: String)] = [
        (1, "战斗击杀"), (2, "师门历练"), (3, "衙门追捕"), (4, "武道塔/俸禄"),
        (5, "世界BOSS"), (6, "天地奇遇"), (7, "副本/扫荡"), (8, "襄阳保卫战"),
        (9, "新手/成长任务"), (10, "使用道具"), (11, "NPC商店购买"), (12, "向商人贩卖"),
        (13, "合成/铜人开光"), (14, "装备分解"), (15, "精炼/清精炼"), (16, "镶嵌/拆宝石"),
        (17, "洗练/熔炼"), (18, "丢弃销毁"), (19, "拾取战利品"), (20, "练习武功汇总"),
        (21, "学习/读书汇总"), (22, "打坐提上限汇总"), (23, "采集/打工汇总"), (24, "周天经脉冲穴"),
        (25, "境界突破/三花五气"), (26, "自创武功"), (27, "本命十兵"), (28, "遗忘武功返还"),
        (30, "全服拍卖行"), (31, "给予/缴纳学费"), (32, "信箱附件领取"), (33, "奇珍商城/兑金"),
        (34, "购置住宅"), (35, "当面交易"), (36, "存入仓库"), (37, "仓库取出"),
        (38, "军功商店兑换"), (39, "师门功绩兑换"), (90, "GM指令"), (0, "脚本直接变动")
    ]

    private let auditGradeOptions: [(minGrade: Int, label: String)] = [
        (0, "全部品阶"),
        (3, "黄品 G3+"),
        (4, "紫品 G4+"),
        (5, "橙品 G5+"),
        (6, "神品 G6")
    ]

    private static let auditDateFormatter: DateFormatter = {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "MM-dd HH:mm:ss"
        return fmt
    }()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("GM 分区", selection: $sectionTab) {
                    Text("快捷属性").tag(0)
                    Text("物品武功").tag(1)
                    Text("传送指令").tag(2)
                    Text("流水审计").tag(3)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: sectionTab) { _, newTab in
                    if newTab == 3 && !store.gmAuditState.hasLoaded {
                        fetchAuditPage(offset: 0)
                    }
                }

                if let toast = lastActionToast {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                        Text(toast)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 5)
                    .background(WuxiaTheme.jadeGreen.opacity(0.10))
                }

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        switch sectionTab {
                        case 0:
                            quickAndAttributesSection
                        case 1:
                            itemsAndSkillsSection
                        case 2:
                            teleportAndRawCommandSection
                        default:
                            auditLedgerSection
                        }
                    }
                    .padding(14)
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("GM 控制台 (Lv.\(store.userLevel))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    // MARK: - 1. 快捷神权 + 境界/门派/属性修改

    private var quickAndAttributesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("一键快捷神权")
                        .font(WuxiaTheme.sectionSerifFont)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        gmGridButton("满状态清CD", icon: "bolt.heart.fill", tint: WuxiaTheme.jadeGreen) {
                            execGM("gm full", refreshScore: true, label: "已回满气血内力并清除冷却")
                        }
                        gmGridButton("+10万潜能", icon: "sparkles", tint: WuxiaTheme.jadeGreen) {
                            execGM("gm pot 100000", refreshScore: true, label: "已增加 100,000 潜能")
                        }
                        gmGridButton("+10万经验", icon: "star.fill", tint: WuxiaTheme.bronzeGold) {
                            execGM("gm exp 100000", refreshScore: true, label: "已增加 100,000 经验")
                        }
                        gmGridButton("+100黄金", icon: "bitcoinsign.circle.fill", tint: WuxiaTheme.bronzeGold) {
                            execGM("gm money 1000000", refreshScore: true, label: "已发放 100 两黄金")
                        }
                        gmGridButton("+1000元宝", icon: "diamond.fill", tint: WuxiaTheme.cinnabarRed) {
                            execGM("gm yuanbao 1000", label: "已增加 1,000 元宝")
                        }
                        gmGridButton("全服存档", icon: "externaldrive.fill", tint: WuxiaTheme.qiAzure) {
                            execGM("gm save", label: "已触发全服角色存档")
                        }
                    }
                }
            }

            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("属性与后天词条精准设定")
                        .font(WuxiaTheme.sectionSerifFont)

                    HStack(spacing: 8) {
                        Menu {
                            ForEach(baseAttrOptions, id: \.key) { opt in
                                Button(opt.label) {
                                    selectedAttrKey = opt.key
                                    isPostnatalProp = opt.isProp
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                let curLabel = baseAttrOptions.first(where: { $0.key == selectedAttrKey })?.label ?? selectedAttrKey
                                Text(curLabel)
                                    .font(WuxiaTheme.captionFont.weight(.bold))
                                    .lineLimit(1)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption2)
                            }
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 38)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))
                        }

                        TextField("数值", text: $attrValueDraft)
                            .keyboardType(.numbersAndPunctuation)
                            .font(WuxiaTheme.monoNumberFont)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 38)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))

                        WuxiaActionChip("设定", style: .primary) {
                            let val = attrValueDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !val.isEmpty else { return }
                            let sub = isPostnatalProp ? "setprop" : "set"
                            execGM("gm \(sub) \(selectedAttrKey) \(val)", refreshScore: true, label: "已执行 gm \(sub) \(selectedAttrKey) \(val)")
                        }
                    }
                }
            }

            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("武道境界切换 (0~6)")
                        .font(WuxiaTheme.sectionSerifFont)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(realmOptions, id: \.lv) { r in
                                WuxiaActionChip(
                                    "\(r.lv)·\(r.name)",
                                    style: store.realmLevel == r.lv ? .primary : .secondary
                                ) {
                                    store.realmLevel = r.lv
                                    execGM("gm set level \(r.lv)", refreshScore: true, label: "境界已设为 \(r.name)")
                                }
                            }
                        }
                    }

                    Divider()

                    Text("门派直接转换")
                        .font(WuxiaTheme.sectionSerifFont)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(familyOptions, id: \.id) { fam in
                                WuxiaActionChip(fam.name, style: .gold) {
                                    execGM("gm set family \(fam.id)", refreshScore: true, label: "门派已转为 \(fam.name)")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 2. 物品发放与武功设定

    private var itemsAndSkillsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("发放道具 / 神兵 / 材料")
                        .font(WuxiaTheme.sectionSerifFont)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(quickItems, id: \.label) { qi in
                                WuxiaActionChip(qi.label, style: .gold) {
                                    execGM(qi.cmd, refreshPack: true, label: "已发放 \(qi.label)")
                                }
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("物品路径 (如 drug/age)", text: $itemPathDraft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.caption.monospaced())
                            .padding(.horizontal, 10)
                            .frame(minHeight: 38)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))

                        TextField("数量", text: $itemCountDraft)
                            .keyboardType(.numberPad)
                            .font(WuxiaTheme.monoNumberFont)
                            .padding(.horizontal, 8)
                            .frame(width: 62, height: 38)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))

                        WuxiaActionChip("发放", style: .primary) {
                            let path = itemPathDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            let cnt = Int(itemCountDraft.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 1
                            guard !path.isEmpty else { return }
                            execGM("gm give \(path) \(max(1, cnt))", refreshPack: true, label: "已发放 \(path) ×\(max(1, cnt))")
                        }
                    }
                }
            }

            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("直接设定武功等级 (0 为移除)")
                        .font(WuxiaTheme.sectionSerifFont)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(quickSkills, id: \.id) { qs in
                                WuxiaActionChip(qs.label, style: .secondary) {
                                    execGM("gm setskill \(qs.id) \(qs.lv)", refreshSkills: true, label: "已设定 \(qs.label)")
                                }
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("技能ID (如 huashanxinfa)", text: $skillIdDraft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.caption.monospaced())
                            .padding(.horizontal, 10)
                            .frame(minHeight: 38)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))

                        TextField("等级", text: $skillLevelDraft)
                            .keyboardType(.numberPad)
                            .font(WuxiaTheme.monoNumberFont)
                            .padding(.horizontal, 8)
                            .frame(width: 68, height: 38)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))

                        WuxiaActionChip("设级", style: .primary) {
                            let sid = skillIdDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            let lv = Int(skillLevelDraft.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 500
                            guard !sid.isEmpty else { return }
                            execGM("gm setskill \(sid) \(max(0, lv))", refreshSkills: true, label: "已将 \(sid) 设为 Lv.\(max(0, lv))")
                        }
                    }
                }
            }
        }
    }

    // MARK: - 3. 房间瞬移与原始 GM/热更指令

    private var teleportAndRawCommandSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("常用地标瞬移")
                        .font(WuxiaTheme.sectionSerifFont)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(quickRooms, id: \.path) { rm in
                            gmGridButton(rm.label, icon: "location.fill", tint: WuxiaTheme.bronzeGold) {
                                execGM("gm go \(rm.path)", label: "已瞬移至 \(rm.label)")
                                dismiss()
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("房间路径 (如 huashan/luoyan)", text: $roomPathDraft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.caption.monospaced())
                            .padding(.horizontal, 10)
                            .frame(minHeight: 38)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))

                        WuxiaActionChip("传送", style: .primary) {
                            let rp = roomPathDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !rp.isEmpty else { return }
                            execGM("gm go \(rp)", label: "已传送至 \(rp)")
                            dismiss()
                        }
                    }
                }
            }

            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("高级 GM / 热更新 / Call 指令")
                            .font(WuxiaTheme.sectionSerifFont)
                        Spacer()
                        WuxiaActionChip("在线名单", style: .secondary) {
                            execGM("gm who", label: "已输出在线玩家列表至战报")
                        }
                        WuxiaActionChip("服状态", style: .secondary) {
                            execGM("gm status", label: "已输出服务器状态至战报")
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("如: gm help / update extends/audit_log", text: $rawGmCommandDraft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.caption.monospaced())
                            .submitLabel(.send)
                            .onSubmit { submitCustomGmCommand() }
                            .padding(.horizontal, 10)
                            .frame(minHeight: 40)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))

                        WuxiaActionChip("执行", style: .danger) {
                            submitCustomGmCommand()
                        }
                    }
                }
            }
        }
    }

    // MARK: - 4. 全服玩家全生命周期流水审计

    private var hasActiveAuditFilters: Bool {
        !auditRoleId.isEmpty || auditCat != nil || auditAct != nil || auditMinGrade > 0
            || !auditKeywordDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var selectedAuditRoleLabel: String {
        if auditRoleId.isEmpty { return "全部角色" }
        if let found = store.gmAuditState.roles.first(where: { $0.id == auditRoleId }) {
            return found.name
        }
        if auditRoleId == store.playerId && !store.playerName.isEmpty {
            return store.playerName
        }
        return auditRoleId
    }

    private var selectedAuditCatLabel: String {
        guard let code = auditCat else { return "全部大类" }
        return auditCatOptions.first(where: { $0.code == code })?.label ?? "分类\(code)"
    }

    private var selectedAuditActLabel: String {
        guard let code = auditAct else { return "全部来源" }
        return auditActOptions.first(where: { $0.code == code })?.label ?? "来源\(code)"
    }

    private var selectedAuditGradeLabel: String {
        auditGradeOptions.first(where: { $0.minGrade == auditMinGrade })?.label ?? "全部品阶"
    }

    private var auditLedgerSection: some View {
        let state = store.gmAuditState
        return VStack(alignment: .leading, spacing: 12) {
            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("全服流水审计")
                                .font(WuxiaTheme.sectionSerifFont)
                            Text("共 \(state.total) 条 · 按月压缩分区永久归档")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                        }
                        Spacer()
                        if !store.playerId.isEmpty {
                            let isOnlySelf = (auditRoleId == store.playerId)
                            WuxiaActionChip(
                                isOnlySelf ? "全部角色" : "仅看自身",
                                systemImage: isOnlySelf ? "person.2.fill" : "person.fill",
                                style: isOnlySelf ? .gold : .secondary
                            ) {
                                auditRoleId = isOnlySelf ? "" : store.playerId
                                fetchAuditPage(offset: 0)
                            }
                        }
                        WuxiaActionChip("刷新", systemImage: "arrow.clockwise", style: .primary) {
                            fetchAuditPage(offset: state.offset)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        // 1. 角色筛选
                        Menu {
                            Button("全部角色") {
                                auditRoleId = ""
                                fetchAuditPage(offset: 0)
                            }
                            Divider()
                            ForEach(state.roles) { role in
                                Button {
                                    auditRoleId = role.id
                                    fetchAuditPage(offset: 0)
                                } label: {
                                    Text("\(role.online ? "● " : "")\(role.name) (\(WuxiaTheme.realmName(for: role.level)))")
                                }
                            }
                        } label: {
                            auditFilterMenuCapsule(
                                icon: "person.crop.circle",
                                title: selectedAuditRoleLabel,
                                isActive: !auditRoleId.isEmpty
                            )
                        }

                        // 2. 大类筛选
                        Menu {
                            Button("全部大类") {
                                auditCat = nil
                                fetchAuditPage(offset: 0)
                            }
                            Divider()
                            ForEach(auditCatOptions, id: \.code) { opt in
                                Button("\(opt.code) · \(opt.label)") {
                                    auditCat = opt.code
                                    fetchAuditPage(offset: 0)
                                }
                            }
                        } label: {
                            auditFilterMenuCapsule(
                                icon: "square.grid.2x2",
                                title: selectedAuditCatLabel,
                                isActive: auditCat != nil
                            )
                        }

                        // 3. 来源动作筛选
                        Menu {
                            Button("全部来源动作") {
                                auditAct = nil
                                fetchAuditPage(offset: 0)
                            }
                            Divider()
                            ForEach(auditActOptions, id: \.code) { opt in
                                Button(opt.label) {
                                    auditAct = opt.code
                                    fetchAuditPage(offset: 0)
                                }
                            }
                        } label: {
                            auditFilterMenuCapsule(
                                icon: "tag",
                                title: selectedAuditActLabel,
                                isActive: auditAct != nil
                            )
                        }

                        // 4. 品阶筛选
                        Menu {
                            ForEach(auditGradeOptions, id: \.minGrade) { opt in
                                Button(opt.label) {
                                    auditMinGrade = opt.minGrade
                                    fetchAuditPage(offset: 0)
                                }
                            }
                        } label: {
                            auditFilterMenuCapsule(
                                icon: "star.circle",
                                title: selectedAuditGradeLabel,
                                isActive: auditMinGrade > 0
                            )
                        }
                    }

                    HStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                            TextField("搜物品路径 / 武功ID / 备注...", text: $auditKeywordDraft)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(WuxiaTheme.subheadlineFont)
                                .submitLabel(.search)
                                .onSubmit { fetchAuditPage(offset: 0) }
                            if !auditKeywordDraft.isEmpty {
                                Button {
                                    auditKeywordDraft = ""
                                    fetchAuditPage(offset: 0)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                        .frame(width: 28, height: 28)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("清空搜索词")
                            }
                        }
                        .padding(.horizontal, 10)
                        .frame(minHeight: 40)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        WuxiaActionChip("检索", style: .gold) {
                            fetchAuditPage(offset: 0)
                        }

                        if hasActiveAuditFilters {
                            WuxiaActionChip("重置", style: .secondary) {
                                resetAuditFilters()
                            }
                        }
                    }
                }
            }

            if let err = state.errorMessage, !err.isEmpty {
                WuxiaCard(padding: 12) {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(WuxiaTheme.cinnabarRed)
                        Text(err)
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.cinnabarRed)
                        Spacer()
                    }
                }
            } else if state.isLoading && state.rows.isEmpty {
                WuxiaCard(padding: 20) {
                    HStack(spacing: 10) {
                        Spacer()
                        ProgressView()
                        Text("正在同步并检索审计分区流水...")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Spacer()
                    }
                }
            } else if state.rows.isEmpty {
                WuxiaCard(padding: 20) {
                    VStack(spacing: 6) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.title3)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                        Text(hasActiveAuditFilters ? "当前筛选条件下暂无匹配流水" : "暂无玩家流水记录")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                auditPaginationBar(state: state)

                VStack(spacing: 8) {
                    ForEach(state.rows) { row in
                        auditEntryCard(row)
                    }
                }

                if state.rows.count >= 8 {
                    auditPaginationBar(state: state)
                }
            }
        }
    }

    private func auditFilterMenuCapsule(icon: String, title: String, isActive: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
            Text(title)
                .font(.system(size: 12.5, weight: isActive ? .bold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 2)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(isActive ? WuxiaTheme.bronzeGold : WuxiaTheme.mutedInk)
        }
        .foregroundStyle(isActive ? WuxiaTheme.bronzeGold : WuxiaTheme.primaryInk)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 40)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isActive ? WuxiaTheme.bronzeGold.opacity(0.14) : WuxiaTheme.elevatedSlotBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isActive ? WuxiaTheme.bronzeGold.opacity(0.5) : WuxiaTheme.hairlineBorder, lineWidth: 0.9)
        )
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    private func auditPaginationBar(state: MudGMAuditState) -> some View {
        let startNo = state.total == 0 ? 0 : (state.offset + 1)
        let endNo = min(state.total, state.offset + state.rows.count)
        let canPrev = state.offset > 0 && !state.isLoading
        let canNext = (state.offset + state.limit) < state.total && !state.isLoading

        return HStack(spacing: 8) {
            if state.isLoading {
                ProgressView()
                    .controlSize(.small)
            }
            Text("第 \(startNo)~\(endNo) / \(state.total) 条")
                .font(WuxiaTheme.monoNumberFont)
                .foregroundStyle(WuxiaTheme.secondaryInk)
            Spacer()
            WuxiaActionChip("上一页", systemImage: "chevron.left", style: .secondary) {
                guard canPrev else { return }
                fetchAuditPage(offset: max(0, state.offset - auditPageSize))
            }
            .opacity(canPrev ? 1.0 : 0.42)
            .disabled(!canPrev)

            WuxiaActionChip("下一页", systemImage: "chevron.right", style: .secondary) {
                guard canNext else { return }
                fetchAuditPage(offset: state.offset + auditPageSize)
            }
            .opacity(canNext ? 1.0 : 0.42)
            .disabled(!canNext)
        }
    }

    private func auditEntryCard(_ row: MudGMAuditEntry) -> some View {
        let catColor = auditCatColor(row.cat)
        let metric = formatAuditMetric(row)
        let timeStr = Self.auditDateFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(row.ts)))

        return WuxiaCard(padding: 11) {
            VStack(alignment: .leading, spacing: 7) {
                // 第一行：角色胶囊 + 分类/来源徽章 + 品阶 + 时间戳
                HStack(spacing: 6) {
                    Button {
                        WuxiaHaptics.lightTap()
                        auditRoleId = (auditRoleId == row.roleId) ? "" : row.roleId
                        fetchAuditPage(offset: 0)
                    } label: {
                        Text(row.roleName)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(WuxiaTheme.qiAzure)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(WuxiaTheme.qiAzure.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("筛选角色：\(row.roleName)")

                    Text("\(row.catLabel) · \(row.actLabel)")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(catColor)
                        .lineLimit(1)

                    if row.grade > 0 {
                        GradeTagBadge(grade: min(6, row.grade))
                    }

                    Spacer(minLength: 4)

                    Text(timeStr)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(WuxiaTheme.mutedInk)
                }

                // 第二行：本次主/副变动量 + 变动后余额
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(metric.deltaText)
                        .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(metric.isNegative ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)

                    Spacer(minLength: 6)

                    if !metric.balanceText.isEmpty {
                        Text(metric.balanceText)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                            .lineLimit(1)
                    }
                }

                // 第三行：关联标的与来源备注摘要
                if !row.target.isEmpty || !row.note.isEmpty {
                    HStack(alignment: .top, spacing: 6) {
                        if !row.target.isEmpty {
                            Text("[\(row.target)]")
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                        if !row.note.isEmpty {
                            Text(row.note)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    private func auditCatColor(_ cat: Int) -> Color {
        switch cat {
        case 1: return WuxiaTheme.qiAzure
        case 2: return WuxiaTheme.bronzeGold
        case 3: return WuxiaTheme.mudColor("HIO")
        case 4: return WuxiaTheme.jadeGreen
        case 5: return WuxiaTheme.cinnabarRed
        case 6: return WuxiaTheme.mudColor("HIZ")
        case 7: return WuxiaTheme.mudColor("ORD")
        case 8: return WuxiaTheme.mudColor("HIC")
        case 9: return WuxiaTheme.cinnabarRed
        default: return WuxiaTheme.secondaryInk
        }
    }

    private func formatSignedInt(_ val: Int) -> String {
        val > 0 ? "+\(val)" : "\(val)"
    }

    private func formatAuditMetric(_ r: MudGMAuditEntry) -> (deltaText: String, balanceText: String, isNegative: Bool) {
        let d1 = r.delta
        let d2 = r.delta2
        switch r.cat {
        case 2: // 银两黄金 (铜板折算)
            let sign = d1 > 0 ? "+" : ""
            let dText = sign + MudCurrencyFormatter.formatCopper(d1)
            let bText = r.balance.map { "余 \(MudCurrencyFormatter.formatCopper($0))" } ?? ""
            return (dText, bText, d1 < 0)

        case 1: // 修为 (经验 / 潜能)
            var parts: [String] = []
            if d1 != 0 { parts.append("经验\(formatSignedInt(d1))") }
            if let d2, d2 != 0 { parts.append("潜能\(formatSignedInt(d2))") }
            let dText = parts.isEmpty ? "修为 0" : parts.joined(separator: " / ")
            let b1Str = r.balance.map { "\($0)经" } ?? "-"
            let b2Str = r.balance2.map { "\($0)潜" } ?? "-"
            let isNeg = d1 < 0 || (d1 == 0 && (d2 ?? 0) < 0)
            return (dText, "余 \(b1Str) / \(b2Str)", isNeg)

        case 3: // 特殊货币
            let unit: String
            switch r.target {
            case "yuanbao": unit = "元宝"
            case "gongji": unit = "门派功绩"
            case "jungong": unit = "襄阳军功"
            default: unit = "古币"
            }
            let dText = "\(formatSignedInt(d1)) \(unit)"
            let bText = r.balance.map { "余 \($0)" } ?? ""
            return (dText, bText, d1 < 0)

        case 6: // 挂机汇总
            if r.act == 20 || r.act == 21 {
                var parts: [String] = []
                if d1 != 0 { parts.append("等级\(formatSignedInt(d1))") }
                if let d2, d2 != 0 { parts.append("潜能\(formatSignedInt(d2))") }
                let dText = parts.isEmpty ? "进度累积" : parts.joined(separator: " / ")
                let lvStr = r.balance.map { "Lv.\($0)" } ?? ""
                let potStr = r.balance2.map { "余\($0)潜" } ?? ""
                let bText = [lvStr, potStr].filter { !$0.isEmpty }.joined(separator: " · ")
                return (dText, bText, d1 == 0 && (d2 ?? 0) < 0)
            } else if r.target == "max_mp" {
                let dText = "内力上限 \(formatSignedInt(d1))"
                let bText = r.balance.map { "现 \($0)" } ?? ""
                return (dText, bText, d1 < 0)
            } else {
                var parts: [String] = []
                if d1 != 0 { parts.append("经验\(formatSignedInt(d1))") }
                if let d2, d2 != 0 { parts.append("潜能\(formatSignedInt(d2))") }
                let b1Str = r.balance.map { "\($0)经" } ?? ""
                let b2Str = r.balance2.map { "\($0)潜" } ?? ""
                let bText = [b1Str, b2Str].filter { !$0.isEmpty }.joined(separator: " / ")
                return (parts.isEmpty ? "0" : parts.joined(separator: " / "), bText.isEmpty ? "" : "余 \(bText)", d1 < 0)
            }

        default: // 物品获得/消耗、破境养成、交易社交、GM
            var dText = formatSignedInt(d1)
            if (r.act == 36 || r.act == 37), let d2, d2 != 0 {
                dText += " (仓\(formatSignedInt(d2)))"
            }
            let bText: String
            if (r.act == 36 || r.act == 37), let b2 = r.balance2 {
                bText = "包 \(r.balance ?? 0) / 仓 \(b2)"
            } else if let b1 = r.balance {
                bText = "余 \(b1)"
            } else {
                bText = ""
            }
            return (dText, bText, d1 < 0)
        }
    }

    private func fetchAuditPage(offset: Int) {
        store.requestGMAuditLogs(
            roleId: auditRoleId,
            cat: auditCat,
            act: auditAct,
            minGrade: auditMinGrade,
            keyword: auditKeywordDraft,
            limit: auditPageSize,
            offset: offset
        )
    }

    private func resetAuditFilters() {
        auditRoleId = ""
        auditCat = nil
        auditAct = nil
        auditMinGrade = 0
        auditKeywordDraft = ""
        fetchAuditPage(offset: 0)
    }

    // MARK: - 通用辅助

    private func gmGridButton(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            WuxiaHaptics.lightTap()
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(tint.opacity(0.45), lineWidth: 0.8)
            )
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func submitCustomGmCommand() {
        let trimmed = rawGmCommandDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        execGM(trimmed, refreshScore: true, refreshPack: true, refreshSkills: true, label: "已发送: \(trimmed)")
        rawGmCommandDraft = ""
    }

    private func execGM(
        _ cmd: String,
        refreshScore: Bool = false,
        refreshPack: Bool = false,
        refreshSkills: Bool = false,
        label: String
    ) {
        store.sendCommand(cmd, fromAutomation: true)
        if refreshScore {
            store.sendCommand("score", fromAutomation: true)
        }
        if refreshPack {
            store.sendCommand("pack", fromAutomation: true)
        }
        if refreshSkills {
            store.sendCommand("cha", fromAutomation: true)
            store.sendCommand("actions", fromAutomation: true)
        }
        withAnimation(.easeInOut(duration: 0.15)) {
            lastActionToast = label
        }
    }
}
