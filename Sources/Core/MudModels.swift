import Foundation

// MARK: - 服务器配置与区服信息

public struct MudServerProfile: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    /// Web 登录/注册 HTTP 基地址（如 `http://127.0.0.1:8088` 或 `https://mud.example.com`）
    public var webBaseURL: String
    /// 游戏 WebSocket 地址（如 `ws://127.0.0.1:31300` 或同端口反代 `wss://mud.example.com/ws`；留空则按 `/api/game/servers` 自动推导）
    public var wsOverrideURL: String

    public init(id: String = UUID().uuidString, name: String, webBaseURL: String, wsOverrideURL: String = "") {
        self.id = id
        self.name = name
        self.webBaseURL = webBaseURL
        self.wsOverrideURL = wsOverrideURL
    }

    public static let defaultPublic = MudServerProfile(
        id: "official-mud",
        name: "默认服务器",
        webBaseURL: "http://127.0.0.1:8088",
        wsOverrideURL: ""
    )

    public static let defaultLocal = MudServerProfile(
        id: "local-default",
        name: "本地开发服 (127.0.0.1:8088)",
        webBaseURL: "http://127.0.0.1:8088",
        wsOverrideURL: ""
    )
}

public struct MudRemoteServerNode: Codable, Identifiable, Equatable, Sendable {
    public let id: Int
    public let name: String
    public let ip: String
    public let port: Int
    public let isdef: Int
    public let istest: Int

    public func resolvedWebSocketURL(from profile: MudServerProfile) -> URL? {
        let trimmedOverride = profile.wsOverrideURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedOverride.isEmpty {
            return URL(string: trimmedOverride)
        }
        // 若 Web 基地址为 HTTPS 且返回 IP 与域名同主机或为 127.0.0.1，优先尝试 wss://<host>/ws，否则走 ws://ip:port
        if let webURL = URL(string: profile.webBaseURL),
           let scheme = webURL.scheme?.lowercased(),
           let webHost = webURL.host {
            if scheme == "https" && (ip == "127.0.0.1" || ip == "localhost" || ip == webHost) {
                var comps = URLComponents()
                comps.scheme = "wss"
                comps.host = webHost
                comps.port = webURL.port
                comps.path = "/ws"
                return comps.url
            }
            let targetHost = (ip == "127.0.0.1" || ip == "localhost") ? webHost : ip
            return URL(string: "ws://\(targetHost):\(port)")
        }
        return URL(string: "ws://\(ip):\(port)")
    }
}

// MARK: - 登录会话与角色概要

public struct MudRoleSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let title: String
}

// MARK: - 房间、出口、实体与状态 Buff

public struct MudCommandButton: Identifiable, Hashable, Sendable {
    public var id: String { "\(name)|\(cmd)" }
    public let name: String
    public let cmd: String

    public init(name: String, cmd: String) {
        self.name = name
        self.cmd = cmd
    }
}

public struct MudActiveBuff: Identifiable, Equatable, Sendable {
    public var id: String { sid }
    public var sid: String
    public var name: String
    public var count: Int
    public var durationMs: Int
    public var overtimeMs: Int
    public var isDownside: Bool
    public var receivedAt: Date
    public var effectDesc: String = ""

    public func remainingSeconds(at now: Date) -> Double? {
        guard durationMs > 0 else { return nil }
        let remainMs = Double(durationMs - overtimeMs) - now.timeIntervalSince(receivedAt) * 1000.0
        return max(0, remainMs / 1000.0)
    }

    public func remainingProgress(at now: Date) -> Double {
        guard durationMs > 0, let rem = remainingSeconds(at: now) else { return 1.0 }
        let totalSec = max(0.1, Double(durationMs) / 1000.0)
        return min(1.0, max(0.0, rem / totalSec))
    }
}

public struct MudRoomEntity: Identifiable, Equatable, Sendable {
    public let id: String
    public var rawName: String
    public var plainName: String
    public var isPlayer: Bool
    public var isMaster: Bool
    public var isFollower: Bool
    public var isTrader: Bool
    public var isGroundObject: Bool = false
    public var questOwnerId: String = ""
    public var questTag: String = ""
    public var worldBossLevel: Int = 0
    public var isHostileInvader: Bool = false
    public var hp: Int
    public var maxHp: Int
    public var mp: Int
    public var maxMp: Int
    public var buffs: [MudActiveBuff]
}

