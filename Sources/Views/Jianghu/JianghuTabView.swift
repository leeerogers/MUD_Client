import SwiftUI

/// 「江湖」竖屏主战屏：
/// 顶栏状态篆印 + 直观「上北下南 · 左西右东」主屏方位格 + 房间人物横条 + 单行传音栏 + 自动折叠刷屏的富文本战报流 + 紧凑单行绝招与气血内力底栏
struct JianghuTabView: View {
    @Bindable var store: MudGameStore
    var topSafeInset: CGFloat = 0

    @State private var isSceneDescExpanded: Bool = false
    @State private var isSpatialCrossVisible: Bool = true
    @State private var isChannelBoxExpanded: Bool = true
    @State private var rawCommandDraft: String = ""
    @State private var isLogNearBottom: Bool = true
    @State private var buffFloatSavedOffset: CGSize = .zero
    @State private var buffFloatLiveDrag: CGSize = .zero

    private struct ResolvedExitSlot {
        let dirCommand: String
        let arrowPrefix: String
        let arrowSuffix: String
        let destination: String
    }

    private static let extraDirectionLabels: [String: String] = [
        "up": "▲ 上", "down": "▼ 下", "enter": "⏎ 进", "out": "⏎ 出",
        "northup": "↑ 北上", "southup": "↓ 南上", "eastup": "东上 →", "westup": "← 西上",
        "northdown": "↑ 北下", "southdown": "↓ 南下", "eastdown": "东下 →", "westdown": "← 西下"
    ]

