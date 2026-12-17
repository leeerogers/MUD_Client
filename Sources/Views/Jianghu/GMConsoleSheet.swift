import SwiftUI

/// 仅管理员（`user_level >= 6`）可见的随身 GM 快捷控制台抽屉
struct GMConsoleSheet: View {
    @Bindable var store: MudGameStore
    @Environment(\.dismiss) private var dismiss

    @State private var sectionTab: Int = 0 // 0 快捷与属性, 1 物品与武功, 2 传送与指令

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
        ("华山镇岳宫", "huashan/zhenyue"),
        ("华山客厅", "huashan/keting"),
        ("武当三清殿", "wd/sanqing"),
        ("少林广场", "shaolin/guangchang"),
        ("峨眉庙门", "emei/miaomen"),
        ("丐帮树洞", "gaibang/shudongxia"),
        ("逍遥木屋", "xiaoyao/muwu2"),
        ("杀手楼大厅", "shashou/datang")
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("GM 分区", selection: $sectionTab) {
                    Text("快捷与属性").tag(0)
                    Text("物品与武功").tag(1)
                    Text("传送与指令").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(WuxiaTheme.cardBackground)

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
                        default:
                            teleportAndRawCommandSection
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
                        TextField("如: gm help / update cmd/action/bai", text: $rawGmCommandDraft)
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