public struct MudEntityDetail: Identifiable, Equatable, Sendable {
    public let id: String
    public let rawName: String
    public let rawDesc: String
    public let commands: [MudCommandButton]
}

public struct MudActivityState: Equatable, Sendable {
    public var title: String
    public var descriptions: [String]
    public var noStop: Bool
    public var commands: [MudCommandButton]

    public var sealCharacter: String {
        if title.contains("打坐") || title.contains("冥想") { return "坐" }
        if title.contains("冲脉") { return "脉" }
        if title.contains("疗伤") { return "疗" }
        if title.contains("挖矿") || title.contains("采药") || title.contains("钓鱼") || title.contains("工作") { return "工" }
        if title.contains("练习") || title.contains("学习") || title.contains("读书") || title.contains("领悟") { return "修" }
        return "忙"
    }
}

public struct MudWarnToast: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let rawContent: String
    public let commands: [MudCommandButton]
    public let kind: String
    public let title: String
    public let icon: String
    public let tintTag: String
    public let createdAt = Date()

    public init(
        rawContent: String,
        commands: [MudCommandButton],
        kind: String = "",
        title: String = "",
        icon: String = "",
        tintTag: String = ""
    ) {
        self.rawContent = rawContent
        self.commands = commands
        self.kind = kind
        self.title = title
        self.icon = icon
        self.tintTag = tintTag
    }
}

/// 服务端 `wait_input` 及通用 `ui_prompt` 交互输入弹窗模型
public struct MudPendingInputPrompt: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let title: String
    public let promptText: String
    public let placeholder: String
    public let cancelCommand: String
    public let defaultValue: String
    public let submitLabel: String
    public let cancelLabel: String
    public let cmdTemplate: String
    public let keyboard: String

    public init(
        title: String,
        promptText: String,
        placeholder: String,
        cancelCommand: String,
        defaultValue: String = "",
        submitLabel: String = "确认提交",
        cancelLabel: String = "取消",
        cmdTemplate: String = "",
        keyboard: String = "text"
    ) {
        self.title = title
        self.promptText = promptText
        self.placeholder = placeholder
        self.cancelCommand = cancelCommand
        self.defaultValue = defaultValue
        self.submitLabel = submitLabel
        self.cancelLabel = cancelLabel
        self.cmdTemplate = cmdTemplate
        self.keyboard = keyboard
    }
}

// MARK: - 日志流与聊天频道

public struct MudLogLine: Identifiable, Equatable, Sendable {
    public let id: Int
    public let rawText: String
    public let parsed: MudParsedRichText
    public let attachedCommands: [MudCommandButton]
    public let timestamp: Date
    public var repeatCount: Int = 1

    public static func == (lhs: MudLogLine, rhs: MudLogLine) -> Bool {
        lhs.id == rhs.id && lhs.repeatCount == rhs.repeatCount && lhs.attachedCommands == rhs.attachedCommands
    }
}

public struct MudChatMessage: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public let channel: String
    public let senderName: String
    public let senderUid: String
    public let rawContent: String
    public let realmLevel: Int
    public let familyName: String
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        channel: String,
        senderName: String,
        senderUid: String,
        rawContent: String,
        realmLevel: Int,
        familyName: String,
        timestamp: Date
    ) {
        self.id = id
        self.channel = channel
        self.senderName = senderName
        self.senderUid = senderUid
        self.rawContent = rawContent
        self.realmLevel = realmLevel
        self.familyName = familyName
        self.timestamp = timestamp
    }

    public var channelLabel: String {
        switch channel {
        case "chat": return "闲聊"
        case "say": return "当前"
        case "tell": return "密语"
        case "tm":
            if senderName.contains("(密语)") || rawContent.hasPrefix("你传音给") {
                return "密语"
            }
            return "队伍"
        case "fam": return "门派"
        case "pty": return "帮派"
        case "rumor": return "谣言"
        case "sys": return "系统"
        case "es": return "全区"
        default: return "江湖"
        }
    }

    /// 主界面多行江湖传音窗展示标签（还原宗师~武神境界前缀与具体门派/区服名）
    public var displayTagLabel: String {
        switch channel {
        case "fam":
            return familyName.isEmpty ? "门派" : familyName
        case "es":
            return familyName.isEmpty ? "全区" : familyName
        case "chat":
            switch realmLevel {
            case 3: return "宗师"
            case 4: return "武圣"
            case 5: return "武帝"
            case 6: return "武神"
            default: return "闲聊"
            }
        default:
            return channelLabel
        }
    }
}