    var body: some View {
        VStack(spacing: 0) {
            topHeaderBar

            if isSceneDescExpanded && !store.roomRawDesc.isEmpty {
                Divider()
                Text(MudRichText.parse(store.roomRawDesc).attributed)
                    .font(WuxiaTheme.subheadlineFont)
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(WuxiaTheme.cardBackground.opacity(0.96))
            }

            Divider()

            // 多行可滚动「江湖传音」视窗 + 自动滚开关（随战报流置顶，点击可发言/筛选）
            channelPreviewSection

            Divider()

            // 核心虚拟化富文本战斗/叙事流（上移至主视野阅读区）
            combatLogStream

            Divider()

            // 正在打坐/疗伤/挖矿/练习时的状态控制胶囊条
            if let act = store.activityState {
                activityBanner(act)
            }

            // 直观「上北下南·左西右东」空间方位格 + 场景交互芯片（下移至单手拇指操控区）
            sceneAndSpatialExitsSection

            // 房间内 NPC / 怪物 / 玩家横向卡片条（严格锁定单行高度，紧贴拇指区）
            if !store.roomEntities.isEmpty {
                roomEntitiesStrip
            }

            // 底部单手拇指操作坞：单行紧凑招式栏 + 气血内力 + 手动指令框
            bottomThumbCombatDock
        }
        .background(WuxiaTheme.canvasBackground)
        .sheet(item: $store.activeEntitySheet) { detail in
            EntityInteractionSheet(store: store, detail: detail)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.isShowingCompassSheet) {
            CompassAndMapSheet(store: store, selectedMode: store.compassInitialSegment)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.isShowingChatSheet) {
            ChannelChatSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.isShowingGMPanel) {
            GMConsoleSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $store.isShowingShenxingSheet) {
            ShenxingSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - 1. 顶部房间标题与舆图/快行栏

    private var topHeaderBar: some View {
        let stripTopPad: CGFloat = topSafeInset >= 61 ? 13 : (topSafeInset >= 54 ? 11 : (topSafeInset >= 44 ? 8 : max(4, topSafeInset)))
        let cutoutClearance: CGFloat = topSafeInset >= 44 ? max(2, topSafeInset - stripTopPad - 35) : 2

        return VStack(spacing: 0) {
            InGameTimeBatteryStrip(topSafeInset: topSafeInset)

            Spacer()
                .frame(height: cutoutClearance)

            HStack(spacing: 8) {
                let sealChar = store.inCombat ? "战" : (store.activityState?.sealCharacter ?? "闲")
                SealStatusBadge(sealChar, isAlert: store.inCombat)

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isSceneDescExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(store.roomName.isEmpty ? "江湖某处" : store.roomName)
                            .font(WuxiaTheme.titleSerifFont)
                            .foregroundStyle(WuxiaTheme.primaryInk)
                            .lineLimit(1)
                        Image(systemName: isSceneDescExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                    .frame(minHeight: 30)
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                // 折叠/展开主屏方位盘开关
                Button {
                    WuxiaHaptics.lightTap()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isSpatialCrossVisible.toggle()
                    }
                } label: {
                    Image(systemName: isSpatialCrossVisible ? "safari.fill" : "safari")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isSpatialCrossVisible ? WuxiaTheme.cinnabarRed : WuxiaTheme.secondaryInk)
                        .frame(width: 31, height: 31)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isSpatialCrossVisible ? "收起主屏方位盘" : "展开主屏方位盘")

                Button {
                    store.compassInitialSegment = 1
                    store.sendCommand("map here", fromAutomation: true)
                    store.isShowingCompassSheet = true
                } label: {
                    Label("舆图", systemImage: "map.fill")
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .frame(minWidth: 42, minHeight: 31)
                        .background(WuxiaTheme.cinnabarRed, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 3)
        }
        .background(WuxiaTheme.cardBackground)
    }

    // MARK: - 2. 直观「上北下南 · 左西右东」紧凑空间方位十字九宫格 + 场景动作

    private var sceneAndSpatialExitsSection: some View {
        let layout = resolveSpatialLayout()
        let topRowHasExit = layout.nw != nil || layout.n != nil || layout.ne != nil
        let bottomRowHasExit = layout.sw != nil || layout.s != nil || layout.se != nil

        return VStack(alignment: .leading, spacing: 4) {
            if isSpatialCrossVisible && !store.roomExits.isEmpty {
                VStack(spacing: 3.5) {
                    // 第一行：西北 | ↑ 北 | 东北（整行无出口时自动压扁为 18pt 轻量方位水印）
                    HStack(spacing: 5) {
                        spatialExitCell(slot: layout.nw, cardinalWatermark: nil, rowHeight: topRowHasExit ? 25 : 18)
                        spatialExitCell(slot: layout.n, cardinalWatermark: "北", rowHeight: topRowHasExit ? 25 : 18)
                        spatialExitCell(slot: layout.ne, cardinalWatermark: nil, rowHeight: topRowHasExit ? 25 : 18)
                    }
                    // 第二行：← 西 | ● 当前所在 | 东 →
                    HStack(spacing: 5) {
                        spatialExitCell(slot: layout.w, cardinalWatermark: "西", rowHeight: 25)
                        centerCurrentRoomAnchor
                        spatialExitCell(slot: layout.e, cardinalWatermark: "东", rowHeight: 25)
                    }
                    // 第三行：西南 | ↓ 南 | 东南（整行无出口时自动压扁为 18pt 轻量方位水印）
                    HStack(spacing: 5) {
                        spatialExitCell(slot: layout.sw, cardinalWatermark: nil, rowHeight: bottomRowHasExit ? 25 : 18)
                        spatialExitCell(slot: layout.s, cardinalWatermark: "南", rowHeight: bottomRowHasExit ? 25 : 18)
                        spatialExitCell(slot: layout.se, cardinalWatermark: nil, rowHeight: bottomRowHasExit ? 25 : 18)
                    }
                }
                .padding(.horizontal, 38)
                .padding(.vertical, 4)
            }

            // 额外地势出口（上楼/下楼/进入/离开）与房间内嵌交互物（石碑/牌匾/搜索等）
            let hasExtraRow = !layout.overflowDirs.isEmpty
                || (!isSpatialCrossVisible && !store.roomExits.isEmpty)
                || !store.roomCommands.isEmpty
                || !store.roomInlineCommands.isEmpty

            if hasExtraRow {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        let dirsToShow = isSpatialCrossVisible ? layout.overflowDirs : store.roomExits.keys.sorted()
                        ForEach(dirsToShow, id: \.self) { dir in
                            let target = shortRoomLabel(store.roomExits[dir] ?? dir)
                            let dirTag = Self.extraDirectionLabels[dir] ?? dir
                            WuxiaActionChip("\(dirTag)·\(target)", style: .secondary) {
                                store.sendCommand("go \(dir)")
                            }
                        }

                        ForEach(store.roomCommands) { cmd in
                            WuxiaActionChip(cmd.name, systemImage: "hand.tap", style: .gold) {
                                store.sendCommand(cmd.cmd)
                            }
                        }

                        ForEach(store.roomInlineCommands) { inlineCmd in
                            WuxiaActionChip(inlineCmd.label, systemImage: "sparkle.magnifyingglass", style: .gold) {
                                store.sendCommand(inlineCmd.command)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .background(WuxiaTheme.cardBackground.opacity(0.96))
    }

    private var centerCurrentRoomAnchor: some View {
        Button {
            WuxiaHaptics.lightTap()
            store.sendCommand("look")
        } label: {
            HStack(spacing: 3) {
                Circle()
                    .fill(WuxiaTheme.cinnabarRed)
                    .frame(width: 5, height: 5)
                Text(shortRoomLabel(store.roomName.isEmpty ? "当前位置" : store.roomName))
                    .font(.system(size: 12, weight: .bold, design: .serif))
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 5)
            .frame(maxWidth: .infinity, minHeight: 25, maxHeight: 25)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(WuxiaTheme.bronzeGold.opacity(0.11))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.45), lineWidth: 0.9)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("当前所在：\(store.roomName)，点击观察四周")
    }

    @ViewBuilder
    private func spatialExitCell(slot: ResolvedExitSlot?, cardinalWatermark: String?, rowHeight: CGFloat) -> some View {
        if let slot {
            Button {
                WuxiaHaptics.lightTap()
                store.sendCommand("go \(slot.dirCommand)")
            } label: {
                HStack(spacing: 2.5) {
                    if !slot.arrowPrefix.isEmpty {
                        Text(slot.arrowPrefix)
                            .font(.system(size: 10.5, weight: .heavy))
                            .foregroundStyle(WuxiaTheme.cinnabarRed)
                    }
                    Text(shortRoomLabel(slot.destination))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WuxiaTheme.primaryInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if !slot.arrowSuffix.isEmpty {
                        Text(slot.arrowSuffix)
                            .font(.system(size: 10.5, weight: .heavy))
                            .foregroundStyle(WuxiaTheme.cinnabarRed)
                    }
                }
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(WuxiaTheme.elevatedSlotBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(WuxiaTheme.hairlineBorder, lineWidth: 0.9)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else if let watermark = cardinalWatermark {
            Text(watermark)
                .font(.system(size: 10))
                .foregroundStyle(WuxiaTheme.mutedInk.opacity(0.25))
                .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(WuxiaTheme.hairlineBorder.opacity(0.32), style: StrokeStyle(lineWidth: 0.7, dash: [3, 3]))
                )
        } else {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight)
        }
    }

    private func resolveSpatialLayout() -> (
        nw: ResolvedExitSlot?, n: ResolvedExitSlot?, ne: ResolvedExitSlot?,
        w: ResolvedExitSlot?, e: ResolvedExitSlot?,
        sw: ResolvedExitSlot?, s: ResolvedExitSlot?, se: ResolvedExitSlot?,
        overflowDirs: [String]
    ) {
        var used = Set<String>()

        func pick(_ candidates: [(dir: String, pre: String, suf: String)]) -> ResolvedExitSlot? {
            for c in candidates {
                if let dest = store.roomExits[c.dir] {
                    used.insert(c.dir)
                    return ResolvedExitSlot(dirCommand: c.dir, arrowPrefix: c.pre, arrowSuffix: c.suf, destination: dest)
                }
            }
            return nil
        }

        let nw = pick([("northwest", "↖", "")])
        let n = pick([("north", "↑", ""), ("northup", "↑上", ""), ("northdown", "↑下", "")])
        let ne = pick([("northeast", "", "↗")])
        let w = pick([("west", "←", ""), ("westup", "←上", ""), ("westdown", "←下", "")])
        let e = pick([("east", "", "→"), ("eastup", "", "上→"), ("eastdown", "", "下→")])
        let sw = pick([("southwest", "↙", "")])
        let s = pick([("south", "↓", ""), ("southup", "↓上", ""), ("southdown", "↓下", "")])
        let se = pick([("southeast", "", "↘")])

        let overflow = store.roomExits.keys.sorted().filter { !used.contains($0) }
        return (nw, n, ne, w, e, sw, s, se, overflow)
    }

    /// 自动剥离与当前房间相同的区域前缀（例如当前在「新手-训练室」，出口「新手-练功房」精简显示为「练功房」）
    private func shortRoomLabel(_ raw: String) -> String {
        if let dashIdx = store.roomName.firstIndex(of: "-") {
            let prefix = String(store.roomName[...dashIdx])
            if raw.hasPrefix(prefix) && raw.count > prefix.count {
                return String(raw.dropFirst(prefix.count))
            }
        }
        return raw
    }

    // MARK: - 3. 房间人物/怪物紧凑横条（专属任务目标自动置顶并醒目高亮）

    private var prioritizedRoomEntities: [MudRoomEntity] {
        store.roomEntities.enumerated().sorted { lhs, rhs in
            let p0 = entitySortPriority(lhs.element)
            let p1 = entitySortPriority(rhs.element)
            if p0 != p1 { return p0 < p1 }
            return lhs.offset < rhs.offset
        }.map(\.element)
    }

    private func entitySortPriority(_ e: MudRoomEntity) -> Int {
        if store.isMyQuestTarget(e) { return 0 }
        if store.isMyRealmBoss(e) { return 1 }
        if e.isHostileInvader { return 2 }
        if e.id == store.playerId { return 3 }
        return 4
    }

    private var roomEntitiesStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(prioritizedRoomEntities) { entity in
                    let isSelf = entity.id == store.playerId
                    let isQuestTarget = store.isMyQuestTarget(entity)
                    let isRealmBoss = store.isMyRealmBoss(entity)
                    Button {
                        WuxiaHaptics.lightTap()
                        if isSelf {
                            store.activeEntitySheet = MudEntityDetail(
                                id: entity.id,
                                rawName: entity.rawName,
                                rawDesc: "当前境界：\(WuxiaTheme.realmName(for: store.realmLevel))\n气血：\(entity.hp)/\(entity.maxHp)\n内力：\(entity.mp)/\(entity.maxMp)",
                                commands: [
                                    MudCommandButton(name: "打坐吐纳", cmd: "dazuo"),
                                    MudCommandButton(name: "运功疗伤", cmd: "liaoshang"),
                                    MudCommandButton(name: "端详自身", cmd: "look \(entity.id)"),
                                    MudCommandButton(name: "刷新状态", cmd: "score")
                                ]
                            )
                        } else {
                            store.sendCommand("select \(entity.id)")
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                HStack(spacing: 2) {
                                    if isQuestTarget {
                                        Image(systemName: "scope")
                                            .font(.system(size: 9.5, weight: .black))
                                    }
                                    Text(roleBadgeTag(for: entity, isSelf: isSelf))
                                        .font(.caption2.weight(.heavy))
                                        .lineLimit(1)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(.white)
                                .padding(.horizontal, isQuestTarget ? 6 : 5)
                                .padding(.vertical, 1.5)
                                .background(roleBadgeColor(for: entity, isSelf: isSelf), in: RoundedRectangle(cornerRadius: 4))

                                Text(compactEntityDisplayName(for: entity, isSelf: isSelf))
                                    .font(isQuestTarget ? WuxiaTheme.subheadlineFont.weight(.bold) : WuxiaTheme.subheadlineFont)
                                    .foregroundStyle(entityNameColor(for: entity, isSelf: isSelf))
                                    .lineLimit(1)

                                if isQuestTarget {
                                    Text("目标")
                                        .font(.system(size: 9.5, weight: .heavy))
                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 0.5)
                                        .background(WuxiaTheme.bronzeGold.opacity(0.18), in: Capsule())
                                        .fixedSize(horizontal: true, vertical: false)
                                }

                                if !isSelf && !entity.buffs.isEmpty {
                                    let hasDebuff = entity.buffs.contains(where: \.isDownside)
                                    Text("\(entity.buffs.count)态")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(hasDebuff ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 0.5)
                                        .background((hasDebuff ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen).opacity(0.16), in: Capsule())
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                            }
                            if !entity.isGroundObject {
                                VitalsDualBar(
                                    hp: entity.hp,
                                    maxHp: entity.maxHp,
                                    mp: entity.mp,
                                    maxMp: entity.maxMp,
                                    compact: true
                                )
                            } else {
                                Text("点击察看 / 拾取")
                                    .font(.system(size: 10))
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .frame(minWidth: isQuestTarget ? 132 : 104, maxWidth: isQuestTarget ? 214 : 172, minHeight: 36, maxHeight: 38, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(
                                    isQuestTarget
                                        ? WuxiaTheme.cinnabarRed.opacity(0.18)
                                        : (isRealmBoss ? WuxiaTheme.bronzeGold.opacity(0.12) : WuxiaTheme.cardBackground)
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(
                                    isQuestTarget
                                        ? WuxiaTheme.cinnabarRed
                                        : (isRealmBoss ? WuxiaTheme.bronzeGold.opacity(0.8) : (isSelf ? WuxiaTheme.bronzeGold.opacity(0.6) : WuxiaTheme.hairlineBorder)),
                                    lineWidth: isQuestTarget ? 1.6 : 1.0
                                )
                        )
                        .shadow(color: isQuestTarget ? WuxiaTheme.cinnabarRed.opacity(0.35) : .clear, radius: 4, y: 1)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 3)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func compactEntityDisplayName(for entity: MudRoomEntity, isSelf: Bool) -> String {
        if isSelf && !store.playerName.isEmpty {
            return MudGameStore.extractPureCharacterName(store.playerName)
        }
        return MudGameStore.extractPureCharacterName(entity.plainName)
    }

    private func entityNameColor(for entity: MudRoomEntity, isSelf: Bool) -> Color {
        if store.isMyQuestTarget(entity) { return .white }
        if store.isMyRealmBoss(entity) { return WuxiaTheme.bronzeGold }
        if entity.isHostileInvader { return WuxiaTheme.cinnabarRed }
        if isSelf { return WuxiaTheme.bronzeGold }
        if entity.isMaster || entity.isTrader { return WuxiaTheme.jadeGreen }
        return WuxiaTheme.primaryInk
    }

    private func roleBadgeTag(for e: MudRoomEntity, isSelf: Bool) -> String {
        if store.isMyQuestTarget(e) { return e.questTag.isEmpty ? "缉拿" : e.questTag }
        if store.isMyRealmBoss(e) { return "首领" }
        if e.isHostileInvader { return "敌军" }
        if isSelf { return "己" }
        if e.isGroundObject { return "物" }
        if e.isMaster { return "师" }
        if e.isTrader { return "商" }
        if e.isFollower { return "随" }
        if e.isPlayer { return "侠" }
        return "人"
    }

    private func roleBadgeColor(for e: MudRoomEntity, isSelf: Bool) -> Color {
        if store.isMyQuestTarget(e) { return WuxiaTheme.cinnabarRed }
        if store.isMyRealmBoss(e) { return WuxiaTheme.bronzeGold }
        if e.isHostileInvader { return WuxiaTheme.cinnabarRed.opacity(0.88) }
        if isSelf { return WuxiaTheme.bronzeGold }
        if e.isGroundObject { return WuxiaTheme.mutedInk }
        if e.isMaster { return WuxiaTheme.cinnabarRed }
        if e.isTrader { return WuxiaTheme.jadeGreen }
        if e.isPlayer || e.isFollower { return WuxiaTheme.qiAzure }
        return WuxiaTheme.secondaryInk
    }

    // MARK: - 4. 持续状态横幅 (`type: "state"`)

    private func activityBanner(_ act: MudActivityState) -> some View {
        HStack(spacing: 8) {
            Button {
                WuxiaHaptics.lightTap()
                store.sendCommand("state info")
            } label: {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(act.title)
                            .font(WuxiaTheme.captionFont.weight(.bold))
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        let bannerDesc = store.activeStateRollingDesc.isEmpty ? (act.descriptions.first ?? "") : store.activeStateRollingDesc
                        if !bannerDesc.isEmpty {
                            Text(MudRichText.stripAllTags(bannerDesc))
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .lineLimit(1)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            WuxiaActionChip("进度", style: .secondary) {
                store.sendCommand("state info")
            }
            ForEach(act.commands) { btn in
                WuxiaActionChip(btn.name, style: .gold) {
                    store.sendCommand(btn.cmd)
                }
            }
            if !act.noStop {
                WuxiaActionChip("收功", style: .danger) {
                    store.sendCommand("state stop")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(WuxiaTheme.bronzeGold.opacity(0.10))
    }

    // MARK: - 5. 多行可滚动「江湖传音」视窗 + 信息流自动滚动开关

    private var channelPreviewSection: some View {
        let recentMessages = Array(store.chatMessages.suffix(30))

        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button {
                    WuxiaHaptics.lightTap()
                    store.unreadChatCount = 0
                    store.isShowingChatSheet = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(WuxiaTheme.bronzeGold)

                        Text("江湖传音")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(WuxiaTheme.bronzeGold)

                        if !isChannelBoxExpanded, let latest = recentMessages.last {
                            let prefix = latest.senderName.isEmpty ? "" : "\(latest.senderName)："
                            Text("[\(latest.displayTagLabel)] \(prefix)\(MudRichText.stripAllTags(latest.rawContent))")
                                .font(.system(size: 11.5))
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .lineLimit(1)
                        } else {
                            Text("· 点击发言 / 筛选")
                                .font(.system(size: 11))
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .lineLimit(1)
                        }

                        if store.unreadChatCount > 0 {
                            Text("\(min(99, store.unreadChatCount))")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(WuxiaTheme.cinnabarRed, in: Capsule())
                        }

                        Spacer(minLength: 2)
                    }
                    .frame(maxWidth: .infinity, minHeight: 25, maxHeight: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    WuxiaHaptics.lightTap()
                    withAnimation(.easeInOut(duration: 0.16)) {
                        isChannelBoxExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: isChannelBoxExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9.5, weight: .bold))
                        Text(isChannelBoxExpanded ? "收起" : "展开")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(WuxiaTheme.secondaryInk)
                    .padding(.horizontal, 7)
                    .frame(height: 21)
                    .background(WuxiaTheme.cardBackground.opacity(0.85), in: Capsule())
                    .overlay(Capsule().strokeBorder(WuxiaTheme.hairlineBorder, lineWidth: 0.8))
                }
                .buttonStyle(.plain)

                Button {
                    WuxiaHaptics.lightTap()
                    store.autoScrollLog.toggle()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: store.autoScrollLog ? "arrow.down.circle.fill" : "pause.circle.fill")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(store.autoScrollLog ? "自动滚:开" : "自动滚:关")
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(store.autoScrollLog ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold)
                    .padding(.horizontal, 7)
                    .frame(height: 21)
                    .background(
                        Capsule()
                            .fill(store.autoScrollLog ? WuxiaTheme.jadeGreen.opacity(0.14) : WuxiaTheme.bronzeGold.opacity(0.15))
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(store.autoScrollLog ? WuxiaTheme.jadeGreen.opacity(0.55) : WuxiaTheme.bronzeGold.opacity(0.55), lineWidth: 0.8)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.autoScrollLog ? "信息自动滚动已开启，点击关闭" : "信息自动滚动已关闭，点击开启")
            }
            .padding(.horizontal, 12)
            .padding(.top, 2)
            .padding(.bottom, isChannelBoxExpanded ? 1 : 2)

            if isChannelBoxExpanded {
                if recentMessages.isEmpty {
                    Button {
                        store.unreadChatCount = 0
                        store.isShowingChatSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Text("【闲聊】暂无最新江湖传音，点击此处在世界 / 门派频道发言…")
                                .font(.system(size: 12))
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 26)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    ScrollViewReader { chatProxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 2.5) {
                                ForEach(recentMessages) { msg in
                                    miniChannelRow(msg)
                                        .id(msg.id)
                                }
                                Color.clear
                                    .frame(height: 1)
                                    .id("__MINI_CHAT_BOTTOM__")
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 3)
                        }
                        .frame(height: min(62, max(26, CGFloat(min(recentMessages.count, 3)) * 19.5 + 4)))
                        .contentShape(Rectangle())
                        .onTapGesture {
                            store.unreadChatCount = 0
                            store.isShowingChatSheet = true
                        }
                        .onAppear {
                            chatProxy.scrollTo("__MINI_CHAT_BOTTOM__", anchor: .bottom)
                        }
                        .onChange(of: recentMessages.last?.id) { _, _ in
                            guard store.autoScrollLog else { return }
                            withAnimation(.easeOut(duration: 0.15)) {
                                chatProxy.scrollTo("__MINI_CHAT_BOTTOM__", anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .background(WuxiaTheme.elevatedSlotBackground.opacity(0.62))
    }

    private func miniChannelRow(_ msg: MudChatMessage) -> some View {
        let tagColor = channelBadgeTint(for: msg)
        var composed = AttributedString("【\(msg.displayTagLabel)】")
        composed.foregroundColor = tagColor
        composed.font = .system(size: 12, weight: .bold)

        if !msg.senderName.isEmpty {
            var senderPart = AttributedString("\(msg.senderName)：")
            senderPart.foregroundColor = WuxiaTheme.primaryInk
            senderPart.font = .system(size: 12, weight: .semibold)
            composed.append(senderPart)
        }

        let bodyPart = MudRichText.parse(
            msg.rawContent,
            defaultColorTag: channelDefaultColorTag(for: msg)
        ).attributed
        composed.append(bodyPart)

        return Text(composed)
            .font(.system(size: 12))
            .lineSpacing(1.5)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func channelDefaultColorTag(for msg: MudChatMessage) -> String {
        switch msg.channel {
        case "fam": return "HIY"
        case "tm", "tell": return msg.channelLabel == "密语" ? "HIR" : "HIG"
        case "pty": return "HIZ"
        case "rumor": return "HIM"
        case "sys": return "HIR"
        case "es": return "HIO"
        default: return "HIC"
        }
    }

    private func channelBadgeTint(for msg: MudChatMessage) -> Color {
        switch msg.channel {
        case "fam":
            return WuxiaTheme.bronzeGold
        case "tm", "tell":
            return msg.channelLabel == "密语" ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen
        case "pty":
            return Color.purple.opacity(0.88)
        case "rumor":
            return Color.pink.opacity(0.88)
        case "sys":
            return WuxiaTheme.cinnabarRed
        case "es":
            return Color.orange
        default:
            return msg.realmLevel >= 3 ? WuxiaTheme.bronzeGold : WuxiaTheme.qiAzure
        }
    }

    // MARK: - 6. 富文本战斗与剧情日志流（精确高度布局 + 可选自动滚屏开关 + 刷屏自动折叠 ×N）

    private var combatLogStream: some View {
        GeometryReader { outerGeo in
            ScrollViewReader { proxy in
                ZStack(alignment: .bottomTrailing) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(store.logLines) { line in
                                EquatableMudLogRow(line: line) { cmd in
                                    store.sendCommand(cmd)
                                }
                                .equatable()
                                .id(line.id)
                            }

                            Color.clear
                                .frame(height: 2)
                                .id("__BOTTOM__")
                                .background(
                                    GeometryReader { bottomGeo in
                                        let dist = bottomGeo.frame(in: .named("MudLogScrollSpace")).maxY - outerGeo.size.height
                                        Color.clear.preference(key: LogNearBottomPreferenceKey.self, value: dist <= 40)
                                    }
                                )
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                    }
                    .coordinateSpace(name: "MudLogScrollSpace")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onPreferenceChange(LogNearBottomPreferenceKey.self) { nearBottom in
                        isLogNearBottom = nearBottom
                        if nearBottom && store.pausedUnreadLogCount > 0 {
                            store.pausedUnreadLogCount = 0
                        }
                    }
                    .onAppear {
                        if store.autoScrollLog {
                            scrollToBottomNow(proxy: proxy, animated: false, requireAutoEnabled: true)
                        }
                    }
                    .onChange(of: store.logScrollRevision) { _, _ in
                        guard store.autoScrollLog else { return }
                        scrollToBottomNow(proxy: proxy, animated: false, requireAutoEnabled: true)
                    }
                    .onChange(of: store.autoScrollLog) { _, isEnabled in
                        if isEnabled {
                            scrollToBottomNow(proxy: proxy, animated: true, requireAutoEnabled: true)
                        }
                    }
                    .onChange(of: Int(outerGeo.size.height)) { _, _ in
                        guard store.autoScrollLog else { return }
                        scrollToBottomNow(proxy: proxy, animated: false, requireAutoEnabled: true)
                    }

                    let shouldShowJumpLatest = !store.logLines.isEmpty && (!isLogNearBottom || store.pausedUnreadLogCount > 0)
                    if shouldShowJumpLatest {
                        Button {
                            WuxiaHaptics.lightTap()
                            store.pausedUnreadLogCount = 0
                            scrollToBottomNow(proxy: proxy, animated: true, requireAutoEnabled: false)
                        } label: {
                            let badge = store.pausedUnreadLogCount > 0 ? " (\(min(999, store.pausedUnreadLogCount)))" : ""
                            Label("最新\(badge)", systemImage: "arrow.down.to.line")
                                .font(WuxiaTheme.captionFont.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 34)
                                .background(WuxiaTheme.cinnabarRed, in: Capsule())
                                .shadow(radius: 4)
                        }
                        .buttonStyle(.plain)
                        .padding(10)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    VStack(alignment: .trailing, spacing: 6.5) {
                        if store.isAdmin {
                            Button {
                                WuxiaHaptics.lightTap()
                                store.isShowingGMPanel = true
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "crown.fill")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("GM")
                                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                                }
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                                .padding(.horizontal, 10)
                                .frame(height: 28)
                                .background(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(WuxiaTheme.cardBackground.opacity(0.94))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.7), lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                                .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("打开 GM 管理控制台")
                        }

                        Button {
                            WuxiaHaptics.lightTap()
                            store.shenxingNotice = nil
                            store.isShowingShenxingSheet = true
                            store.sendCommand("shenxing", fromAutomation: true)
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "wind")
                                    .font(.system(size: 10.5, weight: .bold))
                                Text("神行")
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                            }
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(WuxiaTheme.cardBackground.opacity(0.94))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(WuxiaTheme.jadeGreen.opacity(0.75), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("打开神行快速移动")

                        Button {
                            WuxiaHaptics.lightTap()
                            if store.selectedTab == .social {
                                store.selectedTab = .jianghu
                            } else {
                                store.selectedTab = .social
                                store.sendCommand("relation", fromAutomation: true)
                                store.sendCommand("team", fromAutomation: true)
                                store.sendCommand("party load", fromAutomation: true)
                            }
                        } label: {
                            let isSocialActive = store.selectedTab == .social
                            HStack(spacing: 3) {
                                Image(systemName: "person.2.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                                Text("社交")
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                            }
                            .foregroundStyle(isSocialActive ? Color.white : WuxiaTheme.qiAzure)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(isSocialActive ? WuxiaTheme.qiAzure : WuxiaTheme.cardBackground.opacity(0.94))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(WuxiaTheme.qiAzure.opacity(0.75), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("打开江湖人脉社交")

                        Button {
                            WuxiaHaptics.lightTap()
                            if store.selectedTab == .rank {
                                store.selectedTab = .jianghu
                            } else {
                                store.selectedTab = .rank
                                store.sendCommand("stats score", fromAutomation: true)
                            }
                        } label: {
                            let isRankActive = store.selectedTab == .rank
                            HStack(spacing: 3) {
                                Image(systemName: "trophy.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                                Text("榜单")
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                            }
                            .foregroundStyle(isRankActive ? Color.white : WuxiaTheme.cinnabarRed)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(isRankActive ? WuxiaTheme.cinnabarRed : WuxiaTheme.cardBackground.opacity(0.94))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(WuxiaTheme.cinnabarRed.opacity(0.75), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("打开江湖风云榜单")

                        Button {
                            WuxiaHaptics.lightTap()
                            if store.selectedTab == .guide {
                                store.selectedTab = .jianghu
                            } else {
                                store.selectedTab = .guide
                                let ver = store.serverGuideBook?.version ?? ""
                                store.sendCommand(ver.isEmpty ? "help sync" : "help sync \(ver)", fromAutomation: true)
                            }
                        } label: {
                            let isGuideActive = store.selectedTab == .guide
                            let guideTint = WuxiaTheme.mudColor("HIZ")
                            HStack(spacing: 3) {
                                Image(systemName: "text.book.closed.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                                Text("帮助")
                                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                            }
                            .foregroundStyle(isGuideActive ? Color.white : guideTint)
                            .padding(.horizontal, 10)
                            .frame(height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(isGuideActive ? guideTint : WuxiaTheme.cardBackground.opacity(0.94))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(guideTint.opacity(0.75), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("打开江湖宝典玩法攻略")

                        // 服务端 `ui_hud` 动态下发的扩展悬浮按钮（无额外下发时零占位，保持原有按钮坐标与尺寸100%不变）
                        ForEach(store.hudExtraRailButtons) { hudBtn in
                            let btnTint = WuxiaTheme.mudColor(hudBtn.colorTag)
                            let isModalActive = store.activeSduiModal?.id == hudBtn.id
                            Button {
                                WuxiaHaptics.lightTap()
                                if isModalActive {
                                    store.dismissActiveSduiModal()
                                } else {
                                    store.sendCommand(hudBtn.cmd)
                                }
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    HStack(spacing: 3) {
                                        Image(systemName: hudBtn.icon)
                                            .font(.system(size: 10.5, weight: .bold))
                                        Text(hudBtn.label)
                                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                                    }
                                    .foregroundStyle(isModalActive ? Color.white : btnTint)
                                    .padding(.horizontal, 10)
                                    .frame(height: 28)
                                    .background(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(isModalActive ? btnTint : WuxiaTheme.cardBackground.opacity(0.94))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(btnTint.opacity(0.75), lineWidth: 1)
                                    )
                                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                                    .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                                    if hudBtn.badge > 0 {
                                        Circle()
                                            .fill(WuxiaTheme.cinnabarRed)
                                            .frame(width: 7, height: 7)
                                            .offset(x: 2, y: -2)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 10)
                    .padding(.trailing, 12)
                }
                .overlay(alignment: .bottomLeading) {
                    if shouldDisplayBuffFloatingCard {
                        buffFloatingCard
                            .offset(
                                x: buffFloatSavedOffset.width + buffFloatLiveDrag.width,
                                y: buffFloatSavedOffset.height + buffFloatLiveDrag.height
                            )
                            .padding(.leading, 10)
                            .padding(.bottom, 8)
                            .transition(.scale(scale: 0.94, anchor: .bottomLeading).combined(with: .opacity))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var activeEnemyBuffEntities: [MudRoomEntity] {
        store.roomEntities.filter { $0.id != store.playerId && !$0.isGroundObject && !$0.buffs.isEmpty }
    }

    private var shouldDisplayBuffFloatingCard: Bool {
        let hasAnyBuff = !store.playerBuffs.isEmpty || !activeEnemyBuffEntities.isEmpty
        if store.isShowingBuffFloat {
            return true
        }
        return store.autoShowBuffFloat && hasAnyBuff
    }

    /// 可自由拖拽的小型「状态详情悬浮窗」（实时倒计时 + 具体数值效果 + 自动常驻钉选）
    private var buffFloatingCard: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { timeline in
            let now = timeline.date
            let totalCount = store.playerBuffs.count + activeEnemyBuffEntities.reduce(0) { $0 + $1.buffs.count }

            VStack(alignment: .leading, spacing: 0) {
                // 紧凑悬浮窗标题栏（按住标题栏可自由拖拽位置、可切换自动常驻、可一键关闭）
                HStack(spacing: 6) {
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)

                    Text("状态浮窗\(totalCount > 0 ? " (\(totalCount))" : "")")
                        .font(.system(size: 12, weight: .bold, design: .serif))
                        .foregroundStyle(WuxiaTheme.bronzeGold)

                    Spacer(minLength: 4)

                    Button {
                        WuxiaHaptics.lightTap()
                        store.autoShowBuffFloat.toggle()
                        if store.autoShowBuffFloat {
                            store.requestBuffDetailsSync(for: store.playerId)
                        }
                    } label: {
                        HStack(spacing: 2) {
                            Image(systemName: store.autoShowBuffFloat ? "pin.fill" : "pin")
                                .font(.system(size: 9.5, weight: .bold))
                            Text("自动")
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .foregroundStyle(store.autoShowBuffFloat ? .white : WuxiaTheme.secondaryInk)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            store.autoShowBuffFloat ? WuxiaTheme.bronzeGold : WuxiaTheme.elevatedSlotBackground,
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        WuxiaHaptics.lightTap()
                        withAnimation(.easeOut(duration: 0.15)) {
                            store.isShowingBuffFloat = false
                            store.focusedBuffKey = nil
                            if store.autoShowBuffFloat {
                                store.autoShowBuffFloat = false
                            }
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(WuxiaTheme.elevatedSlotBackground.opacity(0.85))
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 5, coordinateSpace: .global)
                        .onChanged { val in
                            buffFloatLiveDrag = val.translation
                        }
                        .onEnded { val in
                            buffFloatSavedOffset.width += val.translation.width
                            buffFloatSavedOffset.height += val.translation.height
                            buffFloatLiveDrag = .zero
                        }
                )

                Divider()

                if store.playerBuffs.isEmpty && activeEnemyBuffEntities.isEmpty {
                    Text("当前暂无生效中的增益或负面状态\n（点亮右上「自动」可在触发状态时自动浮出）")
                        .font(.system(size: 11))
                        .foregroundStyle(WuxiaTheme.mutedInk)
                        .lineSpacing(2)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 7) {
                            ForEach(store.playerBuffs) { buff in
                                floatingBuffItemRow(
                                    buff: buff,
                                    ownerId: store.playerId,
                                    ownerTag: nil,
                                    now: now
                                )
                            }

                            ForEach(activeEnemyBuffEntities) { enemy in
                                let pureName = compactEntityDisplayName(for: enemy, isSelf: false)
                                ForEach(enemy.buffs) { buff in
                                    floatingBuffItemRow(
                                        buff: buff,
                                        ownerId: enemy.id,
                                        ownerTag: pureName,
                                        now: now
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                    }
                    .frame(maxHeight: 168)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(width: 252)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(WuxiaTheme.cardBackground.opacity(0.96))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.55), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.42), radius: 8, y: 3)
        }
    }

    private func floatingBuffItemRow(
        buff: MudActiveBuff,
        ownerId: String,
        ownerTag: String?,
        now: Date
    ) -> some View {
        let tint = buff.isDownside ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen
        let isFocused = store.focusedBuffKey == "\(ownerId)|\(buff.sid)"
        let remSec = buff.remainingSeconds(at: now)
        let ratio = buff.remainingProgress(at: now)

        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(buff.isDownside ? "减" : "增")
                    .font(.system(size: 9.5, weight: .heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(tint, in: RoundedRectangle(cornerRadius: 3.5))

                if let ownerTag, !ownerTag.isEmpty {
                    Text("\(ownerTag)·")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                        .lineLimit(1)
                }

                Text("\(buff.name)\(buff.count > 1 ? "×\(buff.count)" : "")")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(tint)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let remSec {
                    Text(remSec >= 10 ? "\(Int(remSec.rounded()))s" : String(format: "%.1fs", remSec))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(remSec <= 3.0 ? WuxiaTheme.cinnabarRed : WuxiaTheme.primaryInk)
                } else {
                    Text("持续")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                }
            }

            if remSec != nil {
                GeometryReader { barGeo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(WuxiaTheme.elevatedSlotBackground)
                        Capsule()
                            .fill(tint.opacity(0.75))
                            .frame(width: max(2, barGeo.size.width * ratio))
                    }
                }
                .frame(height: 2.5)
            }

            let descText = buff.effectDesc.isEmpty ? "正在读取状态效果…" : MudRichText.stripAllTags(buff.effectDesc)
            Text(descText)
                .font(.system(size: 11))
                .foregroundStyle(WuxiaTheme.secondaryInk)
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isFocused ? tint.opacity(0.13) : WuxiaTheme.elevatedSlotBackground.opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isFocused ? tint.opacity(0.65) : WuxiaTheme.hairlineBorder, lineWidth: isFocused ? 1 : 0.6)
        )
    }

    private func scrollToBottomNow(proxy: ScrollViewProxy, animated: Bool, requireAutoEnabled: Bool) {
        if animated {
            DispatchQueue.main.async {
                if requireAutoEnabled && !store.autoScrollLog { return }
                performScroll(proxy: proxy, animated: true)
            }
        } else {
            performScroll(proxy: proxy, animated: false)
            DispatchQueue.main.async {
                if requireAutoEnabled && !store.autoScrollLog { return }
                performScroll(proxy: proxy, animated: false)
            }
        }
    }

    private func performScroll(proxy: ScrollViewProxy, animated: Bool) {
        if animated {
            withAnimation(.easeOut(duration: 0.18)) {
                proxy.scrollTo("__BOTTOM__", anchor: .bottom)
            }
        } else {
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                proxy.scrollTo("__BOTTOM__", anchor: .bottom)
            }
        }
    }

    // MARK: - 7. 底部紧凑单行绝招栏、气血内力槽与手动指令框

    private var bottomThumbCombatDock: some View {
        VStack(spacing: 4) {
            Divider()

            // 激活 Buff / Debuff 状态条（实时倒计时胶囊，点击唤出紧凑状态悬浮小窗，不刷屏战报）
            if !store.playerBuffs.isEmpty || !activeEnemyBuffEntities.isEmpty {
                TimelineView(.periodic(from: .now, by: 0.2)) { timeline in
                    let now = timeline.date
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(store.playerBuffs) { buff in
                                let tint = buff.isDownside ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen
                                let remSec = buff.remainingSeconds(at: now)
                                let ratio = buff.remainingProgress(at: now)
                                let isFocused = store.isShowingBuffFloat && store.focusedBuffKey == "\(store.playerId)|\(buff.sid)"

                                Button {
                                    WuxiaHaptics.lightTap()
                                    withAnimation(.easeOut(duration: 0.16)) {
                                        store.inspectBuff(sid: buff.sid, ownerId: store.playerId)
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("\(buff.name)\(buff.count > 1 ? "×\(buff.count)" : "")")
                                            .font(.caption2.weight(.bold))
                                        if let remSec {
                                            Text("\(Int(ceil(remSec)))s")
                                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                                .opacity(0.9)
                                        }
                                    }
                                    .foregroundStyle(tint)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(
                                        GeometryReader { pillGeo in
                                            ZStack(alignment: .leading) {
                                                Capsule()
                                                    .fill(tint.opacity(0.11))
                                                Capsule()
                                                    .fill(tint.opacity(0.22))
                                                    .frame(width: max(0, pillGeo.size.width * ratio))
                                            }
                                            .clipShape(Capsule())
                                        }
                                    )
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(tint.opacity(isFocused ? 0.9 : 0.45), lineWidth: isFocused ? 1.3 : 0.8)
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            ForEach(activeEnemyBuffEntities) { enemy in
                                let eName = compactEntityDisplayName(for: enemy, isSelf: false)
                                ForEach(enemy.buffs) { buff in
                                    let tint = buff.isDownside ? WuxiaTheme.cinnabarRed : WuxiaTheme.bronzeGold
                                    let remSec = buff.remainingSeconds(at: now)
                                    Button {
                                        WuxiaHaptics.lightTap()
                                        withAnimation(.easeOut(duration: 0.16)) {
                                            store.inspectBuff(sid: buff.sid, ownerId: enemy.id)
                                        }
                                    } label: {
                                        HStack(spacing: 3) {
                                            Text("\(eName)·\(buff.name)\(buff.count > 1 ? "×\(buff.count)" : "")")
                                                .font(.system(size: 10.5, weight: .semibold))
                                            if let remSec {
                                                Text("\(Int(ceil(remSec)))s")
                                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            }
                                        }
                                        .foregroundStyle(tint)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3.5)
                                        .background(tint.opacity(0.12), in: Capsule())
                                        .overlay(Capsule().strokeBorder(tint.opacity(0.45), lineWidth: 0.8))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            // 常驻紧凑日常与场景动作栏（还原原版 def_actions：打坐 / 疗伤 / 挖矿 / 观察 / 战时逃跑 / 修炼收功，绝不被绝招挤没）
            everydayActionStrip

            // 100ms 刷新率的紧凑单行绝招与快捷丹药冷却栏
            if !store.combatSkillSlots.isEmpty || !store.quickItemSlots.isEmpty {
                TimelineView(.periodic(from: .now, by: 0.1)) { timeline in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(store.combatSkillSlots) { slot in
                                CircularCooldownSkillButton(
                                    title: slot.plainName,
                                    remainingSeconds: slot.remainingSeconds(at: timeline.date),
                                    totalSeconds: slot.totalSeconds,
                                    isItem: false
                                ) {
                                    store.sendCommand("perform \(slot.id)")
                                }
                            }

                            ForEach(store.quickItemSlots) { itemSlot in
                                CircularCooldownSkillButton(
                                    title: itemSlot.plainName,
                                    remainingSeconds: itemSlot.remainingSeconds(at: timeline.date),
                                    totalSeconds: itemSlot.totalSeconds,
                                    isItem: true
                                ) {
                                    store.sendCommand("use \(itemSlot.id)")
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            // 潜能 · 经验 · 银两 实时单行状态条（点击可立即刷新）
            Button {
                WuxiaHaptics.lightTap()
                store.sendCommand("score", fromAutomation: true)
                store.sendCommand("pack", fromAutomation: true)
            } label: {
                HStack(spacing: 10) {
                    HStack(spacing: 3) {
                        Text("潜能")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Text("\(store.myScore.pot)")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                    }

                    Text("·")
                        .font(.caption2)
                        .foregroundStyle(WuxiaTheme.mutedInk)

                    HStack(spacing: 3) {
                        Text("经验")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                        Text("\(store.myScore.exp)")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                    }

                    Spacer(minLength: 4)

                    Text(MudCurrencyFormatter.formatCopper(store.copperMoney))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .frame(height: 18)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // 气血 / 内力实时双槽 + 命令行开关按钮
            HStack(spacing: 10) {
                VitalsDualBar(
                    hp: store.playerHp,
                    maxHp: store.playerMaxHp,
                    mp: store.playerMp,
                    maxMp: store.playerMaxMp
                )

                Button {
                    WuxiaHaptics.lightTap()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        store.isShowingCommandInput.toggle()
                    }
                } label: {
                    Image(systemName: store.isShowingCommandInput ? "keyboard.chevron.compact.down" : "terminal")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.primaryInk)
                        .frame(width: 34, height: 26)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("手动输入 MUD 指令")
            }
            .padding(.horizontal, 12)

            if store.isShowingCommandInput {
                HStack(spacing: 8) {
                    TextField("输入原始指令（如 look / dazuo / gm help）", text: $rawCommandDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.send)
                        .onSubmit { submitRawCommand() }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 42)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))

                    WuxiaActionChip("发送", style: .primary) {
                        submitRawCommand()
                    }
                }
                .padding(.horizontal, 12)
            }
        }
        .padding(.bottom, 4)
        .background(WuxiaTheme.cardBackground)
    }

    private var everydayActionStrip: some View {
        let isDamaged = store.playerHp < store.playerMaxHp
        let actTitle = store.activityState?.title ?? ""
        let isMeditating = actTitle.contains("打坐")
        let isHealing = actTitle.contains("疗伤")
        let builtinCmds: Set<String> = ["dazuo", "liaoshang", "wakuang", "look", "escape", "state stop", "state info"]

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                if store.inCombat {
                    compactQuickPill("逃跑", icon: "figure.run", tint: .white, fill: WuxiaTheme.cinnabarRed, border: WuxiaTheme.cinnabarRed) {
                        store.sendCommand("escape")
                    }
                }

                if let act = store.activityState {
                    if !act.noStop {
                        compactQuickPill("收功", icon: "stop.circle.fill", tint: .white, fill: WuxiaTheme.cinnabarRed, border: WuxiaTheme.cinnabarRed) {
                            store.sendCommand("state stop")
                        }
                    }
                    compactQuickPill("进度", icon: "clock", tint: WuxiaTheme.bronzeGold, fill: WuxiaTheme.bronzeGold.opacity(0.14), border: WuxiaTheme.bronzeGold.opacity(0.5)) {
                        store.sendCommand("state info")
                    }
                }

                compactQuickPill(
                    isMeditating ? "打坐中" : "打坐",
                    icon: "sparkles",
                    tint: isMeditating ? .white : WuxiaTheme.primaryInk,
                    fill: isMeditating ? WuxiaTheme.qiAzure : WuxiaTheme.elevatedSlotBackground,
                    border: isMeditating ? WuxiaTheme.qiAzure : WuxiaTheme.hairlineBorder
                ) {
                    store.sendCommand(isMeditating ? "state info" : "dazuo")
                }

                compactQuickPill(
                    isHealing ? "疗伤中" : "疗伤",
                    icon: "cross.case.fill",
                    tint: isHealing ? .white : (isDamaged ? WuxiaTheme.jadeGreen : WuxiaTheme.primaryInk),
                    fill: isHealing ? WuxiaTheme.jadeGreen : (isDamaged ? WuxiaTheme.jadeGreen.opacity(0.14) : WuxiaTheme.elevatedSlotBackground),
                    border: isHealing ? WuxiaTheme.jadeGreen : (isDamaged ? WuxiaTheme.jadeGreen.opacity(0.6) : WuxiaTheme.hairlineBorder)
                ) {
                    store.sendCommand(isHealing ? "state info" : "liaoshang")
                }

                compactQuickPill("挖矿", icon: "hammer.fill", tint: WuxiaTheme.primaryInk, fill: WuxiaTheme.elevatedSlotBackground, border: WuxiaTheme.hairlineBorder) {
                    store.sendCommand("wakuang")
                }

                compactQuickPill("观察", icon: "eye", tint: WuxiaTheme.primaryInk, fill: WuxiaTheme.elevatedSlotBackground, border: WuxiaTheme.hairlineBorder) {
                    store.sendCommand("look")
                }

                // 同步透出当前房间专属动作（如药林「采药」、岸边「钓鱼」、秘境交互等）
                ForEach(store.roomCommands.filter { !builtinCmds.contains($0.cmd) }) { cmd in
                    compactQuickPill(cmd.name, icon: "hand.tap", tint: WuxiaTheme.bronzeGold, fill: WuxiaTheme.bronzeGold.opacity(0.14), border: WuxiaTheme.bronzeGold.opacity(0.5)) {
                        store.sendCommand(cmd.cmd)
                    }
                }

                // 其他非 use 类快捷指令
                ForEach(store.generalActions.filter { !builtinCmds.contains($0.cmd) }) { act in
                    compactQuickPill(act.name, icon: "bolt.fill", tint: WuxiaTheme.primaryInk, fill: WuxiaTheme.elevatedSlotBackground, border: WuxiaTheme.hairlineBorder) {
                        store.sendCommand(act.cmd)
                    }
                }

                // 服务端 `ui_hud.action_pills` 动态注入的日常/活动胶囊动作（无下发时零占位）
                ForEach(store.hudActionPills) { pill in
                    let pillTint = WuxiaTheme.mudColor(pill.colorTag)
                    compactQuickPill(pill.label, icon: pill.icon, tint: pillTint, fill: pillTint.opacity(0.14), border: pillTint.opacity(0.55)) {
                        store.sendCommand(pill.cmd)
                    }
                }
            }
            .padding(.horizontal, 12)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func compactQuickPill(
        _ title: String,
        icon: String,
        tint: Color,
        fill: Color,
        border: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            WuxiaHaptics.lightTap()
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .frame(minHeight: 28, maxHeight: 28)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(border, lineWidth: 0.9)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func submitRawCommand() {
        let cmd = rawCommandDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cmd.isEmpty else { return }
        store.sendCommand(cmd)
        rawCommandDraft = ""
    }
}

private struct LogNearBottomPreferenceKey: PreferenceKey {
    static var defaultValue: Bool = true
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue()
    }
}

private struct EquatableMudLogRow: View, Equatable {
    let line: MudLogLine
    let onSendCommand: (String) -> Void

    static func == (lhs: EquatableMudLogRow, rhs: EquatableMudLogRow) -> Bool {
        lhs.line == rhs.line
    }

    var body: some View {
        if let divider = line.parsed.dividerTitle {
            HStack(spacing: 8) {
                Rectangle().fill(WuxiaTheme.bronzeGold.opacity(0.35)).frame(height: 1)
                Text(divider)
                    .font(WuxiaTheme.captionFont.weight(.bold))
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                Rectangle().fill(WuxiaTheme.bronzeGold.opacity(0.35)).frame(height: 1)
            }
            .padding(.vertical, 3)
        } else {
            let hl = line.parsed.combatHighlight
            let isStatusRow = (hl?.kind == .statusParenthesis)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 6) {
                    if let accent = rowAccentColor(for: hl) {
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(accent)
                            .frame(width: isHeavyHighlight(hl) ? 3.0 : 2.5)
                            .padding(.vertical, 1)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(line.parsed.attributed)
                            .font(isStatusRow ? .system(size: 12.0) : WuxiaTheme.logBodyFont)
                            .lineSpacing(isStatusRow ? 1 : 2)
                            .opacity(isStatusRow ? 0.80 : 1.0)
                            .textSelection(.enabled)

                        if line.repeatCount > 1 {
                            Text("×\(line.repeatCount)")
                                .font(.system(.caption2, design: .monospaced, weight: .bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(WuxiaTheme.bronzeGold.opacity(0.14), in: Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let hl {
                        trailingCombatBadge(for: hl)
                    }
                }
                .padding(.horizontal, rowAccentColor(for: hl) != nil ? 7 : 0)
                .padding(.vertical, rowAccentColor(for: hl) != nil ? 3.5 : 0)
                .background {
                    if let bg = rowBackgroundTint(for: hl) {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(bg)
                    }
                }

                if !line.parsed.inlineCommands.isEmpty || !line.attachedCommands.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(line.parsed.inlineCommands) { ic in
                                WuxiaActionChip(ic.label, style: .gold) {
                                    onSendCommand(ic.command)
                                }
                            }
                            ForEach(line.attachedCommands) { btn in
                                WuxiaActionChip(btn.name, style: .primary) {
                                    onSendCommand(btn.cmd)
                                }
                            }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func isHeavyHighlight(_ hl: MudCombatHighlight?) -> Bool {
        guard let hl else { return false }
        switch hl.kind {
        case .criticalDamage, .specialDamage:
            return true
        default:
            return false
        }
    }

    private func rowAccentColor(for hl: MudCombatHighlight?) -> Color? {
        guard let hl else { return nil }
        switch hl.kind {
        case .criticalDamage:
            return WuxiaTheme.cinnabarRed
        case let .specialDamage(_, _, incoming):
            return incoming ? WuxiaTheme.cinnabarRed : WuxiaTheme.mudColor("HIO")
        case let .normalDamage(_, incoming):
            return incoming ? WuxiaTheme.cinnabarRed.opacity(0.9) : WuxiaTheme.bronzeGold
        case .defeatOrReward:
            return WuxiaTheme.jadeGreen
        case .dodgeOrParry, .statusParenthesis:
            return nil
        }
    }

    private func rowBackgroundTint(for hl: MudCombatHighlight?) -> Color? {
        guard let hl else { return nil }
        switch hl.kind {
        case .criticalDamage:
            return WuxiaTheme.cinnabarRed.opacity(0.12)
        case let .specialDamage(_, _, incoming):
            return incoming ? WuxiaTheme.cinnabarRed.opacity(0.11) : WuxiaTheme.mudColor("HIO").opacity(0.09)
        case let .normalDamage(_, incoming):
            return incoming ? WuxiaTheme.cinnabarRed.opacity(0.09) : WuxiaTheme.bronzeGold.opacity(0.06)
        case .defeatOrReward:
            return WuxiaTheme.jadeGreen.opacity(0.08)
        case .dodgeOrParry, .statusParenthesis:
            return nil
        }
    }

    @ViewBuilder
    private func trailingCombatBadge(for hl: MudCombatHighlight) -> some View {
        switch hl.kind {
        case let .criticalDamage(amount, incoming):
            Text("\(incoming ? "受暴" : "暴击") -\(amount)")
                .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                .foregroundStyle(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(WuxiaTheme.cinnabarRed, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.75), lineWidth: 0.9)
                )

        case let .specialDamage(label, amount, incoming):
            let tint = incoming ? WuxiaTheme.cinnabarRed : WuxiaTheme.mudColor("HIO")
            Text("\(incoming ? "受\(label)" : label) -\(amount)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(incoming ? .white : tint)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 1.5)
                .background(
                    incoming ? WuxiaTheme.cinnabarRed : tint.opacity(0.16),
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(tint.opacity(0.65), lineWidth: 0.8)
                )

        case let .normalDamage(amount, incoming):
            if incoming {
                Text("受创 -\(amount)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 1.5)
                    .background(WuxiaTheme.cinnabarRed.opacity(0.15), in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(WuxiaTheme.cinnabarRed.opacity(0.55), lineWidth: 0.8)
                    )
            } else {
                Text("-\(amount)")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 1.5)
                    .background(WuxiaTheme.bronzeGold.opacity(0.14), in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.45), lineWidth: 0.8)
                    )
            }

        case let .dodgeOrParry(label):
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(WuxiaTheme.qiAzure.opacity(0.9))
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(WuxiaTheme.qiAzure.opacity(0.11), in: Capsule())

        case .defeatOrReward, .statusParenthesis:
            EmptyView()
        }
    }
}
