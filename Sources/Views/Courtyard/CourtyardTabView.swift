import SwiftUI

/// 「门庭」总览页：历练与活动 (`tasks`/`events`) | 飞鸽信箱 (`message`) | 江湖人脉 (`team`/`party`/`relation`) | 风云榜单 (`stats`) | 机关挂机与多号设置
struct CourtyardTabView: View {
    @Bindable var store: MudGameStore

    enum SubTab: Int, CaseIterable {
        case tasks = 0
        case mail = 1
        case social = 2
        case rank = 3
        case automationAndSettings = 4

        var title: String {
            switch self {
            case .tasks: return "历练"
            case .mail: return "飞鸽"
            case .social: return "人脉"
            case .rank: return "榜单"
            case .automationAndSettings: return "机关"
            }
        }
    }

    @State private var activeSubTab: SubTab = .tasks
    @State private var rankCategoryCmd: String = "stats score"
    @State private var newPartyNameDraft: String = ""

    // 新增触发器表单
    @State private var newTriggerName: String = ""
    @State private var newTriggerPattern: String = ""
    @State private var newTriggerCmds: String = ""
    @State private var newTriggerIsRegex: Bool = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("门庭分区", selection: $activeSubTab) {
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
                    case .tasks:
                        store.sendCommand("tasks", fromAutomation: true)
                        store.sendCommand("events", fromAutomation: true)
                    case .mail:
                        store.sendCommand("message", fromAutomation: true)
                    case .social:
                        store.sendCommand("team", fromAutomation: true)
                        store.sendCommand("party load", fromAutomation: true)
                        store.sendCommand("relation", fromAutomation: true)
                    case .rank:
                        store.sendCommand(rankCategoryCmd, fromAutomation: true)
                    case .automationAndSettings:
                        break
                    }
                }

                Divider()

                switch activeSubTab {
                case .tasks:
                    tasksAndEventsView
                case .mail:
                    mailCenterView
                case .social:
                    socialHubView
                case .rank:
                    leaderboardView
                case .automationAndSettings:
                    automationAndSettingsView
                }
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("江湖门庭")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - 1. 历练任务与节日活动 (`tasks` & `events`)

    private var tasksAndEventsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("日常与主线历练")
                        .font(WuxiaTheme.sectionSerifFont)
                    Spacer()
                    WuxiaActionChip("刷新", style: .secondary) {
                        store.sendCommand("tasks")
                        store.sendCommand("events")
                    }
                }

                if store.tasks.isEmpty {
                    Text("暂无历练记录，正在向衙门与师门打听…")
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.mutedInk)
                } else {
                    ForEach(store.tasks) { t in
                        WuxiaCard(padding: 12) {
                            VStack(alignment: .leading, spacing: 8) {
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
                                    .font(WuxiaTheme.captionFont)
                            }
                        }
                    }
                }

                if !store.events.isEmpty {
                    Text("江湖盛事福利")
                        .font(WuxiaTheme.sectionSerifFont)
                        .padding(.top, 6)

                    ForEach(store.events) { ev in
                        WuxiaCard(padding: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(MudRichText.parse(ev.rawTitle).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
                                    Text(MudRichText.parse(ev.rawDesc).attributed)
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                }
                                Spacer()
                                WuxiaActionChip(ev.buttonLabel.isEmpty ? "参与" : ev.buttonLabel, style: .gold) {
                                    store.sendCommand("events \(ev.id)")
                                }
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    // MARK: - 2. 飞鸽传书与附件一键领取 (`dialog: "message"`)

    private var mailCenterView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let senderId = store.selectedMailSenderId {
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                WuxiaActionChip("返回信箱", systemImage: "chevron.left", style: .secondary) {
                                    store.selectedMailSenderId = nil
                                }
                                Spacer()
                                WuxiaActionChip("一键全领附件", style: .primary) {
                                    store.sendCommand("receive \(senderId)")
                                }
                            }

                            ForEach(store.selectedMailThread) { item in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.timeText)
                                        .font(.caption2)
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                    Text(MudRichText.parse(item.rawContent).attributed)
                                        .font(WuxiaTheme.subheadlineFont)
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
                } else {
                    if store.mailSummaries.isEmpty {
                        Text("飞鸽驿站暂无书信")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.mutedInk)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 40)
                    } else {
                        ForEach(store.mailSummaries) { mail in
                            WuxiaCard(padding: 12) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(mail.senderName)
                                                .font(WuxiaTheme.sectionSerifFont)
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
                                    WuxiaActionChip("拆阅", style: .primary) {
                                        store.unreadMailCount = max(0, store.unreadMailCount - 1)
                                        store.sendCommand("message \(mail.id)")
                                    }
                                    Button {
                                        store.sendCommand("message delete \(mail.id)")
                                        store.mailSummaries.removeAll { $0.id == mail.id }
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(WuxiaTheme.mutedInk)
                                            .frame(width: 44, height: 44)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    // MARK: - 3. 组队、帮派与家眷随从派遣 (`team` + `party` + `relation`)

    private var socialHubView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 随从采集调度 (`relation`)
                WuxiaCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("家眷与随从差遣")
                                .font(WuxiaTheme.sectionSerifFont)
                            Spacer()
                            if let partner = store.relationPartnerLabel {
                                Text(partner)
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                            }
                        }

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
                                    HStack(spacing: 8) {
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

                // 组队同行 (`team`)
                WuxiaCard {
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
                                    }
                                }
                            }
                        }
                    }
                }

                // 帮派总舵 (`party`)
                WuxiaCard {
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
                                    .frame(minHeight: 44)
                                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))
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
            .padding(14)
        }
    }

    // MARK: - 4. 江湖风云榜 (`dialog: "stats"`)

    private var leaderboardView: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    let cats: [(String, String)] = [
                        ("stats score", "战力"),
                        ("stats top", "首席"),
                        ("stats weapon", "神兵"),
                        ("stats exp", "经验"),
                        ("stats mp", "内力"),
                        ("stats money", "富豪")
                    ]
                    ForEach(0..<cats.count, id: \.self) { idx in
                        let cmd = cats[idx].0
                        let title = cats[idx].1
                        WuxiaActionChip(title, style: rankCategoryCmd == cmd ? .primary : .secondary) {
                            rankCategoryCmd = cmd
                            store.sendCommand(cmd)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
            .fixedSize(horizontal: false, vertical: true)

            if !store.leaderboardSubInfo.isEmpty {
                Text(store.leaderboardSubInfo)
                    .font(WuxiaTheme.captionFont.weight(.semibold))
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                    .padding(.bottom, 4)
            }

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(store.leaderboardRows) { row in
                        WuxiaCard(padding: 11) {
                            HStack(spacing: 12) {
                                Text("#\(row.rank)")
                                    .font(WuxiaTheme.monoNumberFont)
                                    .foregroundStyle(row.rank <= 3 ? WuxiaTheme.cinnabarRed : WuxiaTheme.secondaryInk)
                                    .frame(width: 36, alignment: .leading)

                                Text(MudRichText.parse(row.rawName).attributed)
                                    .font(WuxiaTheme.subheadlineFont)

                                Spacer()

                                Text(MudRichText.stripAllTags(row.rawValue))
                                    .font(WuxiaTheme.monoNumberFont)
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 20)
            }
        }
    }

    // MARK: - 5. 机关挂机引擎（服务端设置 + 常亮防熄屏 + 触发器 + 宏录制 + JavaScriptCore 脚本 + 切号）

    private var automationAndSettingsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 系统与防熄屏挂机选项
                WuxiaCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("挂机护航与账号管理")
                            .font(WuxiaTheme.sectionSerifFont)

                        Toggle("挂机屏幕常亮（防 iOS 自动锁屏断流）", isOn: $store.keepScreenAwake)
                            .font(WuxiaTheme.subheadlineFont)
                            .tint(WuxiaTheme.cinnabarRed)

                        serverSettingToggle(key: "auto_get", title: "战后自动拾取战利品")
                        serverSettingToggle(key: "auto_pfm", title: "战斗自动施展绝招")
                        serverSettingToggle(key: "auto_work", title: "精力恢复自动续接采集/修炼")
                        serverSettingToggle(key: "ban_pk", title: "江湖免战牌（拒绝切磋/PK）")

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

                // 宏录制与一键重放
                WuxiaCard {
                    VStack(alignment: .leading, spacing: 10) {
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

                // 原生正则/关键字触发器
                WuxiaCard {
                    VStack(alignment: .leading, spacing: 10) {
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
                                        .frame(width: 44, height: 44)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Divider()

                        TextField("规则名称（如：残血逃跑）", text: $newTriggerName)
                            .padding(.horizontal, 10).frame(minHeight: 44)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                        TextField("触发文本或正则（如：气血不足）", text: $newTriggerPattern)
                            .padding(.horizontal, 10).frame(minHeight: 44)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                        TextField("响应指令，多条用 ; 分隔（如：go south;liaoshang）", text: $newTriggerCmds)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 10).frame(minHeight: 44)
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
                            newTriggerName = ""; newTriggerPattern = ""; newTriggerCmds = ""
                        }
                    }
                }

                // JavaScriptCore 定时挂机脚本工作台
                WuxiaCard {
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
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 150)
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
                                ForEach(Array(store.automation.scriptLogs.suffix(6)), id: \.self) { line in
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
            .padding(14)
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