// MARK: - 战斗招式与快捷道具栏

public struct MudSkillActionSlot: Identifiable, Equatable, Sendable {
    public let id: String
    public var rawName: String
    public var plainName: String
    public var baseCooldownMs: Int
    public var cooldownEndAt: Date?
    public var cooldownTotalMs: Int
    public var isQuickItem: Bool

    public func remainingSeconds(at now: Date) -> Double {
        guard let end = cooldownEndAt else { return 0 }
        return max(0, end.timeIntervalSince(now))
    }

    public var totalSeconds: Double {
        max(0.2, Double(max(cooldownTotalMs, baseCooldownMs)) / 1000.0)
    }
}

// MARK: - 2D 节点地图数据 (`type: "map"`)

public struct MudMapNode: Identifiable, Equatable, Sendable {
    public let id: String
    public var rawName: String
    public var plainName: String
    public var x: Int
    public var y: Int
    public var exits: [String]
}

// MARK: - 背包、11 部位穿戴与自制神兵 (`dialog: "pack"` / `"pack2"`)

public enum MudEquipSlot: Int, CaseIterable, Identifiable, Sendable {
    case weapon = 0
    case cloth = 1
    case shoes = 2
    case head = 3
    case cloak = 4
    case ring = 5
    case necklace = 6
    case ornament = 7
    case wrist = 8
    case belt = 9
    case throwing = 10

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .weapon: return "武器"
        case .cloth: return "衣甲"
        case .shoes: return "靴履"
        case .head: return "头冠"
        case .cloak: return "披风"
        case .ring: return "戒指"
        case .necklace: return "项链"
        case .ornament: return "饰品"
        case .wrist: return "护腕"
        case .belt: return "腰带"
        case .throwing: return "暗器"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .weapon: return "bolt.horizontal.fill"
        case .cloth: return "tshirt.fill"
        case .shoes: return "shoeprints.fill"
        case .head: return "crown.fill"
        case .cloak: return "wind"
        case .ring: return "circle.circle.fill"
        case .necklace: return "sparkles"
        case .ornament: return "seal.fill"
        case .wrist: return "shield.lefthalf.filled"
        case .belt: return "minus.rectangle.fill"
        case .throwing: return "location.north.line.fill"
        }
    }
}

public struct MudPackItem: Identifiable, Equatable, Sendable {
    public let id: String
    public var rawName: String
    public var plainName: String
    public var count: Int
    public var grade: Int
    public var unit: String
    public var value: Int
    public var canEquip: Bool
    public var canUse: Bool
    public var canStudy: Bool
    public var canOpen: Bool
    public var combineCount: Int
    public var canCombine: Bool { combineCount > 0 && count >= combineCount }
    public var isLocked: Bool
    /// `0道具 1秘籍 2宝石 3资源 4装备`
    public var otype: Int
    /// `item[13] == 1` 自制神兵标记（支持洗练 `xilian` / 熔炼 `ronglian` / 题名 `rename`）
    public var isCustom: Bool
    /// `item[14]` 服务端可选自定义主操作动词（如未开光铜人下发 `"开光"`）
    public var useLabel: String? = nil
    /// `item[15]` 服务端可选自定义快捷指令模板（支持 `$id` 占位符，如 `"identify $id"`，无需客户端发版即可为任意道具挂载专属右侧按钮）
    public var customActionCmd: String? = nil
    /// `item[16]` 服务端可选按钮样式（`"primary"` / `"gold"` / `"secondary"` / `"danger"`）
    public var customActionStyle: String? = nil

    /// 是否为未开光周天铜人（无名小铜人 / 无名大铜人）
    public var isUnconsecratedTongren: Bool {
        plainName == "无名小铜人" || plainName == "无名大铜人"
    }

