import SwiftUI

/// 本命十兵独立弹窗（可从行囊顶栏随时唤出，即使十兵正处于丹田藏剑或外地插剑镇场状态亦可一键召剑/追剑）
struct ShibingSoulSheet: View {
    @Bindable var store: MudGameStore
    var preferredWeaponId: String? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                ShibingSoulPanelView(
                    store: store,
                    preferredWeaponId: preferredWeaponId,
                    onNavigateToJianghu: {
                        dismiss()
                        store.selectedTab = .jianghu
                    }
                )
                .padding(16)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("铸剑庐 · 本命十兵")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        let sel = store.shibingState.selectedId
                        store.sendCommand(sel.isEmpty ? "shibing" : "shibing select \(sel)")
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        store.sendCommand("pack", fromAutomation: true)
                        dismiss()
                    }
                }
            }
        }
    }
}

/// 可嵌入 `CustomForgeSheet` 或 `ShibingSoulSheet` 的本命十兵核心交互面板
struct ShibingSoulPanelView: View {
    @Bindable var store: MudGameStore
    var preferredWeaponId: String? = nil
    var onNavigateToJianghu: (() -> Void)? = nil

    @State private var activeWeaponId: String = ""
    @State private var localHint: String = ""
    @State private var confirmingSanWeapon: MudShibingWeaponEntry? = nil
    @State private var confirmingImbue: (weapon: MudShibingWeaponEntry, elemKey: String, elemTitle: String, isOverwrite: Bool)? = nil

    private struct EssenceOption: Identifiable {
        let id: String
        let title: String
        let rankTitle: String
        let effectSummary: String
        let isMythic: Bool
    }

    private static let essenceOptions: [EssenceOption] = [
        EssenceOption(
            id: "hunyuan",
            title: "太初混元神粹",
            rankTitle: "太古十兵（白板+35%）",
            effectSummary: "【五行混元天威】忽视防御+8%、终伤+6%，命中概率迸发混元真伤并汲血35%",
            isMythic: true
        ),
        EssenceOption(
            id: "gold",
            title: "太白庚金粹",
            rankTitle: "上古十兵（白板+28%）",
            effectSummary: "【庚金破甲】常驻忽视目标 6% 防御",
            isMythic: false
        ),
        EssenceOption(
            id: "wood",
            title: "青木长生粹",
            rankTitle: "上古十兵（白板+28%）",
            effectSummary: "【乙木汲生】命中 25% 几率汲取伤害 12% 化为气血",
            isMythic: false
        ),
        EssenceOption(
            id: "water",
            title: "玄冥寒水粹",
            rankTitle: "上古十兵（白板+28%）",
            effectSummary: "【玄冥凝霜】命中 20% 几率冻滞经脉，降低目标 20% 攻速",
            isMythic: false
        ),
        EssenceOption(
            id: "fire",
            title: "离火真阳粹",
            rankTitle: "上古十兵（白板+28%）",
            effectSummary: "【离火焚心】命中 25% 几率引爆剑火，追加至多 28% 攻击真伤",
            isMythic: false
        ),
        EssenceOption(
            id: "earth",
            title: "戊己厚土粹",
            rankTitle: "上古十兵（白板+28%）",
            effectSummary: "【厚土震岳】常驻减伤+5%，命中 15% 几率震麻对手 1.2 秒",
            isMythic: false
        )
    ]

    private var sbState: MudShibingState {
        store.shibingState
    }

    private var currentWeapon: MudShibingWeaponEntry? {
        if let preferredWeaponId, !preferredWeaponId.isEmpty {
            return sbState.weapons.first(where: { $0.id == preferredWeaponId })
        }
        if !activeWeaponId.isEmpty,
           let match = sbState.weapons.first(where: { $0.id == activeWeaponId }) {
            return match
        }
        if !sbState.selectedId.isEmpty,
           let match = sbState.weapons.first(where: { $0.id == sbState.selectedId }) {
            return match
        }
        return sbState.weapons.first
    }

