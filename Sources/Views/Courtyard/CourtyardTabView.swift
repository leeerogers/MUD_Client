import SwiftUI

// MARK: - 1. 「副本」独立一级分页（历练副本挑战 | 禁地副本，`dialog: "jh"`）

struct JhFastTravelTabView: View {
    @Bindable var store: MudGameStore

    private var currentItems: [String] {
        switch store.activeJhCategory {
        case "ar": return store.jhAreas
        default: return store.jhDungeons
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("副本分类", selection: $store.activeJhCategory) {
                Text("历练副本").tag("fb")
                Text("禁地副本").tag("ar")
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(WuxiaTheme.cardBackground)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let detail = store.jhSelectedDetail, detail.category == store.activeJhCategory {
                        WuxiaCard(padding: 12) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(detail.title)
                                        .font(WuxiaTheme.titleSerifFont)
                                    Spacer()
                                    if let sp = detail.staminaCost {
                                        Text("精力消耗：\(sp)")
                                            .font(WuxiaTheme.captionFont)
                                            .foregroundStyle(WuxiaTheme.bronzeGold)
                                    }
                                }
                                Text(MudRichText.parse(detail.rawDesc).attributed)
                                    .font(WuxiaTheme.logBodyFont)
                                if !detail.rawReward.isEmpty {
                                    Text(MudRichText.parse(detail.rawReward).attributed)
                                        .font(WuxiaTheme.captionFont)
                                }
                                ForEach(Array(detail.statusLines.enumerated()), id: \.offset) { sIdx, line in
                                    HStack {
                                        Text(line)
                                            .font(.caption2)
                                            .foregroundStyle(WuxiaTheme.secondaryInk)
                                        Spacer()
                                        if store.activeJhCategory == "fb" {
                                            let realDiffIdx = sIdx < detail.statusDiffIndices.count ? detail.statusDiffIndices[sIdx] : sIdx
                                            Button("首通名录") {
                                                store.sendCommand("cr2 \(detail.index) \(realDiffIdx)")
                                                store.selectedTab = .jianghu
                                            }
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(WuxiaTheme.bronzeGold)
                                        }
                                    }
                                }

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        if store.activeJhCategory == "fb" && !detail.diffs.isEmpty {
                                            let diffLabels = ["普通历练", "困难挑战", "组队模式"]
                                            ForEach(0..<min(3, detail.diffs.count), id: \.self) { dIdx in
                                                if detail.diffs[dIdx] != 0 {
                                                    WuxiaActionChip(diffLabels[dIdx], style: dIdx == 2 ? .danger : .primary) {
                                                        store.sendCommand("jh fb \(detail.index) start\(dIdx + 1)")
                                                        store.selectedTab = .jianghu
                                                    }
                                                }
                                            }
                                        } else {
                                            WuxiaActionChip("进入副本", systemImage: "shield.lefthalf.filled", style: .primary) {
                                                store.sendCommand("jh \(store.activeJhCategory) \(detail.index) start")
                                                store.selectedTab = .jianghu
                                            }
                                        }
                                        ForEach(detail.actions) { act in
                                            WuxiaActionChip(act.name, style: .gold) {
                                                store.sendCommand(act.cmd)
                                                store.selectedTab = .jianghu
                                            }
                                        }
                                    }
                                    .padding(.vertical, 2)
                                }
                                .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    if currentItems.isEmpty {
                        Text("暂无已开放的副本名录")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 28)
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(Array(currentItems.enumerated()), id: \.offset) { idx, name in
                                let isLockedFb: Bool = {
                                    if store.activeJhCategory == "fb" {
                                        return idx > store.jhUnlockChapter
                                    } else if store.activeJhCategory == "ar" {
                                        return (store.jhUnlockAreasBitmask & (1 << idx)) == 0
                                    }
                                    return false
                                }()
                                WuxiaActionChip(
                                    name,
                                    systemImage: isLockedFb ? "lock.fill" : nil,
                                    style: .secondary
                                ) {
                                    store.jhSelectedDetail = MudJhDetail(
                                        category: store.activeJhCategory, index: idx, title: name, rawDesc: "正在读取副本情报…", rawReward: "", staminaCost: nil, diffs: [], actions: [], statusLines: []
                                    )
                                    store.sendCommand("jh \(store.activeJhCategory) \(idx)")
                                }
                            }
                        }
                    }
                }
                .padding(14)
            }
        }
        .background(WuxiaTheme.canvasBackground)
        .onAppear {
            if store.jhSelectedDetail?.category == "fam" {
                store.jhSelectedDetail = nil
            }
        }
    }
}

// MARK: - 2. 「历练」独立一级分页（日常/主线任务 + 节日盛事福利）

struct TasksTabView: View {
    @Bindable var store: MudGameStore