    /// 行囊主操作动词（默认「使用」，未开光铜人或服务端指定动词时显示「开光」等）
    public var primaryUseVerb: String {
        if let custom = useLabel, !custom.isEmpty {
            return custom
        }
        return isUnconsecratedTongren ? "开光" : "使用"
    }

    /// 服务端下发自定义快捷动作时解析后的最终指令
    public var resolvedCustomActionCommand: String? {
        guard let tpl = customActionCmd, !tpl.isEmpty else { return nil }
        if tpl.contains("$id") {
            return tpl.replacingOccurrences(of: "$id", with: id)
        }
        return tpl
    }

    public static func fromTuple(_ arr: [MudJSONValue]) -> MudPackItem? {
        guard arr.count >= 2 else { return nil }
        let rawName = arr[0].stringValue
        let itemId = arr[1].stringValue
        guard !itemId.isEmpty else { return nil }
        let count = arr.count > 2 ? max(1, arr[2].intValue) : 1
        let grade = arr.count > 3 ? arr[3].intValue : 0
        let unit = arr.count > 4 ? (arr[4].string ?? "件") : "件"
        let value = arr.count > 5 ? arr[5].intValue : 0
        let canEq = arr.count > 6 ? arr[6].boolValue : false
        let canUse = arr.count > 7 ? arr[7].boolValue : false
        let canStudy = arr.count > 8 ? arr[8].boolValue : false
        let canOpen = arr.count > 9 ? arr[9].boolValue : false
        let combineCount = arr.count > 10 ? arr[10].intValue : 0
        let isLock = arr.count > 11 ? arr[11].boolValue : false
        let otype = arr.count > 12 ? arr[12].intValue : (canEq ? 4 : (canStudy ? 1 : 0))
        let isCustom = arr.count > 13 ? arr[13].boolValue : false
        let rawUseLabel = arr.count > 14 ? (arr[14].string ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let rawActionCmd = arr.count > 15 ? (arr[15].string ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let rawActionStyle = arr.count > 16 ? (arr[16].string ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : ""

        return MudPackItem(
            id: itemId,
            rawName: rawName,
            plainName: MudRichText.stripAllTags(rawName),
            count: count,
            grade: grade,
            unit: unit,
            value: value,
            canEquip: canEq,
            canUse: canUse,
            canStudy: canStudy,
            canOpen: canOpen,
            combineCount: combineCount,
            isLocked: isLock,
            otype: otype,
            isCustom: isCustom,
            useLabel: rawUseLabel.isEmpty ? nil : rawUseLabel,
            customActionCmd: rawActionCmd.isEmpty ? nil : rawActionCmd,
            customActionStyle: rawActionStyle.isEmpty ? nil : rawActionStyle
        )
    }
}

public struct MudEquippedSlotItem: Identifiable, Equatable, Sendable {
    public let slotIndex: Int
    public let id: String
    public var rawName: String
    public var plainName: String
    public var grade: Int
    public var canUse: Bool
    public var isLocked: Bool
}

public struct MudInspectItemDetail: Identifiable, Equatable, Sendable {
    public let id: String
    public let fromSource: String
    public let rawDesc: String
    public let commands: [MudCommandButton]
    public var jinglianDesc: String?
    public var xiangqianDesc: String?
    public var inlayStones: [MudCommandButton]
}

// MARK: - 商店 / 仓库 / 拍卖行 / 商城

public struct MudVendorEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let rawName: String
    public let plainName: String
    /// `-1` 表示无限库存
    public var stockCount: Int
    public let grade: Int
    public let unit: String
    public let price: Int
}

public struct MudAuctionEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public var rawName: String
    public var plainName: String
    public var currentPriceCopper: Int
    public var expireAt: Date
    public var currentBidder: String?

    public func remainingSeconds(at now: Date) -> Int {
        max(0, Int(expireAt.timeIntervalSince(now)))
    }
}

public struct MudMallEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let tabIndex: Int
    public let rawName: String
    public let plainName: String
    public let rawDesc: String
    public let price: Double
    public let grade: Int
    /// 折扣倍率（`0.1 ~ 1.0`，`1.0` 为无折扣）
    public let discountRatio: Double
    public let limitCount: Int?
    public var boughtCount: Int?
}