    private func essenceCount(for key: String) -> Int {
        switch key {
        case "hunyuan": return sbState.lingcui.hunyuan
        case "gold": return sbState.lingcui.gold
        case "wood": return sbState.lingcui.wood
        case "water": return sbState.lingcui.water
        case "fire": return sbState.lingcui.fire
        case "earth": return sbState.lingcui.earth
        default: return 0
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let bannerText = !localHint.isEmpty ? localHint : sbState.notice
            let bannerIsErr = !localHint.isEmpty ? true : sbState.noticeError
            if !bannerText.isEmpty {
                WuxiaCard(padding: 10) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: bannerIsErr ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                            .foregroundStyle(bannerIsErr ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                        Text(bannerText)
                            .font(WuxiaTheme.captionFont.weight(.semibold))
                            .foregroundStyle(bannerIsErr ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                        Spacer()
                    }
                }
            }

            if let vault = sbState.vault {
                vaultResonanceCard(vault)
            }

            lingcuiReserveCard

            if !sbState.hasLoaded {
                WuxiaCard {
                    HStack {
                        ProgressView()
                            .padding(.trailing, 6)
                        Text("正在感应本命神兵器魂…")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Spacer()
                    }
                }
            } else if let pid = preferredWeaponId, !pid.isEmpty, currentWeapon == nil {
                WuxiaCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("该自制防具/饰品不可孕育本命器魂")
                            .font(WuxiaTheme.sectionSerifFont)
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        Text("「本命十兵」器魂仅限干将莫邪炉法锻造的自制主手武器（刀/剑/棍/杖/鞭/拳套）与自制暗器；防具与饰品可使用上方「洗练 / 升阳神材 / 题名」工序强固词条。")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                }
            } else if sbState.weapons.isEmpty {
                if sbState.vault == nil {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("尚未持有可认主的自制兵器")
                                .font(WuxiaTheme.sectionSerifFont)
                                .foregroundStyle(WuxiaTheme.primaryInk)
                            Text("请先赴扬州打铁铺后院「铸剑庐」找莫邪购置成对锻造神铁，合成自制主手武器（刀/剑/棍/杖/鞭/拳套）或自制暗器后，即可在此滴血认主培养十阶本命器魂。")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                    }
                }
            } else {
                if preferredWeaponId == nil && sbState.weapons.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(sbState.weapons) { w in
                                let isSel = currentWeapon?.id == w.id
                                WuxiaActionChip(
                                    "\(w.name)\(w.bound ? " · Lv.\(w.lv)" : "")",
                                    systemImage: w.worn ? "checkmark.shield.fill" : nil,
                                    style: isSel ? .primary : .secondary
                                ) {
                                    activeWeaponId = w.id
                                    store.sendCommand("shibing select \(w.id)", fromAutomation: true)
                                }
                            }
                        }
                    }
                }

                if let weapon = currentWeapon {
                    weaponSoulStatusCard(weapon)

                    if weapon.bound {
                        if weapon.lv == 9 && weapon.exp >= weapon.nextExp && !weapon.san {
                            sanctifyCard(weapon)
                        }
                        if weapon.san {
                            essenceImbueCard(weapon)
                        }
                        if weapon.lv >= 10 {
                            fourTechniquesCard(weapon)
                        }
                    }
                }
            }
        }
        .onAppear {
            if let pid = preferredWeaponId, !pid.isEmpty {
                activeWeaponId = pid
                store.sendCommand("shibing select \(pid)", fromAutomation: true)
            } else {
                store.sendCommand("shibing", fromAutomation: true)
            }
            if store.packItems.isEmpty {
                store.sendCommand("pack", fromAutomation: true)
            }
        }
        .confirmationDialog(
            "确认献祭 2000 点当前最大内力执行圣化？",
            isPresented: Binding(
                get: { confirmingSanWeapon != nil },
                set: { if !$0 { confirmingSanWeapon = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = confirmingSanWeapon {
                Button("献祭 2000 内力 · 圣化开灵", role: .destructive) {
                    store.sendCommand("shibing san \(target.id)")
                    confirmingSanWeapon = nil
                }
            }
            Button("取消", role: .cancel) {
                confirmingSanWeapon = nil
            }
        } message: {
            Text("仅扣除当前已修成的最大内力 2000 点，不损伤内力上限，日后打坐可重新修满。")
        }
        .confirmationDialog(
            confirmingImbue?.isOverwrite == true ? "确认消耗 50 元晶洗魂重浸？" : "确认浸入唯一器魂槽？",
            isPresented: Binding(
                get: { confirmingImbue != nil },
                set: { if !$0 { confirmingImbue = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let info = confirmingImbue {
                Button(
                    info.isOverwrite
                        ? "消耗 1 颗\(info.elemTitle) + 50 元晶覆盖旧器魂"
                        : "浸入 1 颗\(info.elemTitle)晋升十兵",
                    role: info.isOverwrite ? .destructive : nil
                ) {
                    store.sendCommand("shibing imbue \(info.weapon.id) \(info.elemKey)")
                    confirmingImbue = nil
                }
            }
            Button("取消", role: .cancel) {
                confirmingImbue = nil
            }
        } message: {
            if let info = confirmingImbue {
                if info.isOverwrite {
                    Text("十兵严格仅设唯一灵粹槽，新灵粹将完整替换旧灵粹属性与特效（旧灵粹不退还，绝不叠加）。")
                } else {
                    Text("浸入后该神兵将突破至第 10 阶红品十兵，并解锁藏剑、插剑镇场、召剑、追剑四诀！")
                }
            }
        }
    }

    // MARK: - 离体藏剑 / 插剑镇场共鸣卡片

    private func vaultResonanceCard(_ vault: MudShibingVaultInfo) -> some View {
        WuxiaCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: vault.mode == "stab" ? "bolt.horizontal.circle.fill" : "sparkles")
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                    Text(vault.mode == "stab" ? "十兵插剑镇场中" : "十兵丹田温养中")
                        .font(WuxiaTheme.sectionSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Spacer()
                    Text(vault.rankLabel)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                }

                Text(MudRichText.parse(vault.weaponColorName).attributed)
                    .font(WuxiaTheme.titleSerifFont)

                Text(vault.mode == "stab"
                     ? "镇场地标：\(vault.roomName)（灵魄：\(vault.elemLabel)）"
                     : "温养位置：丹田气海（灵魄：\(vault.elemLabel)，外人无法窥探）")
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                HStack(spacing: 10) {
                    WuxiaActionChip("召剑归鞘", systemImage: "hand.raised.fill", style: .primary) {
                        store.sendCommand("shibing summon")
                    }
                    if vault.mode == "stab" {
                        WuxiaActionChip("人剑合一 · 追剑", systemImage: "location.north.line.fill", style: .gold) {
                            store.sendCommand("shibing miss")
                            onNavigateToJianghu?()
                        }
                    }
                    Spacer()
                }
            }
        }
    }

    // MARK: - 五行灵粹储备与五灵归一

    private var lingcuiReserveCard: some View {
        let lc = sbState.lingcui
        return WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("天地灵粹行囊")
                        .font(WuxiaTheme.sectionSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Spacer()
                    Text("元晶：\(lc.yuanjing)")
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                }

                HStack(spacing: 8) {
                    Text("太初混元神粹：\(lc.hunyuan)")
                        .font(WuxiaTheme.subheadlineFont.weight(.bold))
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                    Spacer()
                    Text("金\(lc.gold) · 木\(lc.wood) · 水\(lc.water) · 火\(lc.fire) · 土\(lc.earth)")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                }

                if lc.canCombineFiveElements {
                    HStack {
                        Text("五系灵粹已集齐！可五合一熔炼红品【太初混元神粹】")
                            .font(.caption2)
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                        Spacer()
                        WuxiaActionChip("五灵归一合成", systemImage: "flame.fill", style: .primary) {
                            combineFiveElements()
                        }
                    }
                } else {
                    Text("提示：参与双数整点六大名胜「天地奇遇」或讨伐高阶世界首领可获五行灵粹；集齐金木水火土各 1 颗可五合一熔炼【太初混元神粹】。")
                        .font(.caption2)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                }
            }
        }
    }

    private func combineFiveElements() {
        let keywords = ["太白庚金粹", "青木长生粹", "玄冥寒水粹", "离火真阳粹", "戊己厚土粹"]
        if let targetItem = store.packItems.first(where: { item in
            keywords.contains(where: { item.plainName.contains($0) })
        }) {
            store.sendCommand("combine \(targetItem.id)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                let sel = currentWeapon?.id ?? ""
                store.sendCommand(sel.isEmpty ? "shibing" : "shibing select \(sel)", fromAutomation: true)
            }
        } else {
            store.sendCommand("pack", fromAutomation: true)
        }
    }

    // MARK: - 当前选中神兵器魂详情

    private func weaponSoulStatusCard(_ w: MudShibingWeaponEntry) -> some View {
        WuxiaCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(MudRichText.parse(w.colorName).attributed)
                        .font(WuxiaTheme.titleSerifFont)
                    if w.worn {
                        Text("穿戴中")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(WuxiaTheme.jadeGreen.opacity(0.16)))
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                    }
                    Spacer()
                    Text(w.bound
                         ? (w.lv >= 10 ? (w.rank == 2 ? "Lv.10 太古十兵" : "Lv.10 上古十兵") : "器魂第 \(w.lv) 阶")
                         : "尚未认主")
                        .font(WuxiaTheme.captionFont.weight(.bold))
                        .foregroundStyle(w.lv >= 10 ? WuxiaTheme.cinnabarRed : WuxiaTheme.bronzeGold)
                }

                if !w.otherOwner.isEmpty {
                    Text("此兵刃已认「\(w.otherOwner)」为主，外人无法握持或抹除印记。")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                } else if !w.bound {
                    Text("滴血认主后即觉醒第 1 阶本命器魂（白板攻命+2%，自动加锁防误拆），持之斩敌饮血可一路成长至第 9 阶圆满并突破旷世十兵。")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                    HStack {
                        WuxiaActionChip("滴血认主", systemImage: "drop.fill", style: .primary) {
                            store.sendCommand("shibing bind \(w.id)")
                        }
                        Spacer()
                    }
                } else {
                    HStack {
                        Text("器魂白板增幅：+\(w.soulPct)%")
                            .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                        Spacer()
                        Text("累计饮血斩敌：\(w.kills)")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }

                    if w.lv < 10 {
                        let ratio = w.nextExp > 0 ? min(1.0, Double(w.exp) / Double(w.nextExp)) : 1.0
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(w.lv < 9 ? "饮血灵性进度（升至第 \(w.lv + 1) 阶）" : "九阶圆满圣化进度")
                                    .font(.caption2)
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                Spacer()
                                Text("\(w.exp) / \(w.nextExp)")
                                    .font(WuxiaTheme.monoNumberFont)
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                            }
                            ProgressView(value: ratio)
                                .tint(WuxiaTheme.cinnabarRed)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("十兵灵魄：\(w.elemName)")
                                .font(WuxiaTheme.subheadlineFont.weight(.bold))
                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                            Text(w.effectDesc)
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                        }
                    }

                    if !w.auraDesc.isEmpty {
                        Divider()
                        HStack(alignment: .top, spacing: 6) {
                            Text("[\(w.auraTag)]")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                            Text(MudRichText.parse(w.auraDesc).attributed)
                                .font(.caption2)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 9 阶圆满：内力圣化

    private func teleportToZhujianlu(weaponId: String) {
        localHint = ""
        store.sendCommand("shenxing go yz/zhujianlu")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            store.sendCommand(weaponId.isEmpty ? "shibing" : "shibing select \(weaponId)", fromAutomation: true)
        }
    }

    private func sanctifyCard(_ w: MudShibingWeaponEntry) -> some View {
        let readyToSan = sbState.inZhujianlu && sbState.realmLevel >= 3 && sbState.maxMp >= 30000
        return WuxiaCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "flame.circle.fill")
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                    Text("九阶极境 · 铸剑庐内力圣化")
                        .font(WuxiaTheme.sectionSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Spacer()
                    Text(sbState.inZhujianlu ? "已就位铸剑庐" : "需赴铸剑庐")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(sbState.inZhujianlu ? WuxiaTheme.jadeGreen : WuxiaTheme.cinnabarRed)
                }

                Text("条件：亲临「扬州城·铸剑庐」干将神炉前，境界达宗师及以上、最大内力满 30000（当前 \(sbState.maxMp)），献祭 2000 点当前最大内力为神兵开灵。")
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                HStack(spacing: 10) {
                    WuxiaActionChip(
                        "执行内力圣化 (-2000内力)",
                        systemImage: "bolt.shield.fill",
                        style: readyToSan ? .primary : .secondary
                    ) {
                        if !sbState.inZhujianlu {
                            localHint = "内力圣化须亲临「扬州城·铸剑庐」，可先点击右侧按钮一键神行前往。"
                        } else if sbState.realmLevel < 3 {
                            localHint = "武道境界需至少达到「宗师」方可承受内力圣化。"
                        } else if sbState.maxMp < 30000 {
                            localHint = "最大内力需满 30000 点（当前 \(sbState.maxMp)）方可执行内力圣化。"
                        } else {
                            localHint = ""
                            confirmingSanWeapon = w
                        }
                    }
                    if !sbState.inZhujianlu {
                        WuxiaActionChip("神行赴铸剑庐", systemImage: "paperplane.fill", style: .gold) {
                            teleportToZhujianlu(weaponId: w.id)
                        }
                    }
                    Spacer()
                }
            }
        }
    }

    // MARK: - 唯一器魂槽：天地灵粹浸入 / 洗魂重浸

    private func essenceImbueCard(_ w: MudShibingWeaponEntry) -> some View {
        let isOverwrite = w.lv >= 10 && !w.elem.isEmpty
        return WuxiaCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(isOverwrite ? "唯一器魂槽 · 洗魂重浸" : "唯一器魂槽 · 灵粹浸入晋升十兵")
                        .font(WuxiaTheme.sectionSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Spacer()
                    if sbState.inZhujianlu {
                        Text("已就位铸剑庐")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                    } else {
                        WuxiaActionChip("神行赴铸剑庐", systemImage: "paperplane.fill", style: .gold) {
                            teleportToZhujianlu(weaponId: w.id)
                        }
                    }
                }

                Text(isOverwrite
                     ? "每柄十兵仅设唯一灵粹槽（绝不叠加）。当前已浸入「\(w.elemName)」，如需改换其它灵粹需在铸剑庐额外消耗 50 枚元晶替换旧魂。"
                     : "每柄十兵仅能浸入唯一一颗灵粹：浸入五系合一的【太初混元神粹】可直达至高【太古十兵】（+35%），浸入单系灵粹可晋升【上古十兵】（+28%）。")
                    .font(.caption2)
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                ForEach(Self.essenceOptions) { opt in
                    let have = essenceCount(for: opt.id)
                    let isCurrent = (w.lv >= 10 && w.elem == opt.id)
                    let canImbueNow = sbState.inZhujianlu && have >= 1 && (!isOverwrite || sbState.lingcui.yuanjing >= 50)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(opt.title)
                                .font(WuxiaTheme.subheadlineFont.weight(.bold))
                                .foregroundStyle(opt.isMythic ? WuxiaTheme.cinnabarRed : WuxiaTheme.primaryInk)
                            Text("持有 \(have)")
                                .font(.caption2)
                                .foregroundStyle(have > 0 ? WuxiaTheme.jadeGreen : WuxiaTheme.mutedInk)
                            Spacer()
                            if isCurrent {
                                Text("当前灵魄")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(WuxiaTheme.jadeGreen)
                            } else {
                                WuxiaActionChip(
                                    isOverwrite ? "重浸" : "浸入",
                                    style: canImbueNow ? (opt.isMythic ? .primary : .gold) : .secondary
                                ) {
                                    if !sbState.inZhujianlu {
                                        localHint = "浸入天地灵粹须借「扬州城·铸剑庐」干将炉火，请先点击右上角「神行赴铸剑庐」。"
                                    } else if have < 1 {
                                        localHint = "行囊中尚无可用的未锁定【\(opt.title)】。"
                                    } else if isOverwrite && sbState.lingcui.yuanjing < 50 {
                                        localHint = "洗魂重浸覆盖旧灵粹需额外消耗 50 枚未锁定元晶（当前 \(sbState.lingcui.yuanjing)）。"
                                    } else {
                                        localHint = ""
                                        confirmingImbue = (weapon: w, elemKey: opt.id, elemTitle: opt.title, isOverwrite: isOverwrite)
                                    }
                                }
                            }
                        }
                        Text("\(opt.rankTitle) · \(opt.effectSummary)")
                            .font(.caption2)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                    .padding(9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(WuxiaTheme.elevatedSlotBackground)
                    )
                }
            }
        }
    }

    // MARK: - 十兵通灵四诀

    private func fourTechniquesCard(_ w: MudShibingWeaponEntry) -> some View {
        WuxiaCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "wand.and.stars")
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                    Text("十兵通灵四诀（藏 · 插 · 召 · 追）")
                        .font(WuxiaTheme.sectionSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Spacer()
                }

                Text("可将十兵敛入丹田隐去锋芒，或插于当前公共江湖地标立碑镇场（往来侠客皆可瞻仰，且你可从千里之外凭人剑感应瞬移归来）。神兵真身受角色存档保护，掉线重启永不丢失。")
                    .font(.caption2)
                    .foregroundStyle(WuxiaTheme.secondaryInk)

                HStack(spacing: 10) {
                    WuxiaActionChip("藏剑入丹田", systemImage: "eye.slash.fill", style: .secondary) {
                        store.sendCommand("shibing hide \(w.id)")
                    }
                    WuxiaActionChip("插剑镇场", systemImage: "bolt.horizontal.fill", style: .primary) {
                        store.sendCommand("shibing stab \(w.id)")
                    }
                    Spacer()
                }
            }
        }
    }
}