    var body: some View {
        VStack(spacing: 0) {
            Picker("历练分类", selection: $store.activeTasksMode) {
                    Text("日常与主线 (\(store.tasks.count))").tag(0)
                    Text("盛事福利 (\(store.events.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: store.activeTasksMode) { _, newMode in
                    if newMode == 1 {
                        store.sendCommand("events", fromAutomation: true)
                    } else {
                        store.sendCommand("tasks", fromAutomation: true)
                    }
                }

                Divider()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 9) {
                        if store.activeTasksMode == 0 {
                            let claimableCount = store.tasks.filter { $0.state == 2 }.count
                            if claimableCount >= 2 {
                                HStack {
                                    Text("有 \(claimableCount) 项历练可领取赏赐")
                                        .font(WuxiaTheme.captionFont.weight(.semibold))
                                        .foregroundStyle(WuxiaTheme.jadeGreen)
                                    Spacer()
                                    WuxiaActionChip("一键全领", systemImage: "checkmark.circle.fill", style: .primary) {
                                        store.sendCommand("task all fin")
                                    }
                                }
                                .padding(.horizontal, 4)
                            }

                            if store.tasks.isEmpty {
                                Text("暂无历练记录，正在向衙门与师门打听…")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                    .padding(.top, 40)
                                    .frame(maxWidth: .infinity, alignment: .center)
                            } else {
                                ForEach(store.tasks) { t in
                                    let hasActiveYamenChase = store.tasks.contains(where: { $0.id == "yamen2" && $0.state == 1 })
                                    WuxiaCard(padding: 11) {
                                        VStack(alignment: .leading, spacing: 6) {
                                            HStack {
                                                Text(MudRichText.parse(t.rawTitle).attributed)
                                                    .font(WuxiaTheme.subheadlineFont)
                                                Spacer()
                                                if t.state == 2 {
                                                    WuxiaActionChip("领取赏赐", style: .primary) {
                                                        store.sendCommand("task \(t.id) fin")
                                                    }
                                                } else {
                                                    Text(t.state == 3 ? "已圆满" : "历练中")
                                                        .font(WuxiaTheme.captionFont.weight(.bold))
                                                        .foregroundStyle(t.state == 3 ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold)
                                                }
                                            }
                                            Text(MudRichText.parse(t.rawDesc).attributed)
                                                .font(WuxiaTheme.logBodyFont)

                                            if t.id == "yamen2" && t.state == 1 {
                                                HStack(spacing: 8) {
                                                    WuxiaActionChip("轻功追缉", systemImage: "paperplane.fill", style: .primary) {
                                                        store.sendCommand("goto yamen2")
                                                        store.selectedTab = .jianghu
                                                    }
                                                    WuxiaActionChip("焚签搁置", style: .secondary) {
                                                        store.sendCommand("task yamen2 giveup")
                                                    }
                                                    Spacer()
                                                }
                                                .padding(.top, 2)
                                            } else if t.id == "yamen" && !hasActiveYamenChase {
                                                HStack(spacing: 8) {
                                                    WuxiaActionChip("飞鸽领签并追缉", systemImage: "paperplane.fill", style: .gold) {
                                                        store.sendCommand("task yamen2 next_go")
                                                        store.selectedTab = .jianghu
                                                    }
                                                    WuxiaActionChip("就地领签", systemImage: "scroll.fill", style: .secondary) {
                                                        store.sendCommand("task yamen2 next")
                                                    }
                                                    Spacer()
                                                }
                                                .padding(.top, 2)
                                            } else if t.id == "sm2" && t.state == 1 {
                                                let isIdleRound = t.rawDesc.contains("尚未领受") || t.rawDesc.contains("已逾时失效")
                                                let isItemRound = t.rawDesc.contains("筹备物资")
                                                let isReadyToSubmit = t.rawDesc.contains("已备齐")
                                                let hasSmToken = store.packItems.contains(where: { $0.plainName.contains("师门令牌") })

                                                ScrollView(.horizontal, showsIndicators: false) {
                                                    HStack(spacing: 8) {
                                                        if isIdleRound {
                                                            WuxiaActionChip("飞鸽领令并前往", systemImage: "paperplane.fill", style: .gold) {
                                                                store.sendCommand("task sm2 next_go")
                                                                store.selectedTab = .jianghu
                                                            }
                                                            WuxiaActionChip("就地领令", systemImage: "scroll.fill", style: .secondary) {
                                                                store.sendCommand("task sm2 next")
                                                            }
                                                        } else if isItemRound {
                                                            if isReadyToSubmit {
                                                                WuxiaActionChip("呈交并续接", systemImage: "paperplane.fill", style: .primary) {
                                                                    store.sendCommand("task sm2 submit_next_go")
                                                                    store.selectedTab = .jianghu
                                                                }
                                                                WuxiaActionChip("仅呈交", systemImage: "checkmark.circle", style: .gold) {
                                                                    store.sendCommand("task sm2 submit")
                                                                }
                                                            } else {
                                                                WuxiaActionChip("前往采购", systemImage: "cart.fill", style: .primary) {
                                                                    store.sendCommand("goto sm2")
                                                                    store.selectedTab = .jianghu
                                                                }
                                                                WuxiaActionChip("呈交物资", systemImage: "checkmark.circle", style: .gold) {
                                                                    store.sendCommand("task sm2 submit")
                                                                }
                                                            }
                                                            if hasSmToken {
                                                                WuxiaActionChip("师门令秒完", systemImage: "bolt.fill", style: .gold) {
                                                                    store.sendCommand("task sm2 token")
                                                                }
                                                            }
                                                            WuxiaActionChip("放弃本环", style: .secondary) {
                                                                store.sendCommand("task sm2 giveup")
                                                            }
                                                        } else {
                                                            WuxiaActionChip("轻功前往", systemImage: "paperplane.fill", style: .primary) {
                                                                store.sendCommand("goto sm2")
                                                                store.selectedTab = .jianghu
                                                            }
                                                            if hasSmToken {
                                                                WuxiaActionChip("师门令秒完", systemImage: "bolt.fill", style: .gold) {
                                                                    store.sendCommand("task sm2 token")
                                                                }
                                                            }
                                                            WuxiaActionChip("放弃本环", style: .secondary) {
                                                                store.sendCommand("task sm2 giveup")
                                                            }
                                                        }
                                                    }
                                                }
                                                .padding(.top, 2)
                                            }
                                        }
                                    }
                                }
                            }
                        } else {
                            WuxiaCard(padding: 11) {
                                HStack(alignment: .center, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("六大名胜 · 天地奇遇谱")
                                            .font(WuxiaTheme.subheadlineFont.weight(.bold))
                                            .foregroundStyle(WuxiaTheme.primaryInk)
                                        Text("逢双数整点前后于峨眉金顶、思过崖、太子岩、青草坪、汉水江边、华山绝顶轮转降临，亲临观景可得铜人、十兵五行灵粹或顿悟奇遇绝学。")
                                            .font(.caption2)
                                            .foregroundStyle(WuxiaTheme.secondaryInk)
                                    }
                                    Spacer()
                                    WuxiaActionChip("奇遇名胜谱", systemImage: "sparkles", style: .secondary) {
                                        store.sendCommand("qiyu")
                                        store.selectedTab = .jianghu
                                    }
                                }
                            }

                            if store.events.isEmpty {
                                Text("当前暂无开启中的盛事活动")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                    .padding(.top, 40)
                                    .frame(maxWidth: .infinity, alignment: .center)
                            } else {
                                ForEach(store.events) { ev in
                                    WuxiaCard(padding: 11) {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(MudRichText.parse(ev.rawTitle).attributed)
                                                    .font(WuxiaTheme.subheadlineFont)
                                                Text(MudRichText.parse(ev.rawDesc).attributed)
                                                    .font(WuxiaTheme.captionFont)
                                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                            }
                                            Spacer()
                                            if !ev.buttonLabel.isEmpty {
                                                WuxiaActionChip(ev.buttonLabel, style: .gold) {
                                                    store.sendCommand("events \(ev.id)")
                                                }
                                            } else {
                                                Text("进行中")
                                                    .font(WuxiaTheme.captionFont.weight(.bold))
                                                    .foregroundStyle(WuxiaTheme.jadeGreen)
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
        .background(WuxiaTheme.canvasBackground)
        .onAppear {
            store.sendCommand("tasks", fromAutomation: true)
            store.sendCommand("events", fromAutomation: true)
        }
    }
}

// MARK: - 3. 「信箱」独立一级分页（飞鸽传书 + 附件一键全领）

struct MailTabView: View {
    @Bindable var store: MudGameStore

    private var totalUnclaimedAttachments: Int {
        store.mailSummaries.reduce(0) { $0 + $1.unclaimedCount }
    }

    var body: some View {
        ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let senderId = store.selectedMailSenderId {
                        let senderTitle = store.mailSummaries.first(where: { $0.id == senderId })?.senderName ?? "飞鸽书信"
                        let threadUnclaimed = store.selectedMailThread.filter { !$0.attachmentNames.isEmpty && !$0.isReceived }.count
                        WuxiaCard(padding: 12) {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    WuxiaActionChip("返回列表", systemImage: "chevron.left", style: .secondary) {
                                        store.selectedMailSenderId = nil
                                        store.sendCommand("message", fromAutomation: true)
                                    }
                                    Text(senderTitle)
                                        .font(WuxiaTheme.sectionSerifFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                        .lineLimit(1)
                                    Spacer()
                                    if senderId != "notice" && threadUnclaimed > 0 {
                                        WuxiaActionChip("一键全领(\(threadUnclaimed))", style: .primary) {
                                            store.sendCommand("receive \(senderId)")
                                        }
                                    }
                                }

                                if store.selectedMailThread.isEmpty {
                                    Text("正在展信查阅…")
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                        .padding(.vertical, 16)
                                } else {
                                    ForEach(store.selectedMailThread) { item in
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(item.timeText)
                                                .font(.caption2)
                                                .foregroundStyle(WuxiaTheme.mutedInk)
                                            Text(MudRichText.parse(item.rawContent).attributed)
                                                .font(WuxiaTheme.logBodyFont)
                                            if !item.attachmentNames.isEmpty {
                                                HStack {
                                                    Text("附件：\(item.attachmentNames.joined(separator: "、"))")
                                                        .font(WuxiaTheme.captionFont)
                                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                                    Spacer()
                                                    if item.isReceived {
                                                        Text("已查收")
                                                            .font(.caption2)
                                                            .foregroundStyle(WuxiaTheme.jadeGreen)
                                                    } else {
                                                        WuxiaActionChip("查收", style: .gold) {
                                                            store.sendCommand("receive \(senderId) \(item.index)")
                                                        }
                                                    }
                                                }
                                            }
                                            Divider()
                                        }
                                    }
                                }
                            }
                        }
                    } else {
                        if store.mailSummaries.isEmpty {
                            Text("飞鸽驿站暂无书信")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 48)
                        } else {
                            if store.mailSummaries.contains(where: { $0.id != "notice" }) {
                                HStack(spacing: 8) {
                                    if totalUnclaimedAttachments > 0 {
                                        WuxiaActionChip("一键全领附件(\(totalUnclaimedAttachments))", systemImage: "tray.and.arrow.down.fill", style: .primary) {
                                            store.sendCommand("receive")
                                        }
                                    }
                                    Spacer()
                                    WuxiaActionChip("清理已读/无附件", systemImage: "trash", style: .secondary) {
                                        store.sendCommand("message delete_all")
                                    }
                                }
                            }
                            ForEach(store.mailSummaries) { mail in
                                WuxiaCard(padding: 11) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 6) {
                                                Text(mail.senderName)
                                                    .font(WuxiaTheme.sectionSerifFont)
                                                if mail.unclaimedCount > 0 {
                                                    Text("待领 ×\(mail.unclaimedCount)")
                                                        .font(.system(size: 10.5, weight: .bold))
                                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                                        .padding(.horizontal, 6)
                                                        .padding(.vertical, 2)
                                                        .background(
                                                            WuxiaTheme.bronzeGold.opacity(0.16),
                                                            in: Capsule()
                                                        )
                                                }
                                                Spacer()
                                                Text(mail.timeText)
                                                    .font(.caption2)
                                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                            }
                                            Text(mail.latestContent)
                                                .font(WuxiaTheme.captionFont)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                                .lineLimit(2)
                                        }
                                        WuxiaActionChip("拆阅", style: mail.unclaimedCount > 0 ? .gold : .primary) {
                                            store.sendCommand("message \(mail.id)")
                                        }
                                        if mail.id != "notice" {
                                            Button {
                                                store.sendCommand("message delete \(mail.id)")
                                            } label: {
                                                Image(systemName: "trash")
                                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                                    .frame(width: 40, height: 38)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(14)
        }
        .background(WuxiaTheme.canvasBackground)
        .onAppear {
            store.sendCommand("message", fromAutomation: true)
            if let sid = store.selectedMailSenderId {
                store.sendCommand("message \(sid)", fromAutomation: true)
            }
        }
    }
}

// MARK: - 4. 「社交」独立一级分页（随从差遣 | 同行队伍 | 江湖帮派）

struct SocialTabView: View {
    @Bindable var store: MudGameStore
    @State private var newPartyNameDraft: String = ""

    var body: some View {
        VStack(spacing: 0) {
            Picker("社交分页", selection: $store.activeSocialSubTab) {
                    Text("随从家眷").tag(0)
                    Text("同行队伍").tag(1)
                    Text("江湖帮派").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(WuxiaTheme.cardBackground)
                .onChange(of: store.activeSocialSubTab) { _, idx in
                    switch idx {
                    case 0: store.sendCommand("relation", fromAutomation: true)
                    case 1: store.sendCommand("team", fromAutomation: true)
                    default: store.sendCommand("party load", fromAutomation: true)
                    }
                }

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        switch store.activeSocialSubTab {
                        case 0:
                            followersAndFamilyView
                        case 1:
                            teamView
                        default:
                            partyView
                        }
                    }
                    .padding(14)
                }
        }
        .background(WuxiaTheme.canvasBackground)
    }

    private var followersAndFamilyView: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let partner = store.relationPartnerLabel {
                WuxiaCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("侠侣情缘", systemImage: "heart.fill")
                                .font(WuxiaTheme.sectionSerifFont)
                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                            Spacer()
                            Text(partner)
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.primaryInk)
                        }
                        HStack(spacing: 8) {
                            WuxiaActionChip("赠 1 朵玫瑰", style: .primary) {
                                store.sendCommand("greet 1")
                                store.sendCommand("pack", fromAutomation: true)
                            }
                            WuxiaActionChip("赠 9 朵玫瑰", style: .gold) {
                                store.sendCommand("greet 9")
                                store.sendCommand("pack", fromAutomation: true)
                            }
                            Spacer()
                            WuxiaActionChip("婚约说明", style: .secondary) {
                                store.sendCommand("rel marry")
                                store.selectedTab = .jianghu
                            }
                        }
                    }
                }
            }

            if store.relationMasterName != nil || store.relationDiscipleName != nil {
                WuxiaCard(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("江湖师徒")
                                .font(WuxiaTheme.sectionSerifFont)
                            Spacer()
                            if store.relationWeeklyMasterTeamCount > 0 {
                                Text("本周师徒同行：\(store.relationWeeklyMasterTeamCount) 次")
                                    .font(.caption2)
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                            }
                        }
                        if let sf = store.relationMasterName {
                            Text("玩家师父：\(sf)")
                                .font(WuxiaTheme.subheadlineFont)
                        }
                        if let td = store.relationDiscipleName {
                            Text("门下高徒：\(td)")
                                .font(WuxiaTheme.subheadlineFont)
                        }
                        HStack(spacing: 8) {
                            if store.relationMasterName != nil {
                                WuxiaActionChip("向师父请安", style: .primary) {
                                    store.sendCommand("greet master")
                                }
                            }
                            WuxiaActionChip("出师 / 解除说明", style: .secondary) {
                                store.sendCommand("rel st")
                                store.selectedTab = .jianghu
                            }
                        }
                    }
                }
            }

            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("家眷与随从差遣")
                        .font(WuxiaTheme.sectionSerifFont)

                    if store.relationFollowers.isEmpty {
                        Text("麾下暂无随从记录")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                    } else {
                        ForEach(store.relationFollowers) { fl in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(fl.name)
                                        .font(WuxiaTheme.subheadlineFont)
                                    Spacer()
                                    Text("状态：\(fl.workTitle)")
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.bronzeGold)
                                }
                                HStack(spacing: 6) {
                                    WuxiaActionChip("采药", style: .secondary) { store.sendCommand("rel \(fl.id) caiyao") }
                                    WuxiaActionChip("钓鱼", style: .secondary) { store.sendCommand("rel \(fl.id) diaoyu") }
                                    WuxiaActionChip("挖矿", style: .secondary) { store.sendCommand("rel \(fl.id) wk") }
                                    WuxiaActionChip("召回", style: .danger) { store.sendCommand("rel \(fl.id) stop") }
                                }
                            }
                            Divider()
                        }
                    }
                }
            }
        }
    }

    private var teamView: some View {
        WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("同行队伍 (\(store.teamMembers.count))")
                        .font(WuxiaTheme.sectionSerifFont)
                    Spacer()
                    if !store.teamMembers.isEmpty {
                        WuxiaActionChip("离队", style: .danger) {
                            store.sendCommand("team out")
                        }
                    }
                }
                if store.teamMembers.isEmpty {
                    Text("当前独行江湖，可在房间点击其他侠客发起组队。")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                } else {
                    ForEach(Array(store.teamMembers.enumerated()), id: \.offset) { idx, m in
                        HStack {
                            Text(idx == 0 ? "【队长】\(m.name)" : m.name)
                                .font(WuxiaTheme.subheadlineFont)
                            Spacer()
                            WuxiaActionChip("察看", style: .secondary) {
                                store.sendCommand("look3 \(m.id)")
                                store.selectedTab = .jianghu
                            }
                        }
                    }
                }
            }
        }
    }

    private var partyView: some View {
        WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                if let pName = store.partyName {
                    HStack {
                        Text("\(pName) · \(store.partyLevel) 级帮派")
                            .font(WuxiaTheme.sectionSerifFont)
                        Spacer()
                        WuxiaActionChip("退帮", style: .danger) {
                            store.sendCommand("party out")
                        }
                    }
                    if !store.partyNotice.isEmpty {
                        Text(MudRichText.stripAllTags(store.partyNotice))
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                    ForEach(store.partyMembers) { mem in
                        HStack {
                            Circle()
                                .fill(mem.isOnline ? WuxiaTheme.jadeGreen : WuxiaTheme.mutedInk)
                                .frame(width: 8, height: 8)
                            Text(mem.name)
                                .font(WuxiaTheme.subheadlineFont)
                            Spacer()
                            Text("贡献 \(mem.contribution)")
                                .font(.caption2.monospaced())
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                    }
                } else {
                    HStack {
                        Text("江湖帮派名录")
                            .font(WuxiaTheme.sectionSerifFont)
                        Spacer()
                        WuxiaActionChip("查询全服帮派", style: .gold) {
                            store.sendCommand("party list")
                        }
                    }
                    HStack(spacing: 8) {
                        TextField("输入新帮派名号开宗立派", text: $newPartyNameDraft)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 40)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9))
                        WuxiaActionChip("建帮", style: .primary) {
                            let n = newPartyNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !n.isEmpty else { return }
                            store.sendCommand("party create2 \(n)")
                            newPartyNameDraft = ""
                        }
                    }
                    ForEach(Array(store.serverPartyList.enumerated()), id: \.offset) { _, p in
                        HStack {
                            Text("\(p.name) (\(p.count)人)")
                                .font(WuxiaTheme.subheadlineFont)
                            Spacer()
                            WuxiaActionChip("申请入帮", style: .secondary) {
                                store.sendCommand("party join \(p.name)")
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 5. 「榜单」独立一级分页（六大风云榜）

struct LeaderboardTabView: View {
    @Bindable var store: MudGameStore

    private static let sectFilters: [(key: String, label: String)] = [
        ("", "总榜"),
        ("wudang", "武当"),
        ("shaolin", "少林"),
        ("huashan", "华山"),
        ("emei", "峨眉"),
        ("xiaoyao", "逍遥"),
        ("gaibang", "丐帮"),
        ("shashou", "杀手"),
        ("none", "散修")
    ]

    private static let weaponSlotFilters: [(key: String, label: String)] = [
        ("", "武器"),
        ("cloth", "衣甲"),
        ("shoes", "靴履"),
        ("head", "头冠"),
        ("cape", "披风"),
        ("ring", "戒指"),
        ("necklace", "项链"),
        ("jewels", "饰品"),
        ("wrist", "护腕"),
        ("waist", "腰带"),
        ("throwing", "暗器")
    ]

    private var activeSubFilters: [(key: String, label: String)] {
        store.activeRankType == "weapon" ? Self.weaponSlotFilters : Self.sectFilters
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    let cats: [(String, String)] = [
                        ("score", "战力"),
                        ("top", "高手"),
                        ("weapon", "兵器谱"),
                        ("exp", "经验"),
                        ("mp", "内力"),
                        ("money", "富豪")
                    ]
                    ForEach(0..<cats.count, id: \.self) { idx in
                        let tKey = cats[idx].0
                        let title = cats[idx].1
                        WuxiaActionChip(title, style: store.activeRankType == tKey ? .primary : .secondary) {
                            let wasWeapon = store.activeRankType == "weapon"
                            let nowWeapon = tKey == "weapon"
                            store.activeRankType = tKey
                            if wasWeapon != nowWeapon {
                                store.activeRankSubFilter = ""
                            }
                            reloadLeaderboard()
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .padding(.bottom, 3)
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(WuxiaTheme.cardBackground)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(0..<activeSubFilters.count, id: \.self) { idx in
                        let f = activeSubFilters[idx]
                        Button {
                            store.activeRankSubFilter = f.key
                            reloadLeaderboard()
                        } label: {
                            Text(f.label)
                                .font(.caption2.weight(store.activeRankSubFilter == f.key ? .bold : .medium))
                                .foregroundStyle(store.activeRankSubFilter == f.key ? Color.white : WuxiaTheme.secondaryInk)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule().fill(store.activeRankSubFilter == f.key ? WuxiaTheme.bronzeGold : WuxiaTheme.elevatedSlotBackground)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 6)
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(WuxiaTheme.cardBackground)

            Divider()

            HStack {
                if !store.leaderboardSubInfo.isEmpty {
                    Text(store.leaderboardSubInfo)
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                } else {
                    Text("点击「信息」可在对应条目下方展开详情")
                        .font(.caption2)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                }
                Spacer()
                Button(store.leaderboardRuleDesc == nil ? "奖励规则" : "收起规则") {
                    if store.leaderboardRuleDesc != nil {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            store.leaderboardRuleDesc = nil
                        }
                    } else {
                        store.sendCommand("reward \(store.activeRankType) 1 inline", fromAutomation: true)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(WuxiaTheme.cinnabarRed)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)

            if let rule = store.leaderboardRuleDesc {
                Text(MudRichText.parse(rule).attributed)
                    .font(WuxiaTheme.captionFont)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 7) {
                        if store.leaderboardRows.isEmpty {
                            Text("当前分榜暂无上榜记录")
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                                .padding(.top, 36)
                        } else {
                            ForEach(store.leaderboardRows) { row in
                                let isExpanded = store.inspectedLeaderboardDesc?.rank == row.rank
                                WuxiaCard(padding: 10) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack(spacing: 8) {
                                            Text("#\(row.rank)")
                                                .font(WuxiaTheme.monoNumberFont)
                                                .foregroundStyle(row.rank <= 3 ? WuxiaTheme.cinnabarRed : WuxiaTheme.secondaryInk)
                                                .frame(width: 30, alignment: .leading)

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(MudRichText.parse(row.rawName).attributed)
                                                    .font(WuxiaTheme.subheadlineFont)
                                                    .lineLimit(1)
                                                Text(MudRichText.stripAllTags(row.rawValue))
                                                    .font(WuxiaTheme.monoNumberFont)
                                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                            }

                                            Spacer(minLength: 4)

                                            WuxiaActionChip(
                                                isExpanded ? "收起" : "信息",
                                                systemImage: isExpanded ? "chevron.up" : "info.circle",
                                                style: .secondary
                                            ) {
                                                if isExpanded {
                                                    withAnimation(.easeInOut(duration: 0.16)) {
                                                        store.inspectedLeaderboardDesc = nil
                                                    }
                                                } else {
                                                    let cmd = store.activeRankSubFilter.isEmpty
                                                        ? "stats \(store.activeRankType) \(row.rank) inline"
                                                        : "stats \(store.activeRankType) \(store.activeRankSubFilter) \(row.rank) inline"
                                                    store.sendCommand(cmd, fromAutomation: true)
                                                }
                                            }

                                            if store.activeRankType == "top" {
                                                let canChallenge = store.leaderboardMyTopRank == 0 || row.rank < store.leaderboardMyTopRank
                                                if canChallenge {
                                                    WuxiaActionChip("擂台挑战", style: .primary) {
                                                        let cmd = store.activeRankSubFilter.isEmpty
                                                            ? "biwu \(row.rank)"
                                                            : "biwu \(store.activeRankSubFilter) \(row.rank)"
                                                        store.sendCommand(cmd)
                                                        store.selectedTab = .jianghu
                                                    }
                                                }
                                            }
                                        }

                                        if let info = store.inspectedLeaderboardDesc, info.rank == row.rank {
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
                                .id(row.rank)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                }
                .onChange(of: store.inspectedLeaderboardDesc?.rank) { _, newRank in
                    guard let newRank else { return }
                    DispatchQueue.main.async {
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(newRank)
                        }
                    }
                }
            }
        }
        .background(WuxiaTheme.canvasBackground)
    }

    private func reloadLeaderboard() {
        let cmd = store.activeRankSubFilter.isEmpty ? "stats \(store.activeRankType)" : "stats \(store.activeRankType) \(store.activeRankSubFilter)"
        store.sendCommand(cmd)
    }
}

// MARK: - 6. 「设置」独立一级分页（挂机护航与账号 | 触发器与宏 | JS 脚本工坊）

struct AutomationTabView: View {
    @Bindable var store: MudGameStore

    @State private var newTriggerName: String = ""
    @State private var newTriggerPattern: String = ""
    @State private var newTriggerCmds: String = ""
    @State private var newTriggerIsRegex: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            Picker("设置分页", selection: $store.activeAutomationSubTab) {
                    Text("挂机与账号").tag(0)
                    Text("触发器与宏").tag(1)
                    Text("JS脚本").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(WuxiaTheme.cardBackground)

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        switch store.activeAutomationSubTab {
                        case 0:
                            otaVersionAndUpdateCard
                            settingsAndAccountCard
                        case 1:
                            triggersAndMacroSection
                        default:
                            jsScriptWorkshopCard
                        }
                    }
                    .padding(14)
                }
        }
        .background(WuxiaTheme.canvasBackground)
    }

    private var otaVersionAndUpdateCard: some View {
        let ota = store.otaUpdateInfo
        let hasUpdate = store.hasNewerOTAVersion
        return WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Image(systemName: hasUpdate ? "arrow.down.app.fill" : "checkmark.seal.fill")
                        .foregroundStyle(hasUpdate ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                    Text("客户端版本与热更新")
                        .font(WuxiaTheme.sectionSerifFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                    Spacer()
                    Text("当前 v\(store.clientShortVersion) (\(store.clientBuildVersion))")
                        .font(WuxiaTheme.monoNumberFont)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                }

                if store.isOTAPreparingInstall {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("已自动卸除后台静音保活锁并唤起系统安装：")
                            .font(WuxiaTheme.captionFont.weight(.bold))
                            .foregroundStyle(WuxiaTheme.jadeGreen)
                        Text("请在弹出的系统框点击「安装」，随后直接上滑回到手机桌面等待图标覆盖完成即可（无需手动划掉后台进程）。")
                            .font(.caption2)
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        HStack {
                            WuxiaActionChip("取消更新并恢复连线", systemImage: "bolt.horizontal.circle", style: .secondary) {
                                store.cancelOTAPreparationAndReconnect()
                            }
                            Spacer()
                        }
                    }
                    .padding(9)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(WuxiaTheme.jadeGreen.opacity(0.10))
                    )
                } else if ota.available {
                    HStack {
                        Text(hasUpdate
                             ? "发现新版本：v\(ota.shortVersion) (Build \(ota.buildVersion))"
                             : "线上最新：v\(ota.shortVersion) (Build \(ota.buildVersion)) · 已是最新")
                            .font(WuxiaTheme.captionFont.weight(.semibold))
                            .foregroundStyle(hasUpdate ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                        Spacer()
                        if !ota.expires.isEmpty {
                            Text("签至 \(ota.expires)")
                                .font(.caption2)
                                .foregroundStyle(WuxiaTheme.mutedInk)
                        }
                    }

                    HStack(spacing: 10) {
                        WuxiaActionChip(
                            hasUpdate ? "一键覆盖更新（自动释放后台锁）" : "重新覆盖安装",
                            systemImage: "square.and.arrow.down.fill",
                            style: hasUpdate ? .primary : .secondary
                        ) {
                            store.triggerInAppOTAUpdate()
                        }
                        WuxiaActionChip("检查更新", systemImage: "arrow.clockwise", style: .gold) {
                            store.sendCommand("ota", fromAutomation: true)
                        }
                        Spacer(minLength: 0)
                    }
                } else {
                    HStack(spacing: 10) {
                        Text("点击右侧检查服务端最新 Ad-Hoc 直装包")
                            .font(.caption2)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                        Spacer()
                        WuxiaActionChip("检查更新", systemImage: "arrow.clockwise", style: .gold) {
                            store.sendCommand("ota", fromAutomation: true)
                        }
                    }
                }
            }
        }
    }

    private var settingsAndAccountCard: some View {
        WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 12) {
                Text("挂机护航与账号管理")
                    .font(WuxiaTheme.sectionSerifFont)

                Toggle("后台常驻不断线（切后台/锁屏静音保活）", isOn: $store.keepBackgroundOnline)
                    .font(WuxiaTheme.subheadlineFont)
                    .tint(WuxiaTheme.cinnabarRed)

                Toggle("挂机屏幕常亮（防 iOS 自动锁屏断流）", isOn: $store.keepScreenAwake)
                    .font(WuxiaTheme.subheadlineFont)
                    .tint(WuxiaTheme.cinnabarRed)

                Toggle("战报信息自动滚到最新", isOn: $store.autoScrollLog)
                    .font(WuxiaTheme.subheadlineFont)
                    .tint(WuxiaTheme.cinnabarRed)

                serverSettingToggle(key: "auto_get", title: "战后自动拾取战利品")
                serverSettingToggle(key: "auto_pfm", title: "战斗自动施展绝招")
                serverSettingToggle(key: "auto_work", title: "学/练/打坐结束后自动去挖矿")
                serverSettingToggle(key: "ban_pk", title: "江湖免战牌（PK 保护）")
                serverSettingToggle(key: "off_fight", title: "拒绝他人比试切磋")
                serverSettingToggle(key: "no_team", title: "拒绝他人组队邀请")
                serverSettingToggle(key: "no_combatmsg", title: "屏蔽他人战斗刷屏信息")
                serverSettingToggle(key: "no_message", title: "精简他人与NPC房间杂讯")

                Divider()

                HStack(spacing: 10) {
                    WuxiaActionChip("保存存档", systemImage: "externaldrive.fill", style: .secondary) {
                        store.sendCommand("save")
                    }
                    Spacer()
                    WuxiaActionChip("切换账号 / 退出", systemImage: "rectangle.portrait.and.arrow.right", style: .danger) {
                        store.logoutToAuth()
                    }
                }
            }
        }
    }

    private var triggersAndMacroSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("跑图/连招宏录制")
                            .font(WuxiaTheme.sectionSerifFont)
                        Spacer()
                        Text("已录 \(store.automation.recordedMacroCommands.count) 步")
                            .font(WuxiaTheme.captionFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                    HStack(spacing: 10) {
                        WuxiaActionChip(
                            store.automation.isRecordingMacro ? "停止录制" : "开始录制",
                            systemImage: "record.circle",
                            style: store.automation.isRecordingMacro ? .danger : .primary
                        ) {
                            store.automation.toggleMacroRecording()
                        }
                        WuxiaActionChip("回放宏指令", systemImage: "play.fill", style: .gold) {
                            store.automation.replayMacro()
                        }
                    }
                }
            }

            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("日志触发器（自动响应战报）")
                        .font(WuxiaTheme.sectionSerifFont)

                    ForEach(store.automation.triggers) { rule in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(rule.name)
                                    .font(WuxiaTheme.subheadlineFont)
                                Text("匹配「\(rule.pattern)」→ \(rule.responseCommands)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { rule.isEnabled },
                                set: { store.automation.setTriggerEnabled(id: rule.id, isEnabled: $0) }
                            ))
                            .labelsHidden()
                            .tint(WuxiaTheme.cinnabarRed)

                            Button {
                                store.automation.removeTrigger(id: rule.id)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                    .frame(width: 40, height: 38)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Divider()

                    TextField("规则名称（如：残血逃跑）", text: $newTriggerName)
                        .font(WuxiaTheme.subheadlineFont)
                        .padding(.horizontal, 10).frame(minHeight: 40)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                    TextField("触发文本或正则（如：气血不足）", text: $newTriggerPattern)
                        .font(WuxiaTheme.subheadlineFont)
                        .padding(.horizontal, 10).frame(minHeight: 40)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                    TextField("响应指令，用 ; 分隔（如：go south;liaoshang）", text: $newTriggerCmds)
                        .font(WuxiaTheme.subheadlineFont)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10).frame(minHeight: 40)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                    Toggle("使用正则表达式匹配", isOn: $newTriggerIsRegex)
                        .font(WuxiaTheme.captionFont)

                    WuxiaActionChip("添加触发器规则", systemImage: "plus.circle.fill", style: .gold) {
                        guard !newTriggerPattern.isEmpty, !newTriggerCmds.isEmpty else { return }
                        store.automation.triggers.append(
                            MudTriggerRule(
                                name: newTriggerName.isEmpty ? newTriggerPattern : newTriggerName,
                                pattern: newTriggerPattern,
                                isRegex: newTriggerIsRegex,
                                responseCommands: newTriggerCmds,
                                isEnabled: true
                            )
                        )
                        newTriggerName = ""; newTriggerPattern = ""; newTriggerCmds = ""; newTriggerIsRegex = false
                    }
                }
            }
        }
    }

    private var jsScriptWorkshopCard: some View {
        WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("JavaScriptCore 挂机脚本工坊")
                        .font(WuxiaTheme.sectionSerifFont)
                    Spacer()
                    Circle()
                        .fill(store.automation.isScriptRunning ? WuxiaTheme.jadeGreen : WuxiaTheme.mutedInk)
                        .frame(width: 9, height: 9)
                }

                TextEditor(text: Binding(
                    get: { store.automation.userScriptSource },
                    set: { store.automation.userScriptSource = $0 }
                ))
                .font(.system(size: 12, design: .monospaced))
                .frame(minHeight: 170)
                .padding(6)
                .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))

                HStack(spacing: 8) {
                    if store.automation.isScriptRunning {
                        WuxiaActionChip("停止循环", systemImage: "stop.fill", style: .danger) {
                            store.automation.stopScript()
                        }
                    } else {
                        WuxiaActionChip("启动循环 (3s)", systemImage: "play.circle.fill", style: .primary) {
                            store.automation.startLoopScript(intervalSeconds: 3.0)
                        }
                    }
                    WuxiaActionChip("单次调试", systemImage: "bolt.fill", style: .gold) {
                        store.automation.runOnce()
                    }
                }

                if !store.automation.scriptLogs.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(store.automation.scriptLogs.suffix(8)), id: \.self) { line in
                            Text(line)
                                .font(.caption2.monospaced())
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    private func serverSettingToggle(key: String, title: String) -> some View {
        let isOn = Binding<Bool>(
            get: { (store.serverSettings[key] ?? "0") != "0" && !(store.serverSettings[key] ?? "").isEmpty },
            set: { newValue in
                let val = newValue ? "1" : "0"
                store.serverSettings[key] = val
                store.sendCommand("setting \(key) \(val)")
            }
        )
        return Toggle(title, isOn: isOn)
            .font(WuxiaTheme.subheadlineFont)
            .tint(WuxiaTheme.cinnabarRed)
    }
}