// MARK: - 角色属性面板 (`dialog: "score"`)

public struct MudCharacterScore: Equatable, Sendable {
    public var id: String = ""
    public var name: String = ""
    public var gender: String = "男性"
    public var level: Int = 0
    public var levelTitle: String = ""
    public var age: String = ""
    public var exp: Int = 0
    public var pot: Int = 0
    public var hp: Int = 100
    public var maxHp: Int = 100
    public var mp: Int = 100
    public var maxMp: Int = 100
    public var limitMp: Int = 100
    public var jingli: Int = 0
    public var jingliText: String = ""

    public var str: Int = 20
    public var strAdd: Int = 0
    public var con: Int = 20
    public var conAdd: Int = 0
    public var dex: Int = 20
    public var dexAdd: Int = 0
    public var intStat: Int = 20
    public var intAdd: Int = 0
    public var per: Int = 20

    public var gj: Int = 0
    public var fy: Int = 0
    public var mz: Int = 0
    public var ds: Int = 0
    public var zj: Int = 0
    public var bj: String = "0%"
    public var gjsd: String = "0"

    public var family: String = "无门无派"
    public var master: String = "无"
    public var gongji: Int = 0

    // 二级进阶属性 (`score2`)
    public var addSh: String = "0%"
    public var diffFy: String = "0%"
    public var addBj: String = "0%"
    public var diffSh: String = "0%"
    public var diffBj: String = "0%"
    public var releaseTime: String = "0%"
    public var busy: String = "0s"
    public var diffBusy: String = "0s"
    public var distime: String = "0%"
    public var expendMp: String = "0%"
    public var downsidePer: String = "0%"
    public var dazuoPer: String = "0%"
    public var studyPer: String = "0%"
    public var lianxiPer: String = "0%"

    public var titles: [(title: String, isActive: Bool)] = []

    public static func == (lhs: MudCharacterScore, rhs: MudCharacterScore) -> Bool {
        guard lhs.id == rhs.id,
              lhs.name == rhs.name,
              lhs.gender == rhs.gender,
              lhs.level == rhs.level,
              lhs.levelTitle == rhs.levelTitle,
              lhs.age == rhs.age,
              lhs.exp == rhs.exp,
              lhs.pot == rhs.pot,
              lhs.hp == rhs.hp,
              lhs.maxHp == rhs.maxHp,
              lhs.mp == rhs.mp,
              lhs.maxMp == rhs.maxMp,
              lhs.limitMp == rhs.limitMp,
              lhs.jingli == rhs.jingli,
              lhs.jingliText == rhs.jingliText,
              lhs.str == rhs.str, lhs.strAdd == rhs.strAdd,
              lhs.con == rhs.con, lhs.conAdd == rhs.conAdd,
              lhs.dex == rhs.dex, lhs.dexAdd == rhs.dexAdd,
              lhs.intStat == rhs.intStat, lhs.intAdd == rhs.intAdd,
              lhs.per == rhs.per,
              lhs.gj == rhs.gj, lhs.fy == rhs.fy, lhs.mz == rhs.mz, lhs.ds == rhs.ds, lhs.zj == rhs.zj,
              lhs.bj == rhs.bj, lhs.gjsd == rhs.gjsd,
              lhs.family == rhs.family, lhs.master == rhs.master, lhs.gongji == rhs.gongji,
              lhs.addSh == rhs.addSh, lhs.diffFy == rhs.diffFy, lhs.addBj == rhs.addBj,
              lhs.diffSh == rhs.diffSh, lhs.diffBj == rhs.diffBj, lhs.releaseTime == rhs.releaseTime,
              lhs.busy == rhs.busy, lhs.diffBusy == rhs.diffBusy, lhs.distime == rhs.distime,
              lhs.expendMp == rhs.expendMp, lhs.downsidePer == rhs.downsidePer,
              lhs.dazuoPer == rhs.dazuoPer, lhs.studyPer == rhs.studyPer, lhs.lianxiPer == rhs.lianxiPer,
              lhs.titles.count == rhs.titles.count else {
            return false
        }
        return zip(lhs.titles, rhs.titles).allSatisfy { $0.title == $1.title && $0.isActive == $1.isActive }
    }
}

// MARK: - 武学面板 (`dialog: "skills"` & `"master"`)

public struct MudSkillEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public var rawName: String
    public var plainName: String
    public var grade: Int
    public var level: Int
    /// `0 ~ 100` 升级熟练度百分比
    public var expPercent: Int
    public var enabledSkillId: String?
    public var canEnables: [String]
    public var enabledSlotsLabel: String? = nil

    public var isBaseSkill: Bool {
        canEnables.isEmpty && ["unarmed", "force", "parry", "dodge", "sword", "blade", "club", "staff", "whip", "throwing", "bite", "literate"].contains(id)
    }
}

public struct MudNpcEnableSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public let rawName: String
    public let grade: Int
    public let level: Int
    public let slots: String
    public let rawEval: String
    public let isPrimary: Bool
}

public struct MudBookEntry: Identifiable, Equatable, Sendable {
    public let index: Int
    public var id: Int { index }
    public let rawName: String
    public let plainName: String
    public let grade: Int
}

// MARK: - 历练任务、活动、信箱、社交、江湖快行、排行榜

public struct MudTaskEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public var rawTitle: String
    public var plainTitle: String
    public var rawDesc: String
    /// `1: 进行中, 2: 可领奖, 3: 已完成`
    public var state: Int
}

public struct MudEventEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let rawTitle: String
    public let rawDesc: String
    public let grade: Int
    public let endTimeMs: Int
    public let buttonLabel: String
}

public struct MudMailSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public var senderName: String
    public var latestContent: String
    public var timeText: String
    public var unclaimedCount: Int

    public init(
        id: String,
        senderName: String,
        latestContent: String,
        timeText: String,
        unclaimedCount: Int = 0
    ) {
        self.id = id
        self.senderName = senderName
        self.latestContent = latestContent
        self.timeText = timeText
        self.unclaimedCount = unclaimedCount
    }
}

public struct MudMailDetailItem: Identifiable, Equatable, Sendable {
    public var id: Int { index }
    public let index: Int
    public let rawContent: String
    public let timeText: String
    public let attachmentNames: [String]
    public var isReceived: Bool
}

public struct MudPartyMember: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var rankLevel: Int
    public var contribution: Int
    public var isOnline: Bool
}

public struct MudFollowerWorkItem: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var workTitle: String
    public var elapsedMs: Int
}

public struct MudJhDetail: Equatable, Sendable {
    public var category: String // "fam" | "fb" | "ar"
    public var index: Int
    public var title: String
    public var rawDesc: String
    public var rawReward: String
    public var staminaCost: Int?
    public var diffs: [Int]
    public var actions: [MudCommandButton]
    public var statusLines: [String]
    public var statusDiffIndices: [Int] = []
}

public struct MudLeaderboardRow: Identifiable, Equatable, Sendable {
    public let rank: Int
    public var id: Int { rank }
    public let rawName: String
    public let plainName: String
    public let rawValue: String
}

public struct MudShenxingBookmark: Identifiable, Equatable, Sendable {
    public let index: Int
    public let path: String
    public let alias: String
    public let roomName: String
    public var id: String { "\(index)#\(path)" }

    public init(index: Int, path: String, alias: String, roomName: String) {
        self.index = index
        self.path = path
        self.alias = alias
        self.roomName = roomName
    }
}

// MARK: - 触发器与挂机规则

public struct MudTriggerRule: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var pattern: String
    public var isRegex: Bool
    /// 多条指令用英文分号 `;` 分隔
    public var responseCommands: String
    public var isEnabled: Bool
    public var cooldownSeconds: Double

    public init(
        id: UUID = UUID(),
        name: String,
        pattern: String,
        isRegex: Bool = false,
        responseCommands: String,
        isEnabled: Bool = true,
        cooldownSeconds: Double = 1.5
    ) {
        self.id = id
        self.name = name
        self.pattern = pattern
        self.isRegex = isRegex
        self.responseCommands = responseCommands
        self.isEnabled = isEnabled
        self.cooldownSeconds = cooldownSeconds
    }
}

// MARK: - 大小周天二十一脉 · 四百七十九穴经脉模型

public struct MudMeridianSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let tier: Int
    public let done: Int
    public let total: Int
    public let focus: String
    public let unlocked: Bool
    public let unlockHint: String
    public let itemCount: Int

    public var isCompleted: Bool { total > 0 && done >= total }
}

public struct MudMeridianDetail: Equatable, Sendable {
    public let id: String
    public let name: String
    public let tier: Int
    public let focus: String
    public let desc: String
    public let done: Int
    public let total: Int
    public let unlocked: Bool
    public let unlockHint: String
    public let nextName: String
    public let nextPot: Int
    public let nextMp: Int
    public let baseRate: Int
    public let effRate: Int
    public let itemName: String
    public let itemCount: Int
    public let perPointText: String
    public let completeText: String
    public let points: [String]

    public var isCompleted: Bool { total > 0 && done >= total }
}

public struct MudMeridianState: Equatable, Sendable {
    public var tier1Done: Int = 0
    public var tier1Total: Int = 195
    public var tier2Done: Int = 0
    public var tier2Total: Int = 284
    public var totalDone: Int = 0
    public var totalMax: Int = 479
    public var xiaoDone: Bool = false
    public var daDone: Bool = false
    public var tier2Unlocked: Bool = false
    public var forceLv: Int = 0
    public var reqForce: Int = 80
    public var jingluoLv: Int = 0
    public var pot: Int = 0
    public var mp: Int = 0
    public var maxMp: Int = 0
    public var jinzhenCount: Int = 0
    public var tongrenCount: Int = 0
    public var xtongrenCount: Int = 0
    public var dtongrenCount: Int = 0
    public var useItem: Bool = true
    public var rushingId: String = ""
    public var cdEndDate: Date? = nil
    public var cdPoint: String = ""
    public var bonusSummary: String = ""
    public var meridians: [MudMeridianSummary] = []
    public var selected: MudMeridianDetail? = nil
    public var hasLoaded: Bool = false

    public init() {}
}

// MARK: - 本命十兵体系模型 (`dialog: "shibing"`)

public struct MudShibingLingcuiCounts: Equatable, Sendable {
    public var hunyuan: Int = 0
    public var gold: Int = 0
    public var wood: Int = 0
    public var water: Int = 0
    public var fire: Int = 0
    public var earth: Int = 0
    public var yuanjing: Int = 0

    public var canCombineFiveElements: Bool {
        gold >= 1 && wood >= 1 && water >= 1 && fire >= 1 && earth >= 1
    }

    public init() {}
}

public struct MudShibingVaultInfo: Equatable, Sendable {
    public let mode: String
    public let roomPath: String
    public let roomName: String
    public let weaponTitle: String
    public let weaponColorName: String
    public let rankLabel: String
    public let elemLabel: String
}

public struct MudShibingWeaponEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let colorName: String
    public let worn: Bool
    public let bound: Bool
    public let otherOwner: String
    public let lv: Int
    public let exp: Int
    public let nextExp: Int
    public let kills: Int
    public let san: Bool
    public let rank: Int
    public let elem: String
    public let elemName: String
    public let effectDesc: String
    public let soulPct: Int
    public let auraTag: String
    public let auraDesc: String
}

public struct MudShibingState: Equatable, Sendable {
    public var hasLoaded: Bool = false
    public var inZhujianlu: Bool = false
    public var realmLevel: Int = 0
    public var maxMp: Int = 0
    public var mp: Int = 0
    public var selectedId: String = ""
    public var notice: String = ""
    public var noticeError: Bool = false
    public var lingcui = MudShibingLingcuiCounts()
    public var vault: MudShibingVaultInfo? = nil
    public var weapons: [MudShibingWeaponEntry] = []

    public init() {}
}

// MARK: - 闭关创武阁模型 (`dialog: "zichuang"`)

public struct MudZichuangQualSkill: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let colorName: String
    public let grade: Int
    public let level: Int
}

public struct MudZichuangSlotInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let weaponNoun: String
    public let existingSkillId: String?
    public let canCreateG5: Bool
    public let canCreateG6: Bool
    public let qualifiedCount: Int
    public let g6Count500: Int
    public let g5PlusCount800: Int
    public let qualifiedSkills: [MudZichuangQualSkill]
}

public struct MudZichuangStyleInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let summary: String
}

public struct MudZichuangPfmModelInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let distime: Int
    public let mp: Int
    public let summary: String
}

public struct MudZichuangPfmSpec: Equatable, Sendable {
    public let name: String
    public let model: String
    public let castMsg: String
}

public struct MudZichuangPresetPack: Equatable, Sendable {
    public let desc: String
    public let styleDescs: [String: String]
    public let actions: [String]
    public let pfm: [String: MudZichuangPfmSpec]
}

public struct MudZichuangCreatedSkill: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let colorName: String
    public let slot: String
    public let slotName: String
    public let grade: Int
    public let style: String
    public let styleName: String
    public let customDesc: String
    public let actions: [String]
    public let learned: Bool
    public let level: Int
    public let canUpgradeG6: Bool
    public let pfm1: MudZichuangPfmSpec?
    public let pfm2: MudZichuangPfmSpec?
}

public struct MudZichuangCosts: Equatable, Sendable {
    public var g5Pot: Int = 2_000_000
    public var g5Yj: Int = 50
    public var g6Pot: Int = 5_000_000
    public var g6Yj: Int = 150
    public var upgradePot: Int = 3_000_000
    public var upgradeYj: Int = 100
    public var pfmPot: Int = 500_000
    public var editPot: Int = 100_000

    public init() {}
}

public struct MudZichuangState: Equatable, Sendable {
    public var hasLoaded: Bool = false
    public var realm: Int = 0
    public var realmOk: Bool = false
    public var maxCount: Int = 3
    public var pot: Int = 0
    public var yuanjing: Int = 0
    public var notice: String = ""
    public var noticeError: Bool = false
    public var costs = MudZichuangCosts()
    public var slots: [MudZichuangSlotInfo] = []
    public var styles: [MudZichuangStyleInfo] = []
    public var pfmModels: [MudZichuangPfmModelInfo] = []
    public var created: [MudZichuangCreatedSkill] = []
    public var presets: [String: MudZichuangPresetPack] = [:]

    public init() {}
}

// MARK: - 客户端 OTA 热更新元数据 (`dialog: "ota"`)

public struct MudOTAUpdateInfo: Equatable, Sendable {
    public var available: Bool = false
    public var shortVersion: String = ""
    public var buildVersion: String = ""
    public var updatedAt: String = ""
    public var expires: String = ""
    public var pageUrl: String = ""
    public var itmsUrl: String = ""

    public init() {}
}

// MARK: - GM 玩家全生命周期流水审计模型 (`dialog: "gm_audit"`)

public struct MudGMAuditRoleOption: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let level: Int
    public let online: Bool

    public init(id: String, name: String, level: Int, online: Bool) {
        self.id = id
        self.name = name
        self.level = level
        self.online = online
    }
}

public struct MudGMAuditEntry: Identifiable, Equatable, Sendable {
    public let id: Int
    public let ts: Int
    public let roleId: String
    public let roleName: String
    public let cat: Int
    public let catLabel: String
    public let act: Int
    public let actLabel: String
    public let grade: Int
    public let target: String
    public let delta: Int
    public let balance: Int?
    public let delta2: Int?
    public let balance2: Int?
    public let note: String

    public init(
        id: Int,
        ts: Int,
        roleId: String,
        roleName: String,
        cat: Int,
        catLabel: String,
        act: Int,
        actLabel: String,
        grade: Int,
        target: String,
        delta: Int,
        balance: Int?,
        delta2: Int?,
        balance2: Int?,
        note: String
    ) {
        self.id = id
        self.ts = ts
        self.roleId = roleId
        self.roleName = roleName
        self.cat = cat
        self.catLabel = catLabel
        self.act = act
        self.actLabel = actLabel
        self.grade = grade
        self.target = target
        self.delta = delta
        self.balance = balance
        self.delta2 = delta2
        self.balance2 = balance2
        self.note = note
    }
}

public struct MudGMAuditState: Equatable, Sendable {
    public var isLoading: Bool = false
    public var hasLoaded: Bool = false
    public var errorMessage: String? = nil
    public var total: Int = 0
    public var limit: Int = 25
    public var offset: Int = 0
    public var roles: [MudGMAuditRoleOption] = []
    public var rows: [MudGMAuditEntry] = []

    public init() {}
}
