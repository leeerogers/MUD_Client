import Foundation
import Observation
import UIKit

/// 顶层导航阶段
public enum MudSessionStage: Equatable, Sendable {
    case unauthenticated
    case roleSelection
    case inWorld
}

/// 「养成」三大武道进阶子分页
public enum MudCultivationSubTab: Int, CaseIterable, Identifiable, Sendable {
    case meridian = 0
    case zichuang = 1
    case shibing = 2

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .meridian: return "经脉"
        case .zichuang: return "自创武功"
        case .shibing: return "本命十兵"
        }
    }
}

/// 底部双排八格紧凑导航分页（底层常驻「江湖」主屏；社交与榜单移至主屏右侧神行下方；新增「养成」整合经脉/自创武功/本命十兵）
public enum MudMainTab: Int, CaseIterable, Identifiable, Sendable {
    // 主屏常驻态（不展示在底部菜单栏）
    case jianghu = 0
    // 第一排（4 格：人物 · 武学 · 坊市 · 副本）
    case characterPack = 1
    case martial = 2
    case market = 3
    case realms = 4
    // 第二排（4 格：历练 · 信箱 · 养成 · 设置）
    case tasks = 5
    case mail = 6
    case social = 7
    case rank = 8
    case automation = 9
    case cultivation = 10
    case guide = 11

    public static let topRow: [MudMainTab] = [.characterPack, .martial, .market, .realms]
    public static let bottomRow: [MudMainTab] = [.tasks, .mail, .cultivation, .automation]

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .jianghu: return "江湖"
        case .characterPack: return "人物"
        case .martial: return "武学"
        case .market: return "坊市"
        case .realms: return "副本"
        case .tasks: return "历练"
        case .mail: return "信箱"
        case .social: return "社交"
        case .rank: return "榜单"
        case .automation: return "设置"
        case .cultivation: return "养成"
        case .guide: return "帮助"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .jianghu: return "safari"
        case .characterPack: return "person.crop.square"
        case .martial: return "figure.martial.arts"
        case .market: return "storefront"
        case .realms: return "shield.lefthalf.filled"
        case .tasks: return "scroll"
        case .mail: return "envelope"
        case .social: return "person.2"
        case .rank: return "trophy"
        case .automation: return "gearshape"
        case .cultivation: return "sparkles"
        case .guide: return "text.book.closed.fill"
        }
    }

    public static func resolve(_ raw: String) -> MudMainTab? {
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return nil }
        if let intVal = Int(key), let t = MudMainTab(rawValue: intVal) {
            return t
        }
        switch key {
        case "jianghu", "main", "home", "close": return .jianghu
        case "characterpack", "pack", "character", "bag", "score", "store", "warehouse", "equipped", "eq": return .characterPack
        case "martial", "skills", "skill", "sbook", "bookshelf", "enable": return .martial
        case "market", "shop", "mall", "pm", "auction": return .market
        case "realms", "fb", "jh", "dungeon", "ar": return .realms
        case "tasks", "task", "events", "event": return .tasks
        case "mail", "message", "inbox": return .mail
        case "social", "relation", "team", "party": return .social
        case "rank", "stats", "leaderboard": return .rank
        case "automation", "settings", "setting", "ota": return .automation
        case "cultivation", "jingmai", "meridian", "zichuang", "shibing": return .cultivation
        case "guide", "help": return .guide
        default: return nil
        }
    }

    public var badgeAliases: [String] {
        switch self {
        case .jianghu: return ["jianghu"]
        case .characterPack: return ["characterPack", "pack", "character", "score", "store"]
        case .martial: return ["martial", "skills"]
        case .market: return ["market", "shop", "pm", "auction"]
        case .realms: return ["realms", "fb", "jh"]
        case .tasks: return ["tasks", "events"]
        case .mail: return ["mail", "message"]
        case .social: return ["social", "relation", "team", "party"]
        case .rank: return ["rank", "stats"]
        case .automation: return ["automation", "settings", "ota"]
        case .cultivation: return ["cultivation", "jingmai", "zichuang", "shibing"]
        case .guide: return ["guide", "help"]
        }
    }
}

/// 武神传说2 全局响应式状态中枢（完整对接 26 类顶层数据包与 18 类 dialog 子协议）
@MainActor
@Observable
public final class MudGameStore {
    // MARK: - 基础设施

    public let apiClient = MudAPIClient()
    public let wsClient = MudWebSocketClient()
    public let automation = MudAutomationEngine()

    private let profilesKey = "wushen_server_profiles_v2"
    private let selectedProfileKey = "wushen_selected_profile_id_v2"
    private let keepAwakeKey = "wushen_keep_screen_awake_v1"
    private let keepBackgroundKey = "wushen_keep_background_online_v1"
    private let autoScrollLogKey = "wushen_auto_scroll_log_v1"
    private let autoShowBuffFloatKey = "wushen_auto_show_buff_float_v1"
    private let recentChatKeyPrefix = "wushen_recent_chat_v1_"
    private let maxLogCapacity = 300
    private let maxPausedLogCapacity = 900

    // MARK: - 服务器与账号会话状态

    public var serverProfiles: [MudServerProfile] = []
    public var selectedProfileId: String = MudServerProfile.defaultPublic.id {
        didSet {
            UserDefaults.standard.set(selectedProfileId, forKey: selectedProfileKey)
            if selectedProfileId != oldValue {
                loadRecentChatCache()
            }
        }
    }
    public var remoteNodes: [MudRemoteServerNode] = []
    public var selectedRemoteNodeId: Int?
    public var savedAccounts: [SavedMudAccount] = []

    public var connectionPhase: MudConnectionPhase = .disconnected
    public var sessionStage: MudSessionStage = .unauthenticated
    public var selectedTab: MudMainTab = .jianghu
    public var activeCultivationSubTab: MudCultivationSubTab = .meridian
    // 全局通用 UI 子页签与内置抽屉受控状态（支持服务端 `ui_nav` 任意深链跳转与开关）
    public var activeCharacterSection: Int = 0 // 0背包 1穿戴 2属性 3仓库
    public var activeBagFilterType: Int = -1   // -1全部 4装备 0丹药 1秘籍 2宝石 3材料
    public var selectedPackItemForDetail: MudPackItem?
    public var selectedEquippedSlotForDetail: MudEquippedSlotItem?
    public var customForgeTargetItem: MudPackItem?
    public var activeMartialSubTab: Int = 0    // 0配招 1武功 2书架
    public var activeMarketMode: Int = 0       // 0奇珍商城 1全服拍卖行
    public var activeMallSubTab: Int = 0       // 0..2 商城分类
    public var activeJhCategory: String = "fb" // "fb" | "ar"
    public var activeTasksMode: Int = 0        // 0日常主线 1盛事福利
    public var activeSocialSubTab: Int = 0     // 0随从家眷 1同行队伍 2江湖帮派
    public var activeRankType: String = "score"
    public var activeRankSubFilter: String = ""
    public var activeAutomationSubTab: Int = 0 // 0挂机与账号 1触发器与宏 2JS脚本
    public var activeGuideCategory: String = "all"
    public var activeGuideSearch: String = ""
    public var isShowingCompassSheet: Bool = false
    public var compassInitialSegment: Int = 1
    public var isShowingChatSheet: Bool = false
    public var isShowingGMPanel: Bool = false
    public var isShowingCommandInput: Bool = false

    public var activeUsername: String = ""
    public var activeCertU: String = ""
    public var activeCertP: String = ""
    public var authErrorMessage: String?
    public var isBusyLoadingAuth: Bool = false

    public var availableRoles: [MudRoleSummary] = []
    public var roleCreationError: String?

    // MARK: - 角色核心运行时状态

    public var playerId: String = ""
    public var playerName: String = ""
    public var realmLevel: Int = 0
    public var userLevel: Int = 0
    public var isAdmin: Bool { userLevel >= 9 }
    public var playerHp: Int = 100
    public var playerMaxHp: Int = 100
    public var playerMp: Int = 100
    public var playerMaxMp: Int = 100
    public var playerBuffs: [MudActiveBuff] = []
    public var isShowingBuffFloat: Bool = false
    public var focusedBuffKey: String? = nil
    public var autoShowBuffFloat: Bool = false {
        didSet {
            UserDefaults.standard.set(autoShowBuffFloat, forKey: autoShowBuffFloatKey)
        }
    }
    public var inCombat: Bool = false
    public var isDead: Bool = false
    public var deathReliveCommands: [MudCommandButton] = []
    public var activityState: MudActivityState?
    public var serverSettings: [String: String] = [:]
    public var keepScreenAwake: Bool = true {
        didSet {
            UserDefaults.standard.set(keepScreenAwake, forKey: keepAwakeKey)
            UIApplication.shared.isIdleTimerDisabled = keepScreenAwake && sessionStage == .inWorld
        }
    }
    public var keepBackgroundOnline: Bool = true {
        didSet {
            UserDefaults.standard.set(keepBackgroundOnline, forKey: keepBackgroundKey)
            MudBackgroundKeepAlive.shared.updatePersistentState(
                shouldKeepAlive: sessionStage == .inWorld && keepBackgroundOnline
            )
        }
    }

    // MARK: - 房间、出口、实体、地图、战斗日志与招式栏

    public var roomPath: String = ""
    public var roomName: String = "初入江湖"
    public var roomRawDesc: String = ""
    public var roomCommands: [MudCommandButton] = []
    public var roomInlineCommands: [MudInlineCommand] = []
    public var roomExits: [String: String] = [:] // dir -> roomName
    public var roomEntities: [MudRoomEntity] = []
    public var activeEntitySheet: MudEntityDetail?

    public var logLines: [MudLogLine] = []
    public var autoScrollLog: Bool = true {
        didSet {
            UserDefaults.standard.set(autoScrollLog, forKey: autoScrollLogKey)
            if autoScrollLog {
                pausedUnreadLogCount = 0
                if logLines.count > maxLogCapacity {
                    logLines.removeFirst(logLines.count - maxLogCapacity)
                }
                logScrollRevision &+= 1
            }
        }
    }
    public var logScrollRevision: Int = 0
    public var pausedUnreadLogCount: Int = 0
    private var nextLogId: Int = 1
    private var lastAutoScoreSyncAt: Date = .distantPast
    public var latestContextCommands: [MudCommandButton] = []
    public var forgeConsoleLines: [MudLogLine] = []

    public var generalActions: [MudCommandButton] = []
    public var combatSkillSlots: [MudSkillActionSlot] = []
    public var quickItemSlots: [MudSkillActionSlot] = []

    public var areaMapPath: String = ""
    public var areaMapNodes: [MudMapNode] = []

    public var chatMessages: [MudChatMessage] = []
    public var unreadChatCount: Int = 0
    public var activeWarnToast: MudWarnToast?
    public var activeSduiModal: MudSduiModal?
    public var hudExtraRailButtons: [MudSduiHudButton] = []
    public var hudRailBadges: [String: Int] = [:]
    public var hudDockBadges: [String: Int] = [:]
    public var hudActionPills: [MudSduiHudButton] = []
    public var hudPackLinks: [MudSduiButton] = []
    public var serverGuideBook: MudServerGuideBook?
    private let guideBookCacheKey = "wushen_server_guide_book_v1"
    public var pendingInputPrompt: MudPendingInputPrompt?
    public var lastSubmittedInputPrompt: MudPendingInputPrompt?
    private var pendingConfirmBannerText: String?
    private var suppressNextRenamePromptUntil: Date = .distantPast
    public var activeStateRollingDesc: String = ""
    private var isSceneInBackground: Bool = false
    private var stateFlavorTask: Task<Void, Never>?

    // MARK: - 行囊、穿戴、随从背包、给予交易、仓库/商店、拍卖行、商城

    public var packItems: [MudPackItem] = []
    public var equippedSlots: [Int: MudEquippedSlotItem] = [:]
    public var copperMoney: Int = 0
    public var activeEqGroup: Int = 0
    public var maxPackCapacity: Int = 50
    public var inspectedPackItem: MudInspectItemDetail?

    public var followerPackOwnerId: String?
    public var followerPackOwnerName: String = ""
    public var followerPackItems: [MudPackItem] = []
    public var followerEquippedSlots: [Int: MudEquippedSlotItem] = [:]
    public var followerPackMoney: Int = 0
    public var followerPackMaxCapacity: Int = 50
    public var isShowingFollowerPackSheet: Bool = false

    public var tradeTargetId: String?
    public var tradeTargetName: String = ""
    public var isShowingTradeSheet: Bool = false

    public var vendorTitle: String = "商铺"
    public var vendorSellerId: String?
    public var vendorItems: [MudVendorEntry] = []
    public var vendorCurrencyHint: String?
    public var vendorCurrencyUnit: String?
    public var isShowingVendorSheet: Bool = false

    public var warehouseItems: [MudPackItem] = []
    public var warehouseUsedCount: Int = 0
    public var warehouseMaxCount: Int = 50
    public var warehouseCategory: Int = 0

    public var auctionItems: [MudAuctionEntry] = []
    public var inspectedAuctionDesc: (id: String, rawDesc: String)?
    public var auctionNotice: (text: String, isError: Bool)?

    public var mallCopper: Int = 0
    public var mallYuanbao: Int = 0
    public var mallActScore: Int = 0
    public var mallActCurrencyName: String = "积分"
    public var mallTabs: [[MudMallEntry]] = [[], [], []]
    public var hasLoadedMallShop: Bool = false

    // MARK: - 属性、武学、师父、书架

    public var myScore = MudCharacterScore()
    public var followerScore: MudCharacterScore?
    public var skillLimit: Int = 0
    public var activeSkillGroup: Int = 0
    public var learnedSkills: [MudSkillEntry] = []
    public var inspectedSkillDesc: (id: String, rawDesc: String)?
    public var bookshelfItems: [MudBookEntry] = []
    public var inspectedBookDesc: (index: Int, rawDesc: String)?
    public var meridianState = MudMeridianState()
    public var shibingState = MudShibingState()
    public var zichuangState = MudZichuangState()
    public var otaUpdateInfo = MudOTAUpdateInfo()
    public var gmAuditState = MudGMAuditState()
    public var isOTAPreparingInstall: Bool = false
    private var pendingExternalOTATrigger: Bool = false

    public var clientShortVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    public var clientBuildVersion: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    public var hasNewerOTAVersion: Bool {
        guard otaUpdateInfo.available, !otaUpdateInfo.shortVersion.isEmpty else { return false }
        let remParts = otaUpdateInfo.shortVersion.split(separator: ".").map { Int($0) ?? 0 }
        let locParts = clientShortVersion.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(remParts.count, locParts.count)
        for i in 0..<count {
            let rv = i < remParts.count ? remParts[i] : 0
            let lv = i < locParts.count ? locParts[i] : 0
            if rv != lv {
                return rv > lv
            }
        }
        if let rb = Int(otaUpdateInfo.buildVersion), let lb = Int(clientBuildVersion) {
            return rb > lb
        }
        return false
    }

    public var masterOrFollowerTitle: String = ""
    public var activeMasterId: String?
    public var activeFollowerSkillOwnerId: String?
    public var activeInspectNpcId: String?
    public var masterInspectEnables: [MudNpcEnableSummary] = []
    public var masterInspectFallbackNote: String = ""
    public var inspectedEntityEquipDesc: String?
    public var masterSkills: [MudSkillEntry] = []
    public var masterSheetPot: Int = 0
    public var masterSheetSkillLimit: Int = 0
    public var isShowingMasterSheet: Bool = false

    // MARK: - 历练、活动、信箱、社交、江湖快行、排行

    public var tasks: [MudTaskEntry] = []
    public var events: [MudEventEntry] = []
    public var hasUnreadEventBadge: Bool = false

    public var unreadMailCount: Int = 0
    public var mailSummaries: [MudMailSummary] = []
    public var selectedMailSenderId: String?
    public var selectedMailThread: [MudMailDetailItem] = []

    public var teamMembers: [(id: String, name: String)] = []
    public var relationPartnerLabel: String?
    public var relationMasterName: String?
    public var relationDiscipleName: String?
    public var relationWeeklyMasterTeamCount: Int = 0
    public var relationFollowers: [MudFollowerWorkItem] = []

    public var partyName: String?
    public var partyLevel: Int = 0
    public var partyNotice: String = ""
    public var partyMembers: [MudPartyMember] = []
    public var serverPartyList: [(name: String, count: Int)] = []

    public var jhFamilies: [String] = []
    public var jhDungeons: [String] = []
    public var jhAreas: [String] = []
    public var jhUnlockChapter: Int = 0
    public var jhUnlockAreasBitmask: Int = 0
    public var jhSelectedDetail: MudJhDetail?

    public var shenxingBookmarks: [MudShenxingBookmark] = []
    public var shenxingSyncedPath: String = ""
    public var shenxingCanSaveCurrent: Bool = false
    public var shenxingBlockReason: String = ""
    public var shenxingMaxCount: Int = 12
    public var shenxingNotice: (text: String, isError: Bool)?
    public var isShowingShenxingSheet: Bool = false

    public var leaderboardRows: [MudLeaderboardRow] = []
    public var leaderboardSubInfo: String = ""
    public var leaderboardMyTopRank: Int = 0
    public var inspectedLeaderboardDesc: (rank: Int, rawDesc: String)?
    public var leaderboardRuleDesc: String?

    // MARK: - 初始化

    public init() {
        loadServerProfiles()
        loadRecentChatCache()
        loadCachedGuideBook()
        savedAccounts = KeychainVault.loadAccounts()
        if UserDefaults.standard.object(forKey: keepAwakeKey) != nil {
            keepScreenAwake = UserDefaults.standard.bool(forKey: keepAwakeKey)
        }
        if UserDefaults.standard.object(forKey: keepBackgroundKey) != nil {
            keepBackgroundOnline = UserDefaults.standard.bool(forKey: keepBackgroundKey)
        }
        if UserDefaults.standard.object(forKey: autoScrollLogKey) != nil {
            autoScrollLog = UserDefaults.standard.bool(forKey: autoScrollLogKey)
        }
        if UserDefaults.standard.object(forKey: autoShowBuffFloatKey) != nil {
            autoShowBuffFloat = UserDefaults.standard.bool(forKey: autoShowBuffFloatKey)
        }

        wsClient.onPhaseChanged = { [weak self] phase in
            self?.connectionPhase = phase
        }
        wsClient.onFrameReceived = { [weak self] text in
            self?.handleInboundFrame(text)
        }
        wsClient.onForegroundAliveConfirmed = { [weak self] in
            self?.refreshActiveContextOnForeground()
        }

        automation.onSendCommand = { [weak self] cmd in
            self?.sendCommand(cmd, fromAutomation: true)
        }
        automation.stateSnapshotProvider = { [weak self] in
            guard let self else { return [:] }
            let hpPct = Int(Double(self.playerHp) / Double(max(1, self.playerMaxHp)) * 100.0)
            let mpPct = Int(Double(self.playerMp) / Double(max(1, self.playerMaxMp)) * 100.0)
            return [
                "playerId": self.playerId,
                "roomName": self.roomName,
                "roomPath": self.roomPath,
                "hp": self.playerHp,
                "maxHp": self.playerMaxHp,
                "hpPercent": hpPct,
                "mp": self.playerMp,
                "maxMp": self.playerMaxMp,
                "mpPercent": mpPct,
                "inCombat": self.inCombat,
                "isBusy": self.activityState != nil,
                "npcs": self.roomEntities.filter { !$0.isPlayer }.map { ["id": $0.id, "name": $0.plainName] }
            ]
        }
    }

    public var currentProfile: MudServerProfile {
        serverProfiles.first(where: { $0.id == selectedProfileId }) ?? .defaultPublic
    }

    // MARK: - 服务器档案管理

    public func upsertServerProfile(_ profile: MudServerProfile) {
        if let idx = serverProfiles.firstIndex(where: { $0.id == profile.id }) {
            serverProfiles[idx] = profile
        } else {
            serverProfiles.append(profile)
        }
        selectedProfileId = profile.id
        persistServerProfiles()
    }

    public func deleteServerProfile(id: String) {
        guard serverProfiles.count > 1 else { return }
        serverProfiles.removeAll { $0.id == id }
        if !serverProfiles.contains(where: { $0.id == selectedProfileId }),
           let first = serverProfiles.first {
            selectedProfileId = first.id
        }
        persistServerProfiles()
    }

    private func loadServerProfiles() {
        if let data = UserDefaults.standard.data(forKey: profilesKey),
           let decoded = try? JSONDecoder().decode([MudServerProfile].self, from: data),
           !decoded.isEmpty {
            serverProfiles = decoded
        } else {
            serverProfiles = [.defaultPublic, .defaultLocal]
        }
        if let savedId = UserDefaults.standard.string(forKey: selectedProfileKey),
           serverProfiles.contains(where: { $0.id == savedId }) {
            selectedProfileId = savedId
        } else if let first = serverProfiles.first {
            selectedProfileId = first.id
        }
    }

    private func persistServerProfiles() {
        if let data = try? JSONEncoder().encode(serverProfiles) {
            UserDefaults.standard.set(data, forKey: profilesKey)
        }
    }

    private func loadRecentChatCache() {
        let key = recentChatKeyPrefix + selectedProfileId
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([MudChatMessage].self, from: data) {
            chatMessages = decoded
        } else {
            chatMessages = []
        }
    }

    private func saveRecentChatCache() {
        let key = recentChatKeyPrefix + selectedProfileId
        let slice = Array(chatMessages.suffix(40))
        if let data = try? JSONEncoder().encode(slice) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    // MARK: - 登录、选服、创角与多账号秒切

    public func refreshServerNodes() async {
        do {
            let nodes = try await apiClient.fetchServers(baseURL: currentProfile.webBaseURL)
            remoteNodes = nodes
            if selectedRemoteNodeId == nil || !nodes.contains(where: { $0.id == selectedRemoteNodeId }) {
                selectedRemoteNodeId = nodes.first(where: { $0.isdef == 1 })?.id ?? nodes.first?.id
            }
        } catch {
            // 降级构建默认节点
            if remoteNodes.isEmpty {
                let host = URL(string: currentProfile.webBaseURL)?.host ?? "127.0.0.1"
                remoteNodes = [MudRemoteServerNode(id: 100, name: "默认区服", ip: host, port: 31300, isdef: 1, istest: 0)]
                selectedRemoteNodeId = 100
            }
        }
    }

    public func loginAndConnect(username: String, password: String, directRoleId: String? = nil) async {
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanUser.isEmpty, !password.isEmpty else {
            authErrorMessage = "请输入账号与密码"
            return
        }
        isBusyLoadingAuth = true
        authErrorMessage = nil
        defer { isBusyLoadingAuth = false }

        do {
            if remoteNodes.isEmpty {
                await refreshServerNodes()
            }
            let cert = try await apiClient.login(
                username: cleanUser,
                password: password,
                baseURL: currentProfile.webBaseURL
            )
            activeUsername = cleanUser
            activeCertU = cert.u
            activeCertP = cert.p

            let existing = savedAccounts.first(where: {
                $0.serverProfileId == currentProfile.id && $0.username.lowercased() == cleanUser.lowercased()
            })
            let updatedAccount = SavedMudAccount(
                username: cleanUser,
                password: password,
                serverProfileId: currentProfile.id,
                sessionU: cert.u,
                sessionP: cert.p,
                lastRoleId: directRoleId ?? existing?.lastRoleId,
                lastRoleName: existing?.lastRoleName,
                updatedAt: Date()
            )
            KeychainVault.upsertAccount(updatedAccount)
            savedAccounts = KeychainVault.loadAccounts()

            guard let wsURL = resolveActiveWebSocketURL() else {
                authErrorMessage = "无法解析游戏 WebSocket 地址，请检查服务器设置"
                return
            }
            wsClient.connect(url: wsURL, u: cert.u, p: cert.p, roleIdForHotRelogin: directRoleId)
        } catch {
            authErrorMessage = error.localizedDescription
        }
    }

    public func quickSwitchAccount(_ account: SavedMudAccount, enterLastRoleDirectly: Bool) async {
        if serverProfiles.contains(where: { $0.id == account.serverProfileId }) {
            selectedProfileId = account.serverProfileId
        }
        automation.stopScript()
        wsClient.disconnect()
        resetRuntimeWorldState()
        await loginAndConnect(
            username: account.username,
            password: account.password,
            directRoleId: enterLastRoleDirectly ? account.lastRoleId : nil
        )
    }

    public func enterWorld(with role: MudRoleSummary) {
        playerName = role.name
        wsClient.bindActiveRoleForHotRelogin(role.id)
        if var acc = savedAccounts.first(where: {
            $0.serverProfileId == currentProfile.id && $0.username.lowercased() == activeUsername.lowercased()
        }) {
            acc.lastRoleId = role.id
            acc.lastRoleName = role.name
            acc.updatedAt = Date()
            KeychainVault.upsertAccount(acc)
            savedAccounts = KeychainVault.loadAccounts()
        }
        sendCommand("login \(role.id)", fromAutomation: true)
    }

    public func createRole(name: String, gender: Int, str: Int, con: Int, dex: Int, intStat: Int) {
        roleCreationError = nil
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cnRegex = try? NSRegularExpression(pattern: "^[\\u4e00-\\u9fa5]{2,5}$")
        let cnRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        guard cnRegex?.firstMatch(in: trimmed, range: cnRange) != nil else {
            roleCreationError = "角色姓名需为 2~5 个纯汉字（不可含空格、字母或符号）"
            return
        }
        guard str + con + dex + intStat == 80,
              [str, con, dex, intStat].allSatisfy({ (15...30).contains($0) }) else {
            roleCreationError = "先天四维均需在 15~30 之间且总和等于 80"
            return
        }
        sendCommand("createrole \(trimmed) \(gender) \(str) \(con) \(dex) \(intStat)", fromAutomation: true)
    }

    public func logoutToAuth() {
        automation.stopScript()
        wsClient.disconnect()
        resetRuntimeWorldState()
        UIApplication.shared.isIdleTimerDisabled = false
        sessionStage = .unauthenticated
        MudBackgroundKeepAlive.shared.updatePersistentState(shouldKeepAlive: false)
    }

    public func handleSceneWillResignActive() {
        MudBackgroundKeepAlive.shared.handleWillResignActive(
            shouldKeepAlive: sessionStage == .inWorld && keepBackgroundOnline
        )
    }

    public func handleSceneDidEnterBackground() {
        isSceneInBackground = true
        MudBackgroundKeepAlive.shared.handleDidEnterBackground(
            shouldKeepAlive: sessionStage == .inWorld && keepBackgroundOnline
        )
    }

    public func handleSceneBecameActive() {
        isSceneInBackground = false
        UIApplication.shared.isIdleTimerDisabled = keepScreenAwake && sessionStage == .inWorld
        if isOTAPreparingInstall && !MudBackgroundKeepAlive.shared.isSuspendedForOTA {
            isOTAPreparingInstall = false
        }
        MudBackgroundKeepAlive.shared.handleDidBecomeActive(
            shouldKeepAlive: sessionStage == .inWorld && keepBackgroundOnline && !isOTAPreparingInstall
        )
        pruneExpiredBuffs()
        if sessionStage != .unauthenticated && !isOTAPreparingInstall {
            wsClient.resumeIfNeeded()
        }
    }

    /// 一键释放后台静音保活锁、即时存档断线，并直接唤起 iOS 系统 Ad-Hoc OTA 覆盖安装弹窗（无需手动划后台或切去 Safari）
    public func triggerInAppOTAUpdate() {
        guard otaUpdateInfo.available,
              let itmsURL = URL(string: otaUpdateInfo.itmsUrl),
              otaUpdateInfo.itmsUrl.hasPrefix("itms-services://") else {
            sendCommand("ota", fromAutomation: true)
            return
        }
        isOTAPreparingInstall = true
        stopStateFlavorLoop()
        MudBackgroundKeepAlive.shared.suspendForOTAUpdate(seconds: 120)
        if sessionStage == .inWorld && connectionPhase == .connected {
            sendCommand("save", fromAutomation: true)
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            self?.wsClient.disconnect()
            await UIApplication.shared.open(itmsURL)
        }
    }

    public func cancelOTAPreparationAndReconnect() {
        isOTAPreparingInstall = false
        pendingExternalOTATrigger = false
        MudBackgroundKeepAlive.shared.clearOTASuspension(
            shouldKeepAlive: sessionStage == .inWorld && keepBackgroundOnline
        )
        if sessionStage != .unauthenticated {
            wsClient.resumeIfNeeded()
        }
    }

    public func handleIncomingExternalURL(_ url: URL) {
        guard url.scheme?.lowercased() == "wushenmud" else { return }
        let host = (url.host ?? "").lowercased()
        if host == "ota" || url.path.lowercased().contains("ota") {
            // 立即先卸除后台音频与后台任务断言，确保即使当前未登录也不会阻碍系统覆盖安装
            isOTAPreparingInstall = true
            stopStateFlavorLoop()
            MudBackgroundKeepAlive.shared.suspendForOTAUpdate(seconds: 120)
            if sessionStage == .inWorld {
                selectedTab = .automation
            }
            if otaUpdateInfo.available && otaUpdateInfo.itmsUrl.hasPrefix("itms-services://") {
                triggerInAppOTAUpdate()
            } else if sessionStage == .inWorld && connectionPhase == .connected {
                pendingExternalOTATrigger = true
                sendCommand("ota", fromAutomation: true)
            }
        }
    }

    private func refreshActiveContextOnForeground() {
        guard sessionStage == .inWorld else { return }
        pruneExpiredBuffs()
        sendCommand("score", fromAutomation: true)
        sendCommand("cha", fromAutomation: true)
        if isShowingMasterSheet, let mid = activeMasterId, !mid.isEmpty {
            sendCommand("cha \(mid)", fromAutomation: true)
        }
        switch selectedTab {
        case .characterPack:
            sendCommand("pack", fromAutomation: true)
        case .market:
            sendCommand("pm list", fromAutomation: true)
        case .tasks:
            sendCommand("tasks", fromAutomation: true)
        case .mail:
            sendCommand("message", fromAutomation: true)
        case .cultivation:
            switch activeCultivationSubTab {
            case .meridian:
                sendCommand("jingmai", fromAutomation: true)
            case .zichuang:
                sendCommand("zichuang", fromAutomation: true)
            case .shibing:
                sendCommand("shibing", fromAutomation: true)
            }
        default:
            break
        }
    }

    private func resolveActiveWebSocketURL() -> URL? {
        let overrideStr = currentProfile.wsOverrideURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !overrideStr.isEmpty, let url = URL(string: overrideStr) {
            return url
        }
        let node = remoteNodes.first(where: { $0.id == selectedRemoteNodeId }) ?? remoteNodes.first
        if let node {
            return node.resolvedWebSocketURL(from: currentProfile)
        }
        if let webURL = URL(string: currentProfile.webBaseURL), let host = webURL.host {
            if webURL.scheme?.lowercased() == "https" {
                return URL(string: "wss://\(host)/ws")
            }
            return URL(string: "ws://\(host):31300")
        }
        return nil
    }

    // MARK: - 发送指令统一入口

    public func sendCommand(_ command: String, fromAutomation: Bool = false) {
        var trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if trimmed == "__relogin__" {
            Task {
                if let acc = savedAccounts.first(where: { $0.username == activeUsername }) {
                    await quickSwitchAccount(acc, enterLastRoleDirectly: true)
                } else {
                    logoutToAuth()
                }
            }
            return
        }
        // 拦截 Web 端本地伪指令（如新手引导 `_setting ...` / `_confirm ...` / `_close`），避免发往服务端产生「什么？」
        if trimmed.hasPrefix("_") {
            if trimmed.hasPrefix("_confirm ") {
                let inner = String(trimmed.dropFirst("_confirm ".count)).trimmingCharacters(in: .whitespaces)
                if !inner.isEmpty {
                    activeWarnToast = MudWarnToast(
                        rawContent: "请确认是否执行该操作：",
                        commands: [MudCommandButton(name: "确定执行", cmd: inner)]
                    )
                }
            } else if trimmed.hasPrefix("_setting ") {
                appendLogFrame("<HIC>已应用界面显示偏好。</HIC>")
            }
            return
        }
        // 尚未进入游戏世界时，仅允许登录/创角/删角握手指令发往服务端
        if sessionStage != .inWorld {
            let allowedPreLogin = trimmed.hasPrefix("login ") || trimmed.hasPrefix("createrole ") || trimmed.hasPrefix("delrole ")
            guard allowedPreLogin else { return }
        }
        // 在场景中点击如藏宝阁「告示牌(pm list)」内联指令时，直接打开坊市窗口
        if !fromAutomation && trimmed == "pm list" && selectedTab == .jianghu {
            selectedTab = .market
        }
        // 支持触发器或手动输入 `use 金创药` / `use jinchuang` 自动按物品名匹配背包实例 ID
        if trimmed.hasPrefix("use ") {
            let argPart = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            let tokens = argPart.split(separator: " ").map(String.init)
            if tokens.count == 1 {
                let targetToken = tokens[0]
                if !packItems.contains(where: { $0.id == targetToken }) {
                    let resolved = packItems.first(where: {
                        $0.plainName == targetToken || (targetToken.lowercased() == "jinchuang" && $0.plainName.contains("金创药"))
                    })
                    if let resolved {
                        trimmed = "use \(resolved.id)"
                    }
                }
            }
        }
        if !fromAutomation {
            automation.recordOutgoingCommandIfNeeded(trimmed)
        }
        wsClient.send(trimmed)
    }

    /// 自制神兵安全一键题名（单条原子指令 `rename <id> <新名称>`，无 `wait_input` 竞态死锁）
    public func renameCustomEquipment(itemId: String, newChineseName: String) {
        let trimmed = newChineseName.trimmingCharacters(in: .whitespacesAndNewlines)
        let regex = try? NSRegularExpression(pattern: "^[\\u4e00-\\u9fa5]{2,6}$")
        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        guard regex?.firstMatch(in: trimmed, range: range) != nil else {
            appendLogFrame("<HIR>神兵题名必须为 2~6 个纯汉字。</HIR>")
            return
        }
        sendCommand("rename \(itemId) \(trimmed)", fromAutomation: true)
    }

    public func dismissActiveSduiModal(skipCloseCmd: Bool = false) {
        guard let modal = activeSduiModal else { return }
        activeSduiModal = nil
        if !skipCloseCmd && !modal.closeCmd.isEmpty {
            sendCommand(modal.closeCmd, fromAutomation: true)
        }
        if modal.notifyClose {
            sendCommand("uiclose \(modal.id)", fromAutomation: true)
        }
    }

    private func loadCachedGuideBook() {
        guard let raw = UserDefaults.standard.data(forKey: guideBookCacheKey),
              let decoded = try? JSONDecoder().decode(MudServerGuideBook.self, from: raw) else {
            return
        }
        serverGuideBook = decoded
    }

    // MARK: - 入站数据帧路由（JSON5 结构包 vs 富文本日志流）

    public func handleInboundFrame(_ rawFrame: String) {
        let trimmed = rawFrame.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") {
            if let packet = try? JSON5Parser.parse(trimmed) {
                routeStructuredPacket(packet)
                return
            }
        }
        appendLogFrame(rawFrame)
    }

    private func appendLogFrame(
        _ rawText: String,
        commands: [MudCommandButton] = [],
        evaluateAutomation: Bool = true
    ) {
        let parsed = MudRichText.parse(rawText)
        let cleanPlain = parsed.plainText.trimmingCharacters(in: .whitespacesAndNewlines)

        // 实时捕获战报中的经验与潜能获取（如“你获得了1000点经验，1000点潜能。”）即时刷新顶/底栏潜能数值
        if evaluateAutomation {
            syncExpAndPotFromLogIfPresent(cleanPlain)
        }

        // 连续相同且无交互按钮的提示（如刷屏“这里不允许战斗。”“等级提升了！”）自动折叠计数 ×N
        if commands.isEmpty,
           parsed.inlineCommands.isEmpty,
           parsed.dividerTitle == nil,
           !cleanPlain.isEmpty,
           let lastIdx = logLines.indices.last,
           logLines[lastIdx].attachedCommands.isEmpty,
           logLines[lastIdx].parsed.inlineCommands.isEmpty,
           logLines[lastIdx].parsed.plainText.trimmingCharacters(in: .whitespacesAndNewlines) == cleanPlain {
            logLines[lastIdx].repeatCount += 1
            if autoScrollLog {
                logScrollRevision &+= 1
            } else {
                pausedUnreadLogCount += 1
            }
            if evaluateAutomation {
                detectInteractiveInputPrompt(plainText: parsed.plainText)
                automation.evaluateIncomingLog(plainText: parsed.plainText)
            }
            return
        }

        let entry = MudLogLine(
            id: nextLogId,
            rawText: rawText,
            parsed: parsed,
            attachedCommands: commands,
            timestamp: Date(),
            repeatCount: 1
        )
        nextLogId += 1
        logLines.append(entry)
        let activeCap = autoScrollLog ? maxLogCapacity : maxPausedLogCapacity
        if logLines.count > activeCap {
            logLines.removeFirst(logLines.count - activeCap)
        }
        if autoScrollLog {
            logScrollRevision &+= 1
        } else {
            pausedUnreadLogCount += 1
        }

        // 同步捕获洗练/熔炼控制台输出以便在锻造抽屉内实时展示（收到新面板表头时先清空旧快照，杜绝上下重复堆叠）
        if parsed.plainText.contains("洗练") || parsed.plainText.contains("熔炼") || parsed.plainText.contains("词条") || parsed.plainText.contains("元晶") || parsed.plainText.contains("═══") {
            if parsed.plainText.contains("═══") {
                forgeConsoleLines.removeAll()
            }
            forgeConsoleLines.append(entry)
            if forgeConsoleLines.count > 24 {
                forgeConsoleLines.removeFirst(forgeConsoleLines.count - 24)
            }
        }

        if evaluateAutomation {
            detectInteractiveInputPrompt(plainText: parsed.plainText)
            automation.evaluateIncomingLog(plainText: parsed.plainText)
        }
    }

    private func stopStateFlavorLoop() {
        stateFlavorTask?.cancel()
        stateFlavorTask = nil
        activeStateRollingDesc = ""
    }

    private func startStateFlavorLoop(descriptions: [String], intervalMs: Int) {
        stopStateFlavorLoop()
        let cleanList = descriptions
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cleanList.isEmpty else { return }
        activeStateRollingDesc = cleanList[0]
        let clampedMs = max(2000, min(60000, intervalMs))
        let sleepNs = UInt64(clampedMs) * 1_000_000

        stateFlavorTask = Task { @MainActor [weak self] in
            var lastPicked = ""
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: sleepNs)
                guard !Task.isCancelled, let self else { break }
                guard self.activityState != nil else { break }
                guard self.sessionStage == .inWorld,
                      self.connectionPhase == .connected,
                      !self.isDead,
                      !self.inCombat,
                      !self.isSceneInBackground else {
                    continue
                }
                let pool = cleanList.count > 1 ? cleanList.filter { $0 != lastPicked } : cleanList
                if let chosen = (pool.randomElement() ?? cleanList.randomElement()) {
                    lastPicked = chosen
                    self.activeStateRollingDesc = chosen
                    self.appendLogFrame(chosen, evaluateAutomation: false)
                }
            }
        }
    }

    // MARK: - 26 类顶层数据包分发

    private func routeStructuredPacket(_ data: MudJSONValue) {
        let type = data["type"].stringValue
        switch type {
        case "roles":
            let list = (data["roles"].array ?? []).compactMap { item -> MudRoleSummary? in
                let id = item["id"].stringValue
                guard !id.isEmpty else { return nil }
                return MudRoleSummary(
                    id: id,
                    name: item["name"].stringValue,
                    title: MudRichText.stripAllTags(item["title"].string ?? "普通百姓")
                )
            }
            availableRoles = list
            sessionStage = .roleSelection

        case "login":
            playerId = data["id"].stringValue
            realmLevel = max(0, min(6, data["level"].intValue))
            userLevel = max(0, data["user_level"].intValue)
            // 热重连时先清空旧持续状态/战斗态，随后由服务端 check_state 实时覆盖最新状态
            activityState = nil
            inCombat = false
            isDead = false
            if let settingObj = data["setting"].object {
                var dict: [String: String] = [:]
                for (k, v) in settingObj {
                    dict[k] = v.stringValue
                }
                serverSettings = dict
            }
            wsClient.bindActiveRoleForHotRelogin(playerId)
            sessionStage = .inWorld
            UIApplication.shared.isIdleTimerDisabled = keepScreenAwake
            MudBackgroundKeepAlive.shared.updatePersistentState(shouldKeepAlive: keepBackgroundOnline)
            // 初始化/重连拉取动作栏、背包、属性、已学武功、历练与飞鸽信箱摘要
            sendCommand("actions", fromAutomation: true)
            sendCommand("pack", fromAutomation: true)
            sendCommand("score", fromAutomation: true)
            sendCommand("cha", fromAutomation: true)
            sendCommand("tasks", fromAutomation: true)
            sendCommand("message", fromAutomation: true)
            sendCommand("ota", fromAutomation: true)
            let cachedGuideVer = serverGuideBook?.version ?? ""
            sendCommand(cachedGuideVer.isEmpty ? "uiver 2" : "uiver 2 \(cachedGuideVer)", fromAutomation: true)

        case "loginerror":
            let msg = MudRichText.stripAllTags(data["msg"].string ?? "登录会话已失效，请重新登录")
            authErrorMessage = msg
            if sessionStage != .inWorld {
                sessionStage = .unauthenticated
            } else {
                appendLogFrame("<HIR>\(msg)</HIR>")
            }

        case "regist":
            roleCreationError = data["result"].string ?? "角色创建失败"

        case "deleterole":
            if data["result"].boolValue {
                let removedId = data["id"].stringValue
                availableRoles.removeAll { $0.id == removedId }
            } else if let msg = data["message"].string {
                roleCreationError = msg
            }

        case "levelup":
            realmLevel = max(0, min(6, data["level"].intValue))
            WuxiaHaptics.notify(.success)
            sendCommand("score", fromAutomation: true)
            sendCommand("cha", fromAutomation: true)

        case "cross":
            let sid = data["sid"].stringValue
            let pid = data["pid"].stringValue
            if let url = resolveActiveWebSocketURL(), !sid.isEmpty, !pid.isEmpty {
                wsClient.connect(url: url, u: activeCertU, p: activeCertP, roleIdForHotRelogin: pid, crossServerId: sid)
            }

        case "room":
            let newPath = data["path"].stringValue
            if !roomPath.isEmpty && !newPath.isEmpty && newPath != roomPath {
                activeEntitySheet = nil
                if isShowingVendorSheet {
                    isShowingVendorSheet = false
                }
                if isShowingMasterSheet && (activeMasterId != nil || activeInspectNpcId != nil) {
                    isShowingMasterSheet = false
                }
                if isShowingTradeSheet {
                    isShowingTradeSheet = false
                }
                if isShowingFollowerPackSheet {
                    isShowingFollowerPackSheet = false
                }
            }
            roomPath = newPath
            roomName = MudRichText.stripAllTags(data["name"].stringValue)
            roomRawDesc = data["desc"].stringValue
            let parsedDesc = MudRichText.parse(roomRawDesc)
            roomInlineCommands = parsedDesc.inlineCommands
            roomCommands = parseCommandButtons(data["commands"])
            if isShowingShenxingSheet && !newPath.isEmpty && shenxingSyncedPath != newPath {
                sendCommand("shenxing", fromAutomation: true)
            }

        case "exits":
            var map: [String: String] = [:]
            if let dict = data["items"].object {
                for (dir, targetName) in dict {
                    map[dir] = MudRichText.stripAllTags(targetName.stringValue)
                }
            }
            roomExits = map

        case "items":
            var entities: [MudRoomEntity] = []
            for raw in data["items"].array ?? [] {
                if let entity = parseRoomEntity(raw) {
                    entities.append(entity)
                    if entity.id == playerId {
                        syncSelfVitalsFromEntity(entity)
                    }
                }
            }
            roomEntities = entities

        case "itemadd":
            if var entity = parseRoomEntity(data) {
                if let idx = roomEntities.firstIndex(where: { $0.id == entity.id }) {
                    let old = roomEntities[idx]
                    if data["m"].isNull { entity.isMaster = old.isMaster }
                    if data["f"].isNull { entity.isFollower = old.isFollower }
                    if data["l"].isNull { entity.isTrader = old.isTrader }
                    if data["o"].isNull && data["hp"].isNull { entity.isGroundObject = old.isGroundObject }
                    if data["qtarget"].isNull {
                        entity.questOwnerId = old.questOwnerId
                        entity.questTag = old.questTag
                    }
                    if data["wboss"].isNull { entity.worldBossLevel = old.worldBossLevel }
                    if data["hostile"].isNull { entity.isHostileInvader = old.isHostileInvader }
                    roomEntities[idx] = entity
                } else {
                    roomEntities.append(entity)
                }
            }

        case "itemremove":
            let targetId = data["id"].stringValue
            roomEntities.removeAll { $0.id == targetId }
            if activeEntitySheet?.id == targetId {
                activeEntitySheet = nil
            }
            if isShowingVendorSheet && vendorSellerId == targetId {
                isShowingVendorSheet = false
            }
            if isShowingMasterSheet && (activeMasterId == targetId || activeInspectNpcId == targetId) {
                isShowingMasterSheet = false
            }
            if isShowingTradeSheet && tradeTargetId == targetId {
                isShowingTradeSheet = false
            }
            if isShowingFollowerPackSheet && followerPackOwnerId == targetId {
                isShowingFollowerPackSheet = false
            }

        case "item":
            let targetId = data["id"].stringValue
            let fallbackTitle = targetId.isEmpty ? "场景物件" : "江湖人物"
            let name = roomEntities.first(where: { $0.id == targetId })?.rawName ?? data["name"].string ?? fallbackTitle
            inspectedEntityEquipDesc = nil
            activeEntitySheet = MudEntityDetail(
                id: targetId,
                rawName: name,
                rawDesc: data["desc"].stringValue,
                commands: parseCommandButtons(data["commands"])
            )

        case "cmds":
            let cmds = parseCommandButtons(data["items"])
            latestContextCommands = cmds
            if !cmds.isEmpty {
                let recentPrompt = logLines.last?.rawText ?? "请选择下一步操作："
                appendLogFrame("<HIY>请选择下一步操作：</HIY>", commands: cmds)
                logScrollRevision &+= 1
                // 若当前正打开 NPC 交互抽屉（如押镖目标附加「交镖银」按钮），直接并入当前抽屉按钮列表
                if let detail = activeEntitySheet {
                    var merged = detail.commands
                    for c in cmds where !merged.contains(where: { $0.cmd == c.cmd }) {
                        merged.append(c)
                    }
                    activeEntitySheet = MudEntityDetail(
                        id: detail.id,
                        rawName: detail.rawName,
                        rawDesc: detail.rawDesc,
                        commands: merged
                    )
                }
                let isForgeCmd = cmds.allSatisfy { $0.cmd.hasPrefix("xilian ") || $0.cmd.hasPrefix("ronglian ") }
                if let bannerText = pendingConfirmBannerText {
                    pendingConfirmBannerText = nil
                    activeWarnToast = MudWarnToast(rawContent: bannerText, commands: cmds)
                } else if !isForgeCmd && (selectedTab != .jianghu || !autoScrollLog || cmds.contains(where: {
                    $0.cmd.hasPrefix("team reply ") || $0.cmd.hasPrefix("fight ") || $0.cmd.hasPrefix("sbook ") ||
                    $0.name.contains("确定") || $0.name.contains("同意") || $0.name.contains("接受") || $0.name.contains("进入副本")
                })) {
                    let promptText = recentPrompt.contains("请选择下一步操作") ? "请选择下一步操作：" : recentPrompt
                    activeWarnToast = MudWarnToast(rawContent: promptText, commands: cmds)
                }
            }

        case "sc":
            let targetId = data["id"].stringValue
            if targetId == playerId || playerId.isEmpty {
                if let hp = data["hp"].int { playerHp = hp }
                if let maxHp = data["max_hp"].int, maxHp > 0 { playerMaxHp = maxHp }
                if let mp = data["mp"].int { playerMp = mp }
                if let maxMp = data["max_mp"].int, maxMp > 0 { playerMaxMp = maxMp }
            }
            if let idx = roomEntities.firstIndex(where: { $0.id == targetId }) {
                if let hp = data["hp"].int { roomEntities[idx].hp = hp }
                if let maxHp = data["max_hp"].int, maxHp > 0 { roomEntities[idx].maxHp = maxHp }
                if let mp = data["mp"].int { roomEntities[idx].mp = mp }
                if let maxMp = data["max_mp"].int, maxMp > 0 { roomEntities[idx].maxMp = maxMp }
            }

        case "status":
            applyBuffMutation(data)

        case "buff_detail":
            applyBuffDetailPacket(data)

        case "combat":
            if data["start"].boolValue {
                inCombat = true
                WuxiaHaptics.mediumImpact()
            } else if data["end"].boolValue {
                inCombat = false
            }

        case "actions":
            parseActionsPacket(data["actions"])
            updateCombatSkills(from: data["skills"])

        case "perform":
            if data["refresh"].boolValue {
                sendCommand("actions", fromAutomation: true)
            } else {
                updateCombatSkills(from: data["skills"])
            }

        case "dispfm":
            applySkillCooldown(data)

        case "changepfm":
            let sid = normalizeSkillActionId(data["id"].stringValue)
            let deltaMs = data["time"].intValue
            if let idx = combatSkillSlots.firstIndex(where: { $0.id == sid }),
               let curEnd = combatSkillSlots[idx].cooldownEndAt {
                combatSkillSlots[idx].cooldownEndAt = curEnd.addingTimeInterval(Double(deltaMs) / 1000.0)
            }

        case "clearDistime":
            let sid = normalizeSkillActionId(data["id"].stringValue)
            if sid.isEmpty || sid == "all" {
                for idx in combatSkillSlots.indices {
                    combatSkillSlots[idx].cooldownEndAt = nil
                }
            } else if let idx = combatSkillSlots.firstIndex(where: { $0.id == sid }) {
                combatSkillSlots[idx].cooldownEndAt = nil
            }

        case "addAction":
            let itemId = data["id"].stringValue
            guard !itemId.isEmpty else { break }
            let rawName = data["name"].stringValue
            let slot = MudSkillActionSlot(
                id: itemId,
                rawName: rawName,
                plainName: MudRichText.stripAllTags(rawName),
                baseCooldownMs: data["distime"].intValue,
                cooldownEndAt: nil,
                cooldownTotalMs: max(500, data["distime"].intValue),
                isQuickItem: true
            )
            if let idx = quickItemSlots.firstIndex(where: { $0.id == itemId }) {
                quickItemSlots[idx] = slot
            } else {
                quickItemSlots.append(slot)
            }

        case "removeAction":
            let itemId = data["id"].stringValue
            quickItemSlots.removeAll { $0.id == itemId }
            generalActions.removeAll { $0.cmd == "use \(itemId)" || $0.cmd == itemId }

        case "disobj":
            let itemId = data["id"].stringValue
            if data["remove"].boolValue {
                quickItemSlots.removeAll { $0.id == itemId }
                generalActions.removeAll { $0.cmd == "use \(itemId)" || $0.cmd == itemId }
            } else if let idx = quickItemSlots.firstIndex(where: { $0.id == itemId }) {
                let timeMs = data["time"].intValue
                if timeMs > 0 {
                    quickItemSlots[idx].cooldownTotalMs = max(timeMs, quickItemSlots[idx].baseCooldownMs)
                    quickItemSlots[idx].cooldownEndAt = Date().addingTimeInterval(Double(timeMs) / 1000.0)
                }
            }

        case "state":
            if let stateTitle = data["state"].string, !stateTitle.isEmpty {
                var descs: [String] = []
                if let arr = data["desc"].array {
                    descs = arr.compactMap { $0.string }.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                } else if let single = data["desc"].string, !single.isEmpty {
                    descs = [single]
                }
                let intervalMs = data["interval"].int ?? 5000
                activityState = MudActivityState(
                    title: MudRichText.stripAllTags(stateTitle),
                    descriptions: descs,
                    noStop: data["no_stop"].boolValue,
                    commands: parseCommandButtons(data["commands"])
                )
                startStateFlavorLoop(descriptions: descs, intervalMs: intervalMs)
            } else {
                let wasBusy = activityState != nil
                stopStateFlavorLoop()
                activityState = nil
                if !meridianState.rushingId.isEmpty {
                    meridianState.rushingId = ""
                }
                if wasBusy {
                    requestThrottledScoreSync(force: true)
                }
            }

        case "die":
            if data["relive"].boolValue {
                if isDead {
                    isDead = false
                    deathReliveCommands = []
                    playerBuffs.removeAll { $0.isDownside }
                    requestThrottledScoreSync(force: true)
                } else {
                    isDead = false
                    deathReliveCommands = []
                }
            } else {
                stopStateFlavorLoop()
                isDead = true
                let cmds = parseCommandButtons(data["commands"])
                deathReliveCommands = cmds.isEmpty
                    ? [MudCommandButton(name: "去武庙复活", cmd: "relive")]
                    : cmds
                WuxiaHaptics.notify(.warning)
            }

        case "warn":
            handleUiToastPacket(data, isLegacyWarn: true)

        case "ui_toast":
            handleUiToastPacket(data, isLegacyWarn: false)

        case "ui_nav":
            handleUiNavPacket(data)

        case "ui_prompt":
            handleUiPromptPacket(data)

        case "ui_action":
            handleUiActionPacket(data)

        case "ui_modal":
            let incoming = MudSduiModal.parse(from: data)
            let isSameModal = (activeSduiModal?.id == incoming.id)
            activeSduiModal = incoming
            if !isSameModal {
                WuxiaHaptics.lightTap()
            }
            if incoming.autoDismissMs > 0 {
                let targetId = incoming.id
                let delayNs = UInt64(max(1000, min(incoming.autoDismissMs, 30000))) * 1_000_000
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: delayNs)
                    if self?.activeSduiModal?.id == targetId {
                        self?.dismissActiveSduiModal()
                    }
                }
            }

        case "ui_patch":
            let targetId = data["id"].stringValue
            if data["close"].boolValue {
                if activeSduiModal != nil && (targetId.isEmpty || activeSduiModal?.id == targetId) {
                    activeSduiModal = nil
                }
            } else if var current = activeSduiModal, (targetId.isEmpty || current.id == targetId) {
                current.applyPatch(data)
                activeSduiModal = current
            }

        case "ui_hud":
            if let railArr = data["rail_buttons"].array {
                hudExtraRailButtons = railArr.enumerated().compactMap { idx, item in
                    MudSduiHudButton.parse(from: item, fallbackIndex: idx)
                }
            }
            if let badgeObj = data["rail_badges"].object {
                var nextBadges: [String: Int] = [:]
                for (k, v) in badgeObj {
                    nextBadges[k] = v.intValue
                }
                hudRailBadges = nextBadges
            }
            if let dockObj = data["dock_badges"].object {
                var nextDock: [String: Int] = [:]
                for (k, v) in dockObj {
                    nextDock[k] = v.intValue
                }
                hudDockBadges = nextDock
            }
            if let pillsArr = data["action_pills"].array {
                hudActionPills = pillsArr.enumerated().compactMap { idx, item in
                    MudSduiHudButton.parse(from: item, fallbackIndex: idx)
                }
            }
            if let linksArr = data["pack_links"].array {
                hudPackLinks = linksArr.enumerated().compactMap { idx, item in
                    MudSduiButton.parse(from: item, fallbackIndex: idx)
                }
            }

        case "guide_data":
            if let book = MudServerGuideBook.parse(from: data) {
                serverGuideBook = book
                if let encoded = try? JSONEncoder().encode(book) {
                    UserDefaults.standard.set(encoded, forKey: guideBookCacheKey)
                }
            }

        case "msg":
            let ch = data["ch"].string ?? "chat"
            var rawSender = MudRichText.stripAllTags(data["name"].stringValue)
            if ch == "rumor" && rawSender.isEmpty {
                rawSender = "某人"
            }
            let rawFam = MudRichText.stripAllTags(data["fam"].stringValue)
            let srvPrefix = MudRichText.stripAllTags(data["server"].stringValue)
            let displayFam = srvPrefix.isEmpty ? rawFam : (rawFam.isEmpty ? srvPrefix : "\(srvPrefix)·\(rawFam)")
            let chat = MudChatMessage(
                channel: ch,
                senderName: rawSender,
                senderUid: data["uid"].stringValue,
                rawContent: data["content"].stringValue,
                realmLevel: data["lv"].intValue,
                familyName: displayFam,
                timestamp: Date()
            )
            chatMessages.append(chat)
            if chatMessages.count > 200 {
                chatMessages.removeFirst(chatMessages.count - 200)
            }
            saveRecentChatCache()
            unreadChatCount += 1

        case "map":
            areaMapPath = data["path"].stringValue
            areaMapNodes = (data["map"].array ?? []).map { item in
                let pos = item["p"].array ?? item["pos"].array ?? []
                return MudMapNode(
                    id: item["id"].stringValue,
                    rawName: item["n"].stringValue,
                    plainName: MudRichText.stripAllTags(item["n"].stringValue),
                    x: pos.count > 0 ? pos[0].intValue : 0,
                    y: pos.count > 1 ? pos[1].intValue : 0,
                    exits: (item["exits"].array ?? []).compactMap { $0.string }
                )
            }

        case "updatemap":
            let nodeId = data["id"].stringValue
            if nodeId.isEmpty {
                areaMapNodes = []
                break
            }
            let pos = data["p"].array ?? data["pos"].array ?? []
            let existingExits = areaMapNodes.first(where: { $0.id == nodeId })?.exits ?? []
            let parsedExits = (data["exits"].array ?? []).compactMap { $0.string }
            let node = MudMapNode(
                id: nodeId,
                rawName: data["n"].stringValue,
                plainName: MudRichText.stripAllTags(data["n"].stringValue),
                x: pos.count > 0 ? pos[0].intValue : 0,
                y: pos.count > 1 ? pos[1].intValue : 0,
                exits: parsedExits.isEmpty ? existingExits : parsedExits
            )
            if let idx = areaMapNodes.firstIndex(where: { $0.id == nodeId }) {
                areaMapNodes[idx] = node
            } else {
                areaMapNodes.append(node)
            }

        case "pm":
            handleAuctionDialog(data)

        case "reload_pack":
            sendCommand("pack", fromAutomation: true)

        case "dialog":
            handleDialogPacket(data)

        default:
            break
        }
    }

    // MARK: - 18 类 `dialog` 子协议分发

    private func handleDialogPacket(_ data: MudJSONValue) {
        let dialogName = data["dialog"].stringValue
        if handleUniversalDialogNavigation(dialogName: dialogName, data: data) {
            return
        }
        switch dialogName {
        case "pack":
            handlePackDialog(data, isFollower: false)
        case "pack2":
            handlePackDialog(data, isFollower: true)
        case "trade":
            let tid = data["target"].stringValue
            let tname = MudRichText.stripAllTags(data["name"].string ?? "江湖人物")
            if !tid.isEmpty {
                tradeTargetId = tid
                tradeTargetName = tname
                activeEntitySheet = nil
                sendCommand("pack", fromAutomation: true)
                isShowingTradeSheet = true
            }
        case "list":
            handleListDialog(data)
        case "pm":
            handleAuctionDialog(data)
        case "shop":
            handleMallShopDialog(data)
        case "score":
            handleScoreDialog(data)
        case "skills":
            handleSkillsDialog(data, isMasterMode: false)
        case "master":
            handleSkillsDialog(data, isMasterMode: true)
        case "npc_equip":
            let desc = data["desc"].stringValue
            if !desc.isEmpty {
                inspectedEntityEquipDesc = desc
            }
        case "jingmai":
            handleMeridianDialog(data)
        case "shibing":
            handleShibingDialog(data)
        case "zichuang":
            handleZichuangDialog(data)
        case "ota":
            handleOTADialog(data)
        case "gm_audit":
            handleGMAuditDialog(data)
        case "tasks":
            if let itemId = data["id"].string, !itemId.isEmpty {
                let newState = data["state"].intValue
                if newState > 0 {
                    let existing = tasks.first(where: { $0.id == itemId })
                    let rawTitle = data["title"].string ?? existing?.rawTitle ?? ""
                    let rawDesc = data["desc"].string ?? existing?.rawDesc ?? ""
                    let updated = MudTaskEntry(
                        id: itemId,
                        rawTitle: rawTitle,
                        plainTitle: MudRichText.stripAllTags(rawTitle),
                        rawDesc: rawDesc,
                        state: newState
                    )
                    if let idx = tasks.firstIndex(where: { $0.id == itemId }) {
                        tasks[idx] = updated
                    } else {
                        tasks.append(updated)
                    }
                } else {
                    tasks.removeAll { $0.id == itemId }
                }
                // 领奖后可能解锁或推进其他关联任务，静默拉取一次全量快照保持列表完整
                sendCommand("tasks", fromAutomation: true)
            } else if let arr = data["items"].array {
                tasks = arr.compactMap { item in
                    let id = item["id"].stringValue
                    guard !id.isEmpty else { return nil }
                    let rawTitle = item["title"].stringValue
                    return MudTaskEntry(
                        id: id,
                        rawTitle: rawTitle,
                        plainTitle: MudRichText.stripAllTags(rawTitle),
                        rawDesc: item["desc"].stringValue,
                        state: item["state"].int ?? 1
                    )
                }
            }
        case "events":
            if data["close"].boolValue {
                if selectedTab == .tasks {
                    selectedTab = .jianghu
                }
                sendCommand("events", fromAutomation: true)
                return
            }
            if data["add"].intValue != 0 || data["update"].intValue != 0 {
                hasUnreadEventBadge = true
                sendCommand("events", fromAutomation: true)
            } else if data["finish"].intValue != 0 || data["finish"].boolValue {
                sendCommand("events", fromAutomation: true)
            }
            if let arr = data["items"].array {
                hasUnreadEventBadge = false
                events = arr.compactMap { tuple in
                    guard let cols = tuple.array, cols.count >= 3 else { return nil }
                    return MudEventEntry(
                        id: cols[0].stringValue,
                        rawTitle: cols[1].stringValue,
                        rawDesc: cols[2].stringValue,
                        grade: cols.count > 3 ? cols[3].intValue : 0,
                        endTimeMs: cols.count > 4 ? cols[4].intValue : 0,
                        buttonLabel: cols.count > 5 ? cols[5].stringValue : ""
                    )
                }
            }
        case "message":
            handleMailMessageDialog(data)
        case "team":
            if data["dismiss"].boolValue {
                teamMembers = []
            } else if let rem = data["remove"].string {
                teamMembers.removeAll { $0.id == rem }
            } else if let arr = data["items"].array {
                teamMembers = arr.map { ($0["id"].stringValue, MudRichText.stripAllTags($0["name"].stringValue)) }
            }
        case "relation":
            handleRelationDialog(data)
        case "party":
            handlePartyDialog(data)
        case "jh":
            handleJhDialog(data)
        case "shenxing":
            handleShenxingDialog(data)
        case "stats":
            handleStatsDialog(data)
        default:
            break
        }
    }

    // MARK: - 背包与穿戴增量同步

    private func handlePackDialog(_ data: MudJSONValue, isFollower: Bool) {
        if data["refresh"].boolValue {
            sendCommand("pack", fromAutomation: true)
            return
        }
        if isFollower {
            if let fid = data["id"].string, let fname = data["name"].string, data["items"].array != nil {
                followerPackOwnerId = fid
                followerPackOwnerName = MudRichText.stripAllTags(fname)
            }
        } else if isShowingFollowerPackSheet, data["items"].array == nil, data["desc"].string == nil, data["jldesc"].string == nil, data["xqdesc"].string == nil {
            // 随从背包打开期间，若收到涉及随从物品的增量包则自动重拉随从与主背包，避免误改主角色穿戴
            if let tid = data["id"].string,
               followerPackItems.contains(where: { $0.id == tid }) || followerEquippedSlots.values.contains(where: { $0.id == tid }) {
                if let fid = followerPackOwnerId {
                    sendCommand("pack \(fid)", fromAutomation: true)
                }
                return
            }
            if data["uneq"].int != nil, let fid = followerPackOwnerId {
                sendCommand("pack \(fid)", fromAutomation: true)
                sendCommand("pack", fromAutomation: true)
                return
            }
        }

        // 物品详情 / 精炼 / 镶嵌子状态
        if let inspectId = data["id"].string, data["desc"].string != nil {
            inspectedPackItem = MudInspectItemDetail(
                id: inspectId,
                fromSource: data["from"].string ?? "item",
                rawDesc: data["desc"].stringValue,
                commands: parseCommandButtons(data["commands"]),
                jinglianDesc: nil,
                xiangqianDesc: nil,
                inlayStones: []
            )
            return
        }
        if let jlId = data["id"].string, let jlDesc = data["jldesc"].string {
            if inspectedPackItem?.id == jlId {
                inspectedPackItem?.jinglianDesc = jlDesc
            } else {
                inspectedPackItem = MudInspectItemDetail(
                    id: jlId, fromSource: "item", rawDesc: jlDesc, commands: [], jinglianDesc: jlDesc, xiangqianDesc: nil, inlayStones: []
                )
            }
            return
        }
        if let xqId = data["id"].string, let xqDesc = data["xqdesc"].string {
            let stones = (data["stones"].array ?? []).map {
                MudCommandButton(name: MudRichText.stripAllTags($0["name"].stringValue), cmd: $0["id"].stringValue)
            }
            if inspectedPackItem?.id == xqId {
                inspectedPackItem?.xiangqianDesc = xqDesc
                inspectedPackItem?.inlayStones = stones
            } else {
                inspectedPackItem = MudInspectItemDetail(
                    id: xqId, fromSource: "item", rawDesc: xqDesc, commands: [], jinglianDesc: nil, xiangqianDesc: xqDesc, inlayStones: stones
                )
            }
            return
        }

        // 全量加载
        if let itemsArr = data["items"].array {
            let parsedItems = itemsArr.compactMap { $0.array }.compactMap(MudPackItem.fromTuple)
            var parsedEqs: [Int: MudEquippedSlotItem] = [:]
            if let eqsArr = data["eqs"].array {
                for (slotIdx, eqVal) in eqsArr.enumerated() {
                    if let tuple = eqVal.array, tuple.count >= 2 {
                        let rawName = tuple[0].stringValue
                        let eqId = tuple[1].stringValue
                        if !eqId.isEmpty {
                            parsedEqs[slotIdx] = MudEquippedSlotItem(
                                slotIndex: slotIdx,
                                id: eqId,
                                rawName: rawName,
                                plainName: MudRichText.stripAllTags(rawName),
                                grade: tuple.count > 2 ? tuple[2].intValue : 0,
                                canUse: tuple.count > 3 ? tuple[3].boolValue : false,
                                isLocked: tuple.count > 4 ? tuple[4].boolValue : false
                            )
                        }
                    }
                }
            }
            if isFollower {
                followerPackItems = parsedItems
                followerEquippedSlots = parsedEqs
                if let m = data["money"].int { followerPackMoney = m }
                if let maxC = data["max_item_count"].int { followerPackMaxCapacity = maxC }
                activeEntitySheet = nil
                isShowingFollowerPackSheet = true
            } else {
                packItems = parsedItems
                equippedSlots = parsedEqs
                if let m = data["money"].int { copperMoney = m }
                if let eg = data["eq_group"].int { activeEqGroup = eg }
                if let maxC = data["max_item_count"].int { maxPackCapacity = maxC }
            }
            return
        }

        // 增量同步（仅主背包或随从背包）
        if !isFollower {
            if let m = data["money"].int { copperMoney = m }
            if let eg = data["eq_group"].int {
                activeEqGroup = eg
                sendCommand("pack", fromAutomation: true)
                requestThrottledScoreSync(force: true)
            }
            if let maxC = data["max_item_count"].int { maxPackCapacity = maxC }
        }

        // 穿戴 / 卸下增量
        if let eqSlot = data["eq"].int, let itemId = data["id"].string {
            var items = isFollower ? followerPackItems : packItems
            var eqs = isFollower ? followerEquippedSlots : equippedSlots
            if let idx = items.firstIndex(where: { $0.id == itemId }) {
                let item = items.remove(at: idx)
                eqs[eqSlot] = MudEquippedSlotItem(
                    slotIndex: eqSlot,
                    id: item.id,
                    rawName: item.rawName,
                    plainName: item.plainName,
                    grade: item.grade,
                    canUse: item.canUse,
                    isLocked: item.isLocked
                )
            }
            if isFollower {
                followerPackItems = items; followerEquippedSlots = eqs
            } else {
                packItems = items; equippedSlots = eqs
                requestThrottledScoreSync(force: false)
            }
            return
        }

        if let uneqSlot = data["uneq"].int {
            if isFollower {
                followerEquippedSlots.removeValue(forKey: uneqSlot)
                if let fid = followerPackOwnerId {
                    sendCommand("pack \(fid)", fromAutomation: true)
                }
            } else {
                if let itemId = data["id"].string, !itemId.isEmpty,
                   let curEq = equippedSlots[uneqSlot], curEq.id != itemId {
                    return
                }
                equippedSlots.removeValue(forKey: uneqSlot)
                sendCommand("pack", fromAutomation: true)
                requestThrottledScoreSync(force: false)
            }
            return
        }

        if let targetId = data["id"].string {
            var items = isFollower ? followerPackItems : packItems
            var eqs = isFollower ? followerEquippedSlots : equippedSlots

            if let remCount = data["remove"].int {
                if let idx = items.firstIndex(where: { $0.id == targetId }) {
                    items[idx].count -= remCount
                    if items[idx].count <= 0 {
                        items.remove(at: idx)
                    }
                }
            } else if let lockedVal = data["locked"].int, data["name"].string == nil {
                let locked = lockedVal != 0
                if let idx = items.firstIndex(where: { $0.id == targetId }) {
                    items[idx].isLocked = locked
                }
                for (k, v) in eqs where v.id == targetId {
                    var copy = v
                    copy.isLocked = locked
                    eqs[k] = copy
                }
            } else if let rawName = data["name"].string {
                let count = data["count"].int ?? 1
                if let idx = items.firstIndex(where: { $0.id == targetId }) {
                    items[idx].rawName = rawName
                    items[idx].plainName = MudRichText.stripAllTags(rawName)
                    items[idx].count = count
                    if let g = data["grade"].int { items[idx].grade = g }
                    if let v = data["value"].int { items[idx].value = v }
                    if let cc = data["can_combine"].int { items[idx].combineCount = cc }
                    if let l = data["locked"].bool { items[idx].isLocked = l }
                } else {
                    let tuple: [MudJSONValue] = [
                        .string(rawName),
                        .string(targetId),
                        .int(count),
                        data["grade"],
                        data["unit"],
                        data["value"],
                        data["can_eq"],
                        data["can_use"],
                        data["can_study"],
                        data["can_open"],
                        data["can_combine"],
                        data["locked"],
                        data["otype"],
                        data["is_custom"],
                        data["use_label"],
                        data["action_cmd"],
                        data["action_style"]
                    ]
                    if let added = MudPackItem.fromTuple(tuple) {
                        items.insert(added, at: 0)
                        // `items_changed` 增量包不含 `otype` 与 `is_custom`，对装备/宝石/材料自动补拉一次完整背包校准分类与自制标记
                        if !isFollower && data["otype"].int == nil && (added.canEquip || (!added.canUse && !added.canStudy)) {
                            sendCommand("pack", fromAutomation: true)
                        }
                    }
                }
            }

            if isFollower {
                followerPackItems = items; followerEquippedSlots = eqs
            } else {
                packItems = items; equippedSlots = eqs
            }
        }
    }

    // MARK: - 商店 / 仓库 / 拍卖 / 商城 / 属性 / 武学 / 信箱 / 社交 / 江湖 / 排行

    private func handleListDialog(_ data: MudJSONValue) {
        if let inspectId = data["id"].string, let desc = data["desc"].string {
            inspectedPackItem = MudInspectItemDetail(
                id: inspectId,
                fromSource: data["from"].string ?? (vendorSellerId ?? "store"),
                rawDesc: desc,
                commands: parseCommandButtons(data["commands"]),
                jinglianDesc: nil,
                xiangqianDesc: nil,
                inlayStones: []
            )
            return
        }

        if let sellArr = data["selllist"].array {
            vendorTitle = MudRichText.stripAllTags(data["title"].string ?? "商铺")
            vendorSellerId = data["seller"].string
            if let jg = data["jungong"].int {
                vendorCurrencyUnit = "军功"
                vendorCurrencyHint = "当前襄阳军功：\(jg)"
            } else if let gj = data["gongji"].int {
                vendorCurrencyUnit = "功绩"
                vendorCurrencyHint = "当前门派功绩：\(gj)"
            } else if let yy = data["yaoyuan"].int {
                vendorCurrencyUnit = "妖元"
                vendorCurrencyHint = "当前妖元：\(yy)"
            } else if let mv = data["mvalue"].int, let mt = data["mtype"].string {
                let cleanType = MudRichText.stripAllTags(mt)
                vendorCurrencyUnit = cleanType
                vendorCurrencyHint = "当前\(cleanType)：\(mv)"
            } else {
                vendorCurrencyUnit = nil
                vendorCurrencyHint = nil
            }
            vendorItems = sellArr.compactMap { row -> MudVendorEntry? in
                guard let cols = row.array, cols.count >= 2 else { return nil }
                let rawName = cols[0].stringValue
                return MudVendorEntry(
                    id: cols[1].stringValue,
                    rawName: rawName,
                    plainName: MudRichText.stripAllTags(rawName),
                    stockCount: cols.count > 2 ? cols[2].intValue : -1,
                    grade: cols.count > 3 ? cols[3].intValue : 0,
                    unit: cols.count > 4 ? (cols[4].string ?? "件") : "件",
                    price: cols.count > 5 ? cols[5].intValue : 0
                )
            }
            activeEntitySheet = nil
            isShowingVendorSheet = true
            sendCommand("pack", fromAutomation: true)
        } else if let storeArr = data["stores"].array {
            warehouseItems = storeArr.compactMap { $0.array }.compactMap(MudPackItem.fromTuple)
            if let sum = data["sum"].int { warehouseUsedCount = sum }
            if let maxS = data["max_store_count"].int { warehouseMaxCount = maxS }
        } else {
            // 仓库存取增量 (`store` 存入 > 0 / `qu` 取出 < 0)
            if data["store"].int != nil {
                if let sum = data["sum"].int { warehouseUsedCount = sum }
                sendCommand("pack", fromAutomation: true)
                let reloadStoreCmd = warehouseMaxCount > 200 ? "store \(warehouseCategory)" : "store"
                sendCommand(reloadStoreCmd, fromAutomation: true)
            }
            // 商铺限购库存扣减增量 (`sell`)
            if let soldCount = data["sell"].int, let itemId = data["id"].string,
               let idx = vendorItems.firstIndex(where: { $0.id == itemId }),
               vendorItems[idx].stockCount >= 0 {
                vendorItems[idx].stockCount -= soldCount
                if vendorItems[idx].stockCount <= 0 {
                    vendorItems.remove(at: idx)
                }
            }
            // 商铺军功 / 功绩 / 妖元余额增量 (`money`)
            if let remainVal = data["money"].int, let unit = vendorCurrencyUnit {
                let prefix = unit == "军功" ? "当前襄阳军功" : (unit == "功绩" ? "当前门派功绩" : "当前\(unit)")
                vendorCurrencyHint = "\(prefix)：\(remainVal)"
                if unit == "功绩" { myScore.gongji = remainVal }
            }
        }
    }

    private func handleAuctionDialog(_ data: MudJSONValue) {
        if data["action"].string == "refresh" {
            sendCommand("pm list", fromAutomation: true)
            return
        }
        if let pid = data["id"].string, let desc = data["desc"].string {
            inspectedAuctionDesc = (pid, desc)
            return
        }
        if let notice = data["notice"].string, !notice.isEmpty {
            let isErr = data["error"].boolValue
            let cleanNotice = MudRichText.stripAllTags(notice)
            auctionNotice = (cleanNotice, isErr)
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                if self?.auctionNotice?.text == cleanNotice {
                    self?.auctionNotice = nil
                }
            }
            return
        }
        let now = Date()
        if let listArr = data["list"].array {
            auctionItems = listArr.compactMap { row -> MudAuctionEntry? in
                guard let cols = row.array, cols.count >= 4 else { return nil }
                let rawName = cols[1].stringValue
                let remainMs = max(0, cols[3].intValue)
                let rawBidder = cols.count > 4 ? cols[4].string : nil
                let bidder = rawBidder.map { MudRichText.stripAllTags($0) }
                return MudAuctionEntry(
                    id: cols[0].stringValue,
                    rawName: rawName,
                    plainName: MudRichText.stripAllTags(rawName),
                    currentPriceCopper: cols[2].intValue,
                    expireAt: now.addingTimeInterval(Double(remainMs) / 1000.0),
                    currentBidder: (bidder?.isEmpty ?? true) ? nil : bidder
                )
            }
            if let curId = inspectedAuctionDesc?.id, !auctionItems.contains(where: { $0.id == curId }) {
                inspectedAuctionDesc = nil
            }
        } else if let cols = data["item"].array, cols.count >= 4 {
            let id = cols[0].stringValue
            let rawName = cols[1].stringValue
            let rawBidder = cols.count > 4 ? cols[4].string : nil
            let bidder = rawBidder.map { MudRichText.stripAllTags($0) }
            let entry = MudAuctionEntry(
                id: id,
                rawName: rawName,
                plainName: MudRichText.stripAllTags(rawName),
                currentPriceCopper: cols[2].intValue,
                expireAt: now.addingTimeInterval(Double(max(0, cols[3].intValue)) / 1000.0),
                currentBidder: (bidder?.isEmpty ?? true) ? nil : bidder
            )
            if let idx = auctionItems.firstIndex(where: { $0.id == id }) {
                auctionItems[idx] = entry
            } else {
                auctionItems.insert(entry, at: 0)
            }
        }
    }

    private func handleMallShopDialog(_ data: MudJSONValue) {
        if let moneyArr = data["money"].array {
            if moneyArr.count > 0 {
                let newCopper = moneyArr[0].intValue
                mallCopper = newCopper
                copperMoney = newCopper
            }
            if moneyArr.count > 1 { mallYuanbao = moneyArr[1].intValue }
            if moneyArr.count > 2 { mallActScore = moneyArr[2].intValue }
        }
        if let mt = data["mtype"].string, !mt.isEmpty {
            mallActCurrencyName = MudRichText.stripAllTags(mt)
        }
        if let remId = data["remove"].string, !remId.isEmpty {
            for tIdx in mallTabs.indices {
                mallTabs[tIdx].removeAll { $0.id == remId }
            }
            return
        }
        if let itemUpdate = data["item"].array, itemUpdate.count >= 2 {
            let targetId = itemUpdate[0].stringValue
            let newBought = itemUpdate[1].intValue
            for tIdx in mallTabs.indices {
                if let eIdx = mallTabs[tIdx].firstIndex(where: { $0.id == targetId }) {
                    mallTabs[tIdx][eIdx].boughtCount = newBought
                }
            }
            return
        }
        if let lists = data["selllist"].array {
            var tabs: [[MudMallEntry]] = []
            for (tabIdx, tabVal) in lists.enumerated() {
                let entries = (tabVal.array ?? []).compactMap { row -> MudMallEntry? in
                    guard let cols = row.array, cols.count >= 4 else { return nil }
                    let rawName = cols[1].stringValue
                    let rawDisc = cols.count > 5 ? (cols[5].double ?? 1.0) : 1.0
                    let safeDisc = (rawDisc > 0 && rawDisc <= 1.0) ? rawDisc : 1.0
                    return MudMallEntry(
                        id: cols[0].stringValue,
                        tabIndex: tabIdx,
                        rawName: rawName,
                        plainName: MudRichText.stripAllTags(rawName),
                        rawDesc: cols[2].stringValue,
                        price: cols[3].double ?? Double(cols[3].intValue),
                        grade: cols.count > 4 ? cols[4].intValue : 0,
                        discountRatio: safeDisc,
                        limitCount: cols.count > 6 ? cols[6].int : nil,
                        boughtCount: cols.count > 7 ? cols[7].int : nil
                    )
                }
                tabs.append(entries)
            }
            while tabs.count < 3 { tabs.append([]) }
            mallTabs = tabs
            hasLoadedMallShop = true
        }
    }

    private func handleScoreDialog(_ data: MudJSONValue) {
        let targetId = data["id"].string ?? playerId
        let isSelf = targetId.isEmpty || targetId == playerId || playerId.isEmpty
        var target = isSelf ? myScore : (followerScore ?? MudCharacterScore())
        target.id = targetId

        if let titlesArr = data["titles"].array {
            target.titles = titlesArr.map {
                (MudRichText.stripAllTags($0["title"].stringValue), $0["use"].boolValue)
            }
        } else if data["add_sh"].string != nil || data["study_per"].string != nil {
            target.addSh = data["add_sh"].string ?? target.addSh
            target.diffFy = data["diff_fy"].string ?? target.diffFy
            target.addBj = data["add_bj"].string ?? target.addBj
            target.diffSh = data["diff_sh"].string ?? target.diffSh
            target.diffBj = data["diff_bj"].string ?? target.diffBj
            target.releaseTime = data["releasetime"].string ?? target.releaseTime
            target.busy = data["busy"].string ?? target.busy
            target.diffBusy = data["diff_busy"].string ?? target.diffBusy
            target.distime = data["distime"].string ?? target.distime
            target.expendMp = data["expend_mp"].string ?? target.expendMp
            target.downsidePer = data["downside_per"].string ?? target.downsidePer
            target.dazuoPer = data["dazuo_per"].string ?? target.dazuoPer
            target.studyPer = data["study_per"].string ?? target.studyPer
            target.lianxiPer = data["lianxi_per"].string ?? target.lianxiPer
        } else if data["name"].string != nil {
            target.name = MudRichText.stripAllTags(data["name"].stringValue)
            target.gender = data["gender"].string ?? target.gender
            if case let .int(lvInt) = data["level"] {
                target.level = max(0, min(6, lvInt))
                target.levelTitle = WuxiaTheme.realmName(for: target.level)
            } else {
                let rawLvText = MudRichText.stripAllTags(data["level"].stringValue).trimmingCharacters(in: .whitespacesAndNewlines)
                if !rawLvText.isEmpty {
                    target.levelTitle = rawLvText
                    let knownRealms = ["普通百姓", "武士", "武师", "宗师", "武圣", "武帝", "武神"]
                    if let idx = knownRealms.firstIndex(of: rawLvText) {
                        target.level = idx
                    } else if let numLv = Int(rawLvText) {
                        target.level = max(0, min(6, numLv))
                        target.levelTitle = WuxiaTheme.realmName(for: target.level)
                    } else {
                        // 自定义满阶武神称号（lv6）
                        target.level = isSelf ? max(realmLevel, 6) : 6
                    }
                }
            }
            target.age = MudRichText.stripAllTags(data["age"].stringValue)
            target.exp = data["exp"].intValue
            target.pot = data["pot"].intValue
            target.hp = data["hp"].int ?? target.hp
            target.maxHp = max(1, data["max_hp"].int ?? target.maxHp)
            target.mp = data["mp"].int ?? target.mp
            target.maxMp = max(1, data["max_mp"].int ?? target.maxMp)
            target.limitMp = data["limit_mp"].intValue
            let cleanJingli = MudRichText.stripAllTags(data["jingli"].stringValue).trimmingCharacters(in: .whitespacesAndNewlines)
            target.jingliText = cleanJingli
            if let slashIdx = cleanJingli.firstIndex(of: "/"), let curJl = Int(cleanJingli[..<slashIdx]) {
                target.jingli = curJl
            } else {
                target.jingli = data["jingli"].int ?? target.jingli
            }

            target.str = data["str"].intValue
            target.strAdd = data["str_add"].intValue
            target.con = data["con"].intValue
            target.conAdd = data["con_add"].intValue
            target.dex = data["dex"].intValue
            target.dexAdd = data["dex_add"].intValue
            target.intStat = data["int"].intValue
            target.intAdd = data["int_add"].intValue
            target.per = data["per"].intValue

            target.gj = data["gj"].intValue
            target.fy = data["fy"].intValue
            target.mz = data["mz"].intValue
            target.ds = data["ds"].intValue
            target.zj = data["zj"].intValue
            target.bj = data["bj"].stringValue
            target.gjsd = data["gjsd"].stringValue

            target.family = MudRichText.stripAllTags(data["family"].string ?? "无门无派")
            target.master = MudRichText.stripAllTags(data["master"].string ?? "无")
            target.gongji = data["gongji"].intValue

            if isSelf {
                playerName = Self.extractPureCharacterName(target.name)
                realmLevel = target.level
                playerHp = target.hp
                playerMaxHp = target.maxHp
                playerMp = target.mp
                playerMaxMp = target.maxMp
            }
        }

        if isSelf {
            myScore = target
        } else {
            followerScore = target
        }
    }

    private func handleSkillsDialog(_ data: MudJSONValue, isMasterMode: Bool) {
        if data["refresh"].boolValue {
            sendCommand("cha", fromAutomation: true)
            return
        }
        if let desc = data["desc"].string, let sid = data["id"].string {
            inspectedSkillDesc = (sid, desc)
            return
        }
        if let bIdx = data["book_index"].int, let bDesc = data["book_desc"].string {
            inspectedBookDesc = (bIdx, bDesc)
            return
        }
        if let booksArr = data["books"].array {
            inspectedBookDesc = nil
            bookshelfItems = booksArr.enumerated().compactMap { idx, val in
                guard let cols = val.array, !cols.isEmpty else { return nil }
                let raw = cols[0].stringValue
                return MudBookEntry(
                    index: idx,
                    rawName: raw,
                    plainName: MudRichText.stripAllTags(raw),
                    grade: cols.count > 1 ? cols[1].intValue : 0
                )
            }
            return
        }
        if let bookCols = data["book"].array, !bookCols.isEmpty {
            let raw = bookCols[0].stringValue
            let grade = bookCols.count > 1 ? bookCols[1].intValue : 0
            let idx = bookCols.count > 2 ? bookCols[2].intValue : bookshelfItems.count
            let entry = MudBookEntry(
                index: idx,
                rawName: raw,
                plainName: MudRichText.stripAllTags(raw),
                grade: grade
            )
            if let pos = bookshelfItems.firstIndex(where: { $0.index == idx }) {
                bookshelfItems[pos] = entry
            } else {
                bookshelfItems.append(entry)
            }
            return
        }

        let fromOwnerId = data["from"].string
        let isFollowerPacket = isMasterMode
            || data["master"].string != nil
            || data["follower"].string != nil
            || (fromOwnerId != nil && fromOwnerId != playerId)

        if !isFollowerPacket {
            if let lim = data["limit"].int { skillLimit = lim }
            if let skg = data["sk_group"].int { activeSkillGroup = skg }
            if let potVal = data["pot"].int { myScore.pot = potVal }
        } else {
            if let lim = data["limit"].int { masterSheetSkillLimit = lim }
            if let potVal = data["pot"].int { masterSheetPot = potVal }
        }

        if isMasterMode {
            if let t = data["title"].string, !t.isEmpty {
                masterOrFollowerTitle = MudRichText.stripAllTags(t)
            }
            if data["master"].string != nil || data["follower"].string != nil || data["inspect"].string != nil {
                activeMasterId = data["master"].string
                activeFollowerSkillOwnerId = data["follower"].string
                activeInspectNpcId = data["inspect"].string
            }
            masterInspectEnables = (data["enables"].array ?? []).compactMap { item in
                let sid = item["id"].stringValue
                guard !sid.isEmpty else { return nil }
                return MudNpcEnableSummary(
                    id: sid,
                    rawName: item["name"].stringValue,
                    grade: item["grade"].intValue,
                    level: item["level"].intValue,
                    slots: item["slots"].stringValue,
                    rawEval: item["eval"].stringValue,
                    isPrimary: item["primary"].boolValue
                )
            }
            masterInspectFallbackNote = data["attack_fallback"].stringValue
            if let arr = data["items"].array {
                masterSkills = arr.compactMap(parseSkillEntry)
                inspectedSkillDesc = nil
                activeEntitySheet = nil
                isShowingMasterSheet = true
                return
            }
        }

        if let arr = data["items"].array {
            learnedSkills = arr.compactMap(parseSkillEntry)
            return
        }
        let routeToFollowerSheet = (fromOwnerId != nil && fromOwnerId != playerId)
            || (isShowingMasterSheet && activeFollowerSkillOwnerId != nil)
        if let single = data["item"].object, let parsed = parseSkillEntry(.object(single)) {
            if routeToFollowerSheet {
                if let idx = masterSkills.firstIndex(where: { $0.id == parsed.id }) {
                    masterSkills[idx] = parsed
                } else {
                    masterSkills.append(parsed)
                }
            } else {
                if let idx = learnedSkills.firstIndex(where: { $0.id == parsed.id }) {
                    learnedSkills[idx] = parsed
                } else {
                    learnedSkills.append(parsed)
                }
                requestThrottledScoreSync(force: true)
            }
            return
        }
        if let removeId = data["remove"].string {
            if routeToFollowerSheet {
                masterSkills.removeAll { $0.id == removeId }
                for i in masterSkills.indices where masterSkills[i].enabledSkillId == removeId {
                    masterSkills[i].enabledSkillId = nil
                }
            } else {
                learnedSkills.removeAll { $0.id == removeId }
                for i in learnedSkills.indices where learnedSkills[i].enabledSkillId == removeId {
                    learnedSkills[i].enabledSkillId = nil
                }
                sendCommand("actions", fromAutomation: true)
                requestThrottledScoreSync(force: true)
            }
            return
        }
        if let sid = data["id"].string {
            if routeToFollowerSheet {
                if let idx = masterSkills.firstIndex(where: { $0.id == sid }) {
                    if let lv = data["level"].int { masterSkills[idx].level = lv }
                    if let exp = data["exp"].int { masterSkills[idx].expPercent = exp }
                    if !data["enable"].isNull {
                        let en = data["enable"].stringValue
                        masterSkills[idx].enabledSkillId = (en.isEmpty || en == "none" || en == "false") ? nil : en
                    }
                } else if let fid = fromOwnerId ?? activeFollowerSkillOwnerId {
                    sendCommand("cha \(fid)", fromAutomation: true)
                }
            } else {
                if let idx = learnedSkills.firstIndex(where: { $0.id == sid }) {
                    if let lv = data["level"].int { learnedSkills[idx].level = lv }
                    if let exp = data["exp"].int { learnedSkills[idx].expPercent = exp }
                    if !data["enable"].isNull {
                        let en = data["enable"].stringValue
                        learnedSkills[idx].enabledSkillId = (en.isEmpty || en == "none" || en == "false") ? nil : en
                        sendCommand("actions", fromAutomation: true)
                        requestThrottledScoreSync(force: true)
                    }
                } else {
                    // 新学会尚不在本地列表中的武功时自动补拉一次完整技能表
                    sendCommand("cha", fromAutomation: true)
                }
                // 学习/练习消耗潜能时节流同步最新潜能余额
                requestThrottledScoreSync(force: false)
            }
        }
    }

    private func handleMeridianDialog(_ data: MudJSONValue) {
        if data["close"].boolValue {
            if selectedTab == .cultivation {
                selectedTab = .jianghu
            }
            return
        }
        var next = MudMeridianState()
        next.hasLoaded = true
        next.tier1Done = data["tier1Done"].intValue
        next.tier1Total = max(1, data["tier1Total"].int ?? 195)
        next.tier2Done = data["tier2Done"].intValue
        next.tier2Total = max(1, data["tier2Total"].int ?? 284)
        next.totalDone = data["totalDone"].intValue
        next.totalMax = max(1, data["totalMax"].int ?? 479)
        next.xiaoDone = data["xiaoDone"].boolValue
        next.daDone = data["daDone"].boolValue
        next.tier2Unlocked = data["tier2Unlocked"].boolValue
        next.forceLv = data["forceLv"].intValue
        next.reqForce = data["reqForce"].intValue
        next.jingluoLv = data["jingluoLv"].intValue
        next.pot = data["pot"].intValue
        next.mp = data["mp"].intValue
        next.maxMp = max(1, data["maxMp"].int ?? 1)
        next.jinzhenCount = data["tier1CopperTotal"].int ?? data["jinzhenCount"].intValue
        next.tongrenCount = data["tier2CopperTotal"].int ?? data["tongrenCount"].intValue
        next.xtongrenCount = data["xtongrenCount"].intValue
        next.dtongrenCount = data["dtongrenCount"].intValue
        next.useItem = data["useItem"].bool ?? true
        next.rushingId = data["rushingId"].stringValue
        let cdSec = data["cdRemainSec"].intValue
        if cdSec > 0 {
            next.cdEndDate = Date().addingTimeInterval(TimeInterval(cdSec))
            next.cdPoint = data["cdPoint"].stringValue
        }
        next.bonusSummary = data["bonusSummary"].stringValue

        if let arr = data["meridians"].array {
            next.meridians = arr.compactMap { m in
                let mid = m["id"].stringValue
                guard !mid.isEmpty else { return nil }
                return MudMeridianSummary(
                    id: mid,
                    name: m["name"].stringValue,
                    tier: m["tier"].int ?? 1,
                    done: m["done"].intValue,
                    total: max(1, m["total"].int ?? 1),
                    focus: m["focus"].stringValue,
                    unlocked: m["unlocked"].boolValue,
                    unlockHint: m["unlockHint"].stringValue,
                    itemCount: m["itemCount"].intValue
                )
            }
        }

        let sel = data["selected"]
        let selId = sel["id"].stringValue
        if !selId.isEmpty {
            let pts = (sel["points"].array ?? []).map { $0.stringValue }.filter { !$0.isEmpty }
            next.selected = MudMeridianDetail(
                id: selId,
                name: sel["name"].stringValue,
                tier: sel["tier"].int ?? 1,
                focus: sel["focus"].stringValue,
                desc: sel["desc"].stringValue,
                done: sel["done"].intValue,
                total: max(1, sel["total"].int ?? max(1, pts.count)),
                unlocked: sel["unlocked"].boolValue,
                unlockHint: sel["unlockHint"].stringValue,
                nextName: sel["nextName"].stringValue,
                nextPot: sel["nextPot"].intValue,
                nextMp: sel["nextMp"].intValue,
                baseRate: sel["baseRate"].intValue,
                effRate: sel["effRate"].intValue,
                itemName: sel["itemName"].stringValue,
                itemCount: sel["itemCount"].intValue,
                perPointText: sel["perPointText"].stringValue,
                completeText: sel["completeText"].stringValue,
                points: pts
            )
        }

        meridianState = next
        if data["pot"].int != nil {
            myScore.pot = next.pot
        }
        if data["mp"].int != nil {
            myScore.mp = next.mp
        }
    }

    public func sendZichuangPayload(_ subcommand: String, payload: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(payload),
              let jsonData = try? JSONSerialization.data(withJSONObject: payload, options: []) else {
            return
        }
        let b64 = jsonData.base64EncodedString()
        sendCommand("zichuang \(subcommand) b64:\(b64)")
    }

    private func handleShibingDialog(_ data: MudJSONValue) {
        var next = MudShibingState()
        next.hasLoaded = true
        next.inZhujianlu = data["inZhujianlu"].boolValue
        next.realmLevel = data["realmLevel"].intValue
        next.maxMp = data["maxMp"].intValue
        next.mp = data["mp"].intValue
        next.selectedId = data["selectedId"].stringValue
        next.notice = data["notice"].stringValue
        next.noticeError = data["noticeError"].boolValue

        let lc = data["lingcui"]
        next.lingcui.hunyuan = lc["hunyuan"].intValue
        next.lingcui.gold = lc["gold"].intValue
        next.lingcui.wood = lc["wood"].intValue
        next.lingcui.water = lc["water"].intValue
        next.lingcui.fire = lc["fire"].intValue
        next.lingcui.earth = lc["earth"].intValue
        next.lingcui.yuanjing = lc["yuanjing"].intValue

        let v = data["vault"]
        if !v.isNull, !v["mode"].stringValue.isEmpty {
            next.vault = MudShibingVaultInfo(
                mode: v["mode"].stringValue,
                roomPath: v["roomPath"].stringValue,
                roomName: v["roomName"].stringValue,
                weaponTitle: v["weaponTitle"].stringValue,
                weaponColorName: v["weaponColorName"].stringValue,
                rankLabel: v["rankLabel"].stringValue,
                elemLabel: v["elemLabel"].stringValue
            )
        }

        if let arr = data["weapons"].array {
            next.weapons = arr.compactMap { w in
                let wid = w["id"].stringValue
                guard !wid.isEmpty else { return nil }
                return MudShibingWeaponEntry(
                    id: wid,
                    name: w["name"].stringValue,
                    colorName: w["colorName"].stringValue,
                    worn: w["worn"].boolValue,
                    bound: w["bound"].boolValue,
                    otherOwner: w["otherOwner"].stringValue,
                    lv: w["lv"].intValue,
                    exp: w["exp"].intValue,
                    nextExp: w["nextExp"].intValue,
                    kills: w["kills"].intValue,
                    san: w["san"].boolValue,
                    rank: w["rank"].intValue,
                    elem: w["elem"].stringValue,
                    elemName: w["elemName"].stringValue,
                    effectDesc: w["effectDesc"].stringValue,
                    soulPct: w["soulPct"].intValue,
                    auraTag: w["auraTag"].stringValue,
                    auraDesc: w["auraDesc"].stringValue
                )
            }
        }

        shibingState = next
        if data["maxMp"].int != nil {
            myScore.maxMp = next.maxMp
        }
        if data["mp"].int != nil {
            myScore.mp = next.mp
        }
    }

    private func handleZichuangDialog(_ data: MudJSONValue) {
        var next = MudZichuangState()
        next.hasLoaded = true
        next.realm = data["realm"].intValue
        next.realmOk = data["realmOk"].boolValue
        next.maxCount = max(1, data["maxCount"].int ?? 3)
        next.pot = data["pot"].intValue
        next.yuanjing = data["yuanjing"].intValue
        next.notice = data["notice"].stringValue
        next.noticeError = data["noticeError"].boolValue

        let c = data["costs"]
        if !c.isNull {
            next.costs.g5Pot = c["g5Pot"].int ?? 2_000_000
            next.costs.g5Yj = c["g5Yj"].int ?? 50
            next.costs.g6Pot = c["g6Pot"].int ?? 5_000_000
            next.costs.g6Yj = c["g6Yj"].int ?? 150
            next.costs.upgradePot = c["upgradePot"].int ?? 3_000_000
            next.costs.upgradeYj = c["upgradeYj"].int ?? 100
            next.costs.pfmPot = c["pfmPot"].int ?? 500_000
            next.costs.editPot = c["editPot"].int ?? 100_000
        }

        if let slotArr = data["slots"].array {
            next.slots = slotArr.compactMap { s in
                let sid = s["id"].stringValue
                guard !sid.isEmpty else { return nil }
                let existId = s["existingSkillId"].string
                let quals = (s["qualifiedSkills"].array ?? []).compactMap { q -> MudZichuangQualSkill? in
                    let qid = q["id"].stringValue
                    guard !qid.isEmpty else { return nil }
                    return MudZichuangQualSkill(
                        id: qid,
                        name: q["name"].stringValue,
                        colorName: q["colorName"].stringValue,
                        grade: q["grade"].intValue,
                        level: q["level"].intValue
                    )
                }
                return MudZichuangSlotInfo(
                    id: sid,
                    name: s["name"].stringValue,
                    weaponNoun: s["weaponNoun"].stringValue,
                    existingSkillId: (existId?.isEmpty == false) ? existId : nil,
                    canCreateG5: s["canCreateG5"].boolValue,
                    canCreateG6: s["canCreateG6"].boolValue,
                    qualifiedCount: s["qualifiedCount"].intValue,
                    g6Count500: s["g6Count500"].intValue,
                    g5PlusCount800: s["g5PlusCount800"].intValue,
                    qualifiedSkills: quals
                )
            }
        }

        if let styleArr = data["styles"].array {
            next.styles = styleArr.compactMap { st in
                let stId = st["id"].stringValue
                guard !stId.isEmpty else { return nil }
                return MudZichuangStyleInfo(
                    id: stId,
                    name: st["name"].stringValue,
                    summary: st["summary"].stringValue
                )
            }
        }

        if let pmArr = data["pfmModels"].array {
            next.pfmModels = pmArr.compactMap { pm in
                let pmId = pm["id"].stringValue
                guard !pmId.isEmpty else { return nil }
                return MudZichuangPfmModelInfo(
                    id: pmId,
                    name: pm["name"].stringValue,
                    distime: pm["distime"].intValue,
                    mp: pm["mp"].intValue,
                    summary: pm["summary"].stringValue
                )
            }
        }

        func parsePfmSpec(_ val: MudJSONValue, fallbackModel: String = "lianji") -> MudZichuangPfmSpec? {
            guard !val.isNull else { return nil }
            let pname = val["name"].stringValue
            guard !pname.isEmpty else { return nil }
            let model = val["model"].string ?? fallbackModel
            let msg = val["cast_msg"].string ?? val["castMsg"].stringValue
            return MudZichuangPfmSpec(name: pname, model: model, castMsg: msg)
        }

        if let crArr = data["created"].array {
            next.created = crArr.compactMap { cr in
                let cid = cr["id"].stringValue
                guard !cid.isEmpty else { return nil }
                let acts = (cr["actions"].array ?? []).map { $0.stringValue }.filter { !$0.isEmpty }
                return MudZichuangCreatedSkill(
                    id: cid,
                    name: cr["name"].stringValue,
                    colorName: cr["colorName"].stringValue,
                    slot: cr["slot"].stringValue,
                    slotName: cr["slotName"].stringValue,
                    grade: cr["grade"].int ?? 5,
                    style: cr["style"].stringValue,
                    styleName: cr["styleName"].stringValue,
                    customDesc: cr["customDesc"].stringValue,
                    actions: acts,
                    learned: cr["learned"].boolValue,
                    level: cr["level"].intValue,
                    canUpgradeG6: cr["canUpgradeG6"].boolValue,
                    pfm1: parsePfmSpec(cr["pfm1"]),
                    pfm2: parsePfmSpec(cr["pfm2"])
                )
            }
        }

        if let presetDict = data["presets"].object {
            for (slotKey, packVal) in presetDict {
                let desc = packVal["desc"].stringValue
                let acts = (packVal["actions"].array ?? []).map { $0.stringValue }.filter { !$0.isEmpty }
                var pfmMap: [String: MudZichuangPfmSpec] = [:]
                if let pObj = packVal["pfm"].object {
                    for (mKey, mVal) in pObj {
                        if let parsed = parsePfmSpec(mVal, fallbackModel: mKey) {
                            pfmMap[mKey] = parsed
                        }
                    }
                }
                var styleDescMap: [String: String] = [:]
                if let sdObj = packVal["styleDescs"].object {
                    for (stKey, stVal) in sdObj {
                        let sText = stVal.stringValue
                        if !sText.isEmpty {
                            styleDescMap[stKey] = sText
                        }
                    }
                }
                next.presets[slotKey] = MudZichuangPresetPack(desc: desc, styleDescs: styleDescMap, actions: acts, pfm: pfmMap)
            }
        }

        zichuangState = next
        if data["pot"].int != nil {
            myScore.pot = next.pot
        }
    }

    private func handleOTADialog(_ data: MudJSONValue) {
        var info = MudOTAUpdateInfo()
        info.available = data["available"].boolValue
        info.shortVersion = data["shortVersion"].stringValue
        info.buildVersion = data["buildVersion"].stringValue
        info.updatedAt = data["updatedAt"].stringValue
        info.expires = data["expires"].stringValue
        info.pageUrl = data["pageUrl"].stringValue
        info.itmsUrl = data["itmsUrl"].stringValue
        otaUpdateInfo = info

        if pendingExternalOTATrigger {
            pendingExternalOTATrigger = false
            if info.available && info.itmsUrl.hasPrefix("itms-services://") {
                triggerInAppOTAUpdate()
            }
        }
    }

    public func requestGMAuditLogs(
        roleId: String = "",
        cat: Int? = nil,
        act: Int? = nil,
        minGrade: Int = 0,
        keyword: String = "",
        limit: Int = 25,
        offset: Int = 0
    ) {
        gmAuditState.isLoading = true
        gmAuditState.errorMessage = nil
        var comps = URLComponents()
        var items: [URLQueryItem] = [
            URLQueryItem(name: "limit", value: String(max(1, min(50, limit)))),
            URLQueryItem(name: "offset", value: String(max(0, offset)))
        ]
        let cleanRole = roleId.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanRole.isEmpty {
            items.append(URLQueryItem(name: "role_id", value: cleanRole))
        }
        if let cat {
            items.append(URLQueryItem(name: "cat", value: String(cat)))
        }
        if let act {
            items.append(URLQueryItem(name: "act", value: String(act)))
        }
        if minGrade > 0 {
            items.append(URLQueryItem(name: "min_grade", value: String(minGrade)))
        }
        let cleanKw = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanKw.isEmpty {
            items.append(URLQueryItem(name: "q", value: cleanKw))
        }
        comps.queryItems = items
        let qs = comps.percentEncodedQuery ?? "limit=25&offset=0"
        sendCommand("gm audit_ui \(qs)", fromAutomation: true)
    }

    private func handleGMAuditDialog(_ data: MudJSONValue) {
        var next = gmAuditState
        next.isLoading = false
        next.hasLoaded = true
        if data["ok"].intValue == 0 {
            next.errorMessage = data["error"].string ?? "审计流水查询失败"
            gmAuditState = next
            return
        }
        next.errorMessage = nil
        next.total = data["total"].intValue
        next.limit = max(1, data["limit"].int ?? 25)
        next.offset = max(0, data["offset"].intValue)
        if let roleArr = data["roles"].array {
            next.roles = roleArr.compactMap { item in
                let id = item["id"].stringValue
                guard !id.isEmpty else { return nil }
                return MudGMAuditRoleOption(
                    id: id,
                    name: item["name"].string ?? id,
                    level: item["level"].intValue,
                    online: item["online"].boolValue
                )
            }
        }
        if let rowArr = data["rows"].array {
            next.rows = rowArr.map { r in
                MudGMAuditEntry(
                    id: r["id"].intValue,
                    ts: r["ts"].intValue,
                    roleId: r["role_id"].stringValue,
                    roleName: r["role_name"].string ?? r["role_id"].stringValue,
                    cat: r["cat"].intValue,
                    catLabel: r["cat_label"].stringValue,
                    act: r["act"].intValue,
                    actLabel: r["act_label"].stringValue,
                    grade: r["grade"].intValue,
                    target: r["target"].string ?? "",
                    delta: r["delta"].intValue,
                    balance: r["balance"].int,
                    delta2: r["delta2"].int,
                    balance2: r["balance2"].int,
                    note: r["note"].string ?? ""
                )
            }
        } else {
            next.rows = []
        }
        gmAuditState = next
    }

    private static func formatMailTimestamp(_ val: MudJSONValue?) -> String {
        guard let val else { return "" }
        if let ms = val.int ?? Int(val.stringValue), ms > 1_000_000_000_000 {
            let date = Date(timeIntervalSince1970: Double(ms) / 1000.0)
            let fmt = DateFormatter()
            fmt.dateFormat = "MM-dd HH:mm"
            return fmt.string(from: date)
        }
        return val.stringValue
    }

    private func handleMailMessageDialog(_ data: MudJSONValue) {
        if let unread = data["unRead"].int {
            unreadMailCount = unread
        }
        var didHandleClear = false
        if case let .string(clearedSender) = data["clear"], !clearedSender.isEmpty {
            mailSummaries.removeAll { $0.id == clearedSender }
            if selectedMailSenderId == clearedSender {
                selectedMailSenderId = nil
                selectedMailThread = []
            }
            didHandleClear = true
        } else if case .bool(true) = data["clear"] {
            mailSummaries.removeAll { $0.id != "notice" }
            if selectedMailSenderId != nil && selectedMailSenderId != "notice" {
                selectedMailSenderId = nil
                selectedMailThread = []
            }
            didHandleClear = true
        }
        if let list = data["messages"].array {
            mailSummaries = list.map {
                MudMailSummary(
                    id: $0["id"].stringValue,
                    senderName: MudRichText.stripAllTags($0["name"].stringValue),
                    latestContent: MudRichText.stripAllTags($0["content"].stringValue),
                    timeText: Self.formatMailTimestamp($0["time"]),
                    unclaimedCount: max(0, $0["unclaimed"].intValue)
                )
            }
            let totalUnclaimed = mailSummaries.reduce(0) { $0 + $1.unclaimedCount }
            if selectedTab == .mail {
                unreadMailCount = totalUnclaimed
            } else {
                unreadMailCount = max(unreadMailCount, totalUnclaimed)
            }
            if let sid = selectedMailSenderId, !mailSummaries.contains(where: { $0.id == sid }) {
                selectedMailSenderId = nil
                selectedMailThread = []
            }
        } else if didHandleClear {
            // 若旧包仅下发 clear 而未携带最新 messages，静默补拉一次完整信箱列表，防止其余发件人丢失
            let totalUnclaimed = mailSummaries.reduce(0) { $0 + $1.unclaimedCount }
            unreadMailCount = (selectedTab == .mail) ? totalUnclaimed : max(unreadMailCount, totalUnclaimed)
            sendCommand("message", fromAutomation: true)
            return
        }
        if let push = data["message"].object {
            let senderId = push["id"]?.stringValue ?? "system"
            let rawContent = push["content"]?.stringValue ?? ""
            let hasAttach = !(push["attach"]?.array ?? []).isEmpty
            let prevUnclaimed = mailSummaries.first(where: { $0.id == senderId })?.unclaimedCount ?? 0
            let hadLoadedSummaries = !mailSummaries.isEmpty
            let summary = MudMailSummary(
                id: senderId,
                senderName: MudRichText.stripAllTags(push["name"]?.stringValue ?? "系统飞鸽"),
                latestContent: MudRichText.stripAllTags(rawContent),
                timeText: Self.formatMailTimestamp(push["time"]),
                unclaimedCount: prevUnclaimed + (hasAttach ? 1 : 0)
            )
            mailSummaries.removeAll { $0.id == senderId }
            mailSummaries.insert(summary, at: 0)
            unreadMailCount += 1
            if senderId == "notice" && !rawContent.isEmpty {
                appendLogFrame("<HIY>【全服公告】\(rawContent)</HIY>")
            }
            if !hadLoadedSummaries {
                sendCommand("message", fromAutomation: true)
            }
            if selectedMailSenderId == senderId {
                sendCommand("message \(senderId)", fromAutomation: true)
            }
        }
        if let threadItems = data["items"].array,
           let senderId = data["id"].string,
           senderId != "delete",
           senderId != "delete_all" {
            selectedMailSenderId = senderId
            selectedMailThread = threadItems.enumerated().map { offset, item in
                let attaches = (item["attach"].array ?? []).map { MudRichText.stripAllTags($0["name"].stringValue) }
                return MudMailDetailItem(
                    index: item["index"].int ?? offset,
                    rawContent: item["content"].stringValue,
                    timeText: Self.formatMailTimestamp(item["time"]),
                    attachmentNames: attaches,
                    isReceived: item["rec"].boolValue
                )
            }
        }
        if let recSender = data["receive"].string {
            if selectedMailSenderId == recSender {
                if let idx = data["index"].int {
                    if let pos = selectedMailThread.firstIndex(where: { $0.index == idx }) {
                        selectedMailThread[pos].isReceived = true
                    }
                } else {
                    for pos in selectedMailThread.indices {
                        selectedMailThread[pos].isReceived = true
                    }
                }
            }
            if let sumIdx = mailSummaries.firstIndex(where: { $0.id == recSender }) {
                if data["index"].int != nil {
                    mailSummaries[sumIdx].unclaimedCount = max(0, mailSummaries[sumIdx].unclaimedCount - 1)
                } else {
                    mailSummaries[sumIdx].unclaimedCount = 0
                }
            }
            unreadMailCount = max(0, mailSummaries.reduce(0) { $0 + $1.unclaimedCount })
            sendCommand("pack", fromAutomation: true)
            sendCommand("message", fromAutomation: true)
            if selectedMailSenderId == recSender {
                sendCommand("message \(recSender)", fromAutomation: true)
            }
            requestThrottledScoreSync(force: false)
        }
    }

    private func handleRelationDialog(_ data: MudJSONValue) {
        if let w = data["wife"].string, !w.isEmpty {
            relationPartnerLabel = "妻子：\(MudRichText.stripAllTags(w))"
        } else if let h = data["husband"].string, !h.isEmpty {
            relationPartnerLabel = "夫君：\(MudRichText.stripAllTags(h))"
        } else {
            relationPartnerLabel = nil
        }
        if let sf = data["shifu"].string, !sf.isEmpty {
            relationMasterName = MudRichText.stripAllTags(sf)
        } else {
            relationMasterName = nil
        }
        if let td = data["tudi"].string, !td.isEmpty {
            relationDiscipleName = MudRichText.stripAllTags(td)
        } else {
            relationDiscipleName = nil
        }
        relationWeeklyMasterTeamCount = data["st"].intValue
        if let flsArr = data["fls"].array {
            relationFollowers = flsArr.compactMap { row in
                guard let cols = row.array, cols.count >= 2 else { return nil }
                return MudFollowerWorkItem(
                    id: cols[1].stringValue,
                    name: MudRichText.stripAllTags(cols[0].stringValue),
                    workTitle: cols.count > 2 ? MudRichText.stripAllTags(cols[2].string ?? "空闲") : "空闲",
                    elapsedMs: cols.count > 3 ? cols[3].intValue : 0
                )
            }
        }
    }

    private func handlePartyDialog(_ data: MudJSONValue) {
        if let listArr = data["list"].array {
            serverPartyList = listArr.compactMap { row in
                guard let cols = row.array, cols.count >= 2 else { return nil }
                return (MudRichText.stripAllTags(cols[0].stringValue), cols[1].intValue)
            }
            return
        }
        if let name = data["name"].string, !name.isEmpty {
            partyName = MudRichText.stripAllTags(name)
            partyLevel = data["level"].intValue
            partyNotice = data["notice"].stringValue
            partyMembers = (data["roles"].array ?? []).map {
                MudPartyMember(
                    id: $0["id"].stringValue,
                    name: MudRichText.stripAllTags($0["name"].stringValue),
                    rankLevel: $0["level"].int ?? 1,
                    contribution: $0["sc"].intValue,
                    isOnline: $0["online"].boolValue
                )
            }
        } else {
            partyName = nil
            partyMembers = []
        }
    }

    private func handleJhDialog(_ data: MudJSONValue) {
        if data["close"].boolValue {
            if selectedTab == .realms || selectedTab == .tasks {
                selectedTab = .jianghu
            }
            return
        }
        if let refIdx = data["refresh"].int, let cur = jhSelectedDetail, cur.index == refIdx {
            let cat = data["t"].string ?? cur.category
            sendCommand("jh \(cat) \(refIdx)", fromAutomation: true)
            return
        }
        if let fams = data["families"].array {
            jhFamilies = fams.map { MudRichText.stripAllTags($0.stringValue) }
        }
        if let fbs = data["fbs"].array {
            jhDungeons = fbs.map { MudRichText.stripAllTags($0.stringValue) }
        }
        if let areas = data["areas"].array {
            jhAreas = areas.map { MudRichText.stripAllTags($0.stringValue) }
        }
        if let unl = data["unlock"].int {
            jhUnlockChapter = unl
        }
        if let unl2 = data["unlock2"].int {
            jhUnlockAreasBitmask = unl2
        }
        if let desc = data["desc"].string, let idx = data["index"].int {
            let cat = data["t"].string ?? jhSelectedDetail?.category ?? "fb"
            let titleList: [String]
            switch cat {
            case "fam": titleList = jhFamilies
            case "ar": titleList = jhAreas
            default: titleList = jhDungeons
            }
            let title = (idx >= 0 && idx < titleList.count) ? titleList[idx] : "江湖副本"
            let actions = (data["actions"].array ?? []).compactMap { row -> MudCommandButton? in
                guard let cols = row.array, cols.count >= 2 else { return nil }
                let cmd = cols[0].stringValue
                let name = MudRichText.stripAllTags(cols[1].stringValue)
                guard !cmd.isEmpty, !name.isEmpty else { return nil }
                return MudCommandButton(name: name, cmd: cmd)
            }
            let diffModeNames = ["普通", "困难", "组队"]
            var statusLines: [String] = []
            var statusDiffIndices: [Int] = []
            for (dIdx, row) in (data["status"].array ?? []).enumerated() {
                guard let cols = row.array, cols.count >= 2 else { continue }
                let modeLabel = dIdx < diffModeNames.count ? diffModeNames[dIdx] : "挑战"
                let holderOrTitle = MudRichText.stripAllTags(cols[1].stringValue)
                let line: String
                if cols[0].boolValue {
                    line = "[\(modeLabel)] 首通：\(holderOrTitle.isEmpty ? "已达成" : holderOrTitle)"
                } else {
                    line = holderOrTitle.isEmpty ? "[\(modeLabel)] 虚位以待" : "[\(modeLabel)] 首通称号：\(holderOrTitle)"
                }
                statusLines.append(line)
                statusDiffIndices.append(dIdx)
            }
            var combinedReward = data["reward"].stringValue
            let dropsStr = data["drops"].stringValue
            if !dropsStr.isEmpty && !combinedReward.contains(dropsStr) {
                combinedReward = combinedReward.isEmpty ? dropsStr : (combinedReward + "\n" + dropsStr)
            }
            jhSelectedDetail = MudJhDetail(
                category: cat,
                index: idx,
                title: title,
                rawDesc: desc,
                rawReward: combinedReward,
                staminaCost: data["sp"].int,
                diffs: (data["diffs"].array ?? []).map { $0.intValue },
                actions: actions,
                statusLines: statusLines,
                statusDiffIndices: statusDiffIndices
            )
        }
    }

    private func handleStatsDialog(_ data: MudJSONValue) {
        if data["close"].boolValue {
            if selectedTab == .rank {
                selectedTab = .jianghu
            }
            return
        }
        if let rk = data["rank"].int, let desc = data["desc"].string {
            inspectedLeaderboardDesc = (rk, desc)
            return
        }
        if let rule = data["rule"].string, !rule.isEmpty {
            leaderboardRuleDesc = rule
            return
        }
        inspectedLeaderboardDesc = nil
        leaderboardRuleDesc = nil
        let sourceRows = data["scores"].array ?? data["tops"].array ?? data["weapons"].array ?? data["items"].array ?? []
        leaderboardRows = sourceRows.enumerated().compactMap { idx, row in
            guard let cols = row.array, cols.count >= 2 else { return nil }
            let rawName = cols[0].stringValue
            return MudLeaderboardRow(
                rank: idx + 1,
                rawName: rawName,
                plainName: MudRichText.stripAllTags(rawName),
                rawValue: cols[1].stringValue
            )
        }
        leaderboardMyTopRank = data["top"].int ?? 0
        if let scInt = data["score"].int {
            leaderboardSubInfo = "当前个人武学评分：\(scInt)"
        } else if let sc = data["score"].string, !sc.isEmpty {
            leaderboardSubInfo = MudRichText.stripAllTags(sc)
        } else if let top = data["top"].int {
            leaderboardSubInfo = top > 0 ? "当前榜单排名：第 \(top) 位" : "当前暂未上榜（可挑战前十名）"
        } else {
            leaderboardSubInfo = ""
        }
    }

    // MARK: - 内部解析辅助

    private func parseActionsPacket(_ val: MudJSONValue) {
        let oldQuickMap = Dictionary(uniqueKeysWithValues: quickItemSlots.map { ($0.id, $0) })
        var newQuickItems: [MudSkillActionSlot] = []
        var newGeneral: [MudCommandButton] = []

        for item in val.array ?? [] {
            let cmd = item["cmd"].stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let rawName = item["name"].stringValue
            let plainName = MudRichText.stripAllTags(rawName)
            guard !cmd.isEmpty, !plainName.isEmpty else { continue }

            if cmd.hasPrefix("use ") {
                let itemId = String(cmd.dropFirst(4)).trimmingCharacters(in: .whitespaces)
                guard !itemId.isEmpty else { continue }
                let baseCd = item["distime"].intValue
                let prev = oldQuickMap[itemId]
                newQuickItems.append(
                    MudSkillActionSlot(
                        id: itemId,
                        rawName: rawName,
                        plainName: plainName,
                        baseCooldownMs: baseCd,
                        cooldownEndAt: prev?.cooldownEndAt,
                        cooldownTotalMs: max(prev?.cooldownTotalMs ?? 0, max(500, baseCd)),
                        isQuickItem: true
                    )
                )
            } else {
                newGeneral.append(MudCommandButton(name: plainName, cmd: cmd))
            }
        }

        quickItemSlots = newQuickItems
        generalActions = newGeneral
    }

    private func parseCommandButtons(_ val: MudJSONValue) -> [MudCommandButton] {
        (val.array ?? []).compactMap { item in
            let cmd = item["cmd"].stringValue
            let name = MudRichText.stripAllTags(item["name"].stringValue)
            guard !cmd.isEmpty, !name.isEmpty else { return nil }
            return MudCommandButton(name: name, cmd: cmd)
        }
    }

    public func isMyQuestTarget(_ entity: MudRoomEntity) -> Bool {
        !playerId.isEmpty && !entity.questOwnerId.isEmpty && entity.questOwnerId == playerId
    }

    public func isMyRealmBoss(_ entity: MudRoomEntity) -> Bool {
        realmLevel > 0 && entity.worldBossLevel == realmLevel
    }

    private func parseRoomEntity(_ raw: MudJSONValue) -> MudRoomEntity? {
        guard let obj = raw.object, let idVal = obj["id"]?.string, !idVal.isEmpty else { return nil }
        let rawName = obj["name"]?.stringValue ?? "未知"
        let buffs = (obj["status"]?.array ?? []).compactMap(parseBuff)
        let isPlayer = obj["p"]?.boolValue ?? false
        let isGround = (obj["o"]?.boolValue ?? false) || (!isPlayer && obj["hp"] == nil)
        return MudRoomEntity(
            id: idVal,
            rawName: rawName,
            plainName: MudRichText.stripAllTags(rawName),
            isPlayer: isPlayer,
            isMaster: obj["m"]?.boolValue ?? false,
            isFollower: obj["f"]?.boolValue ?? false,
            isTrader: obj["l"]?.boolValue ?? false,
            isGroundObject: isGround,
            questOwnerId: obj["qtarget"]?.stringValue ?? "",
            questTag: obj["qtag"]?.stringValue ?? "",
            worldBossLevel: obj["wboss"]?.intValue ?? 0,
            isHostileInvader: obj["hostile"]?.boolValue ?? false,
            hp: obj["hp"]?.int ?? (isGround ? 0 : 100),
            maxHp: max(1, obj["max_hp"]?.int ?? 100),
            mp: obj["mp"]?.int ?? (isGround ? 0 : 100),
            maxMp: max(1, obj["max_mp"]?.int ?? 100),
            buffs: buffs
        )
    }

    private func parseBuff(_ raw: MudJSONValue) -> MudActiveBuff? {
        let sid = raw["sid"].stringValue
        guard !sid.isEmpty else { return nil }
        return MudActiveBuff(
            sid: sid,
            name: MudRichText.stripAllTags(raw["name"].stringValue),
            count: max(1, raw["count"].int ?? 1),
            durationMs: raw["duration"].intValue,
            overtimeMs: raw["overtime"].intValue,
            isDownside: raw["downside"].boolValue,
            receivedAt: Date(),
            effectDesc: MudRichText.stripAllTags(raw["desc"].stringValue)
        )
    }

    private func syncSelfVitalsFromEntity(_ entity: MudRoomEntity) {
        playerHp = entity.hp
        playerMaxHp = entity.maxHp
        playerMp = entity.mp
        playerMaxMp = entity.maxMp
        let oldDescMap = Dictionary(uniqueKeysWithValues: playerBuffs.map { ("\($0.sid)|\($0.count)", $0.effectDesc) })
        var merged = entity.buffs
        for idx in merged.indices where merged[idx].effectDesc.isEmpty {
            if let cached = oldDescMap["\(merged[idx].sid)|\(merged[idx].count)"], !cached.isEmpty {
                merged[idx].effectDesc = cached
            }
        }
        playerBuffs = merged
        if playerBuffs.contains(where: { $0.effectDesc.isEmpty }) {
            requestBuffDetailsSync(for: playerId)
        }
    }

    public func inspectBuff(sid: String, ownerId: String) {
        let resolvedOwner = ownerId.isEmpty ? playerId : ownerId
        let key = "\(resolvedOwner)|\(sid)"
        if isShowingBuffFloat && focusedBuffKey == key && !autoShowBuffFloat {
            isShowingBuffFloat = false
            focusedBuffKey = nil
            return
        }
        focusedBuffKey = key
        isShowingBuffFloat = true
        requestBuffDetailsSync(for: resolvedOwner)
        // 同时拉取房间内有 Buff 的敌方目标详情，方便一窗对照双方增减益
        for entity in roomEntities where entity.id != playerId && !entity.buffs.isEmpty {
            requestBuffDetailsSync(for: entity.id)
        }
    }

    public func requestBuffDetailsSync(for targetId: String) {
        guard sessionStage == .inWorld else { return }
        if targetId.isEmpty || targetId == playerId {
            sendCommand("status json", fromAutomation: true)
        } else {
            sendCommand("status json \(targetId)", fromAutomation: true)
        }
    }

    private func applyBuffDetailPacket(_ data: MudJSONValue) {
        let targetId = data["id"].stringValue
        let items = data["items"].array ?? []
        let now = Date()

        func mergeDetails(into list: inout [MudActiveBuff]) {
            for item in items {
                let sid = item["sid"].stringValue
                guard !sid.isEmpty else { continue }
                let desc = item["desc"].stringValue
                let count = max(1, item["count"].int ?? 1)
                let dur = item["duration"].intValue
                let over = item["overtime"].intValue
                let down = item["downside"].boolValue
                let cleanName = MudRichText.stripAllTags(item["name"].stringValue)
                if let idx = list.firstIndex(where: { $0.sid == sid }) {
                    if !cleanName.isEmpty { list[idx].name = cleanName }
                    list[idx].count = count
                    list[idx].durationMs = dur
                    list[idx].overtimeMs = over
                    list[idx].receivedAt = now
                    list[idx].isDownside = down
                    if !desc.isEmpty {
                        list[idx].effectDesc = desc
                    }
                } else {
                    list.append(
                        MudActiveBuff(
                            sid: sid,
                            name: cleanName.isEmpty ? sid : cleanName,
                            count: count,
                            durationMs: dur,
                            overtimeMs: over,
                            isDownside: down,
                            receivedAt: now,
                            effectDesc: desc
                        )
                    )
                }
            }
        }

        if targetId == playerId || targetId.isEmpty {
            mergeDetails(into: &playerBuffs)
        }
        if let eIdx = roomEntities.firstIndex(where: { $0.id == targetId }) {
            mergeDetails(into: &roomEntities[eIdx].buffs)
        }
    }

    private func applyBuffMutation(_ data: MudJSONValue) {
        let targetId = data["id"].stringValue
        let action = data["action"].stringValue
        let singleSid = data["sid"].string
        let arraySids: Set<String> = Set((data["sid"].array ?? []).compactMap { $0.string }.filter { !$0.isEmpty && $0 != "0" })
        var needsDetailSync = false

        func mutate(_ list: inout [MudActiveBuff]) {
            switch action {
            case "clear":
                list.removeAll()
            case "load":
                let oldDescMap = Dictionary(uniqueKeysWithValues: list.map { ("\($0.sid)|\($0.count)", $0.effectDesc) })
                var loaded = (data["items"].array ?? []).compactMap(parseBuff)
                for i in loaded.indices where loaded[i].effectDesc.isEmpty {
                    if let cached = oldDescMap["\(loaded[i].sid)|\(loaded[i].count)"], !cached.isEmpty {
                        loaded[i].effectDesc = cached
                    } else {
                        needsDetailSync = true
                    }
                }
                list = loaded
            case "remove":
                if !arraySids.isEmpty {
                    list.removeAll { arraySids.contains($0.sid) }
                } else if let s = singleSid, !s.isEmpty {
                    list.removeAll { $0.sid == s }
                }
            case "refresh":
                if let s = singleSid, let idx = list.firstIndex(where: { $0.sid == s }) {
                    if let c = data["count"].int, c != list[idx].count {
                        list[idx].count = c
                        needsDetailSync = true
                    }
                    if let d = data["duration"].int, d > 0 { list[idx].durationMs = d }
                    list[idx].overtimeMs = 0
                    list[idx].receivedAt = Date()
                    if list[idx].effectDesc.isEmpty { needsDetailSync = true }
                }
            case "override":
                if let s = singleSid, let idx = list.firstIndex(where: { $0.sid == s }) {
                    if let c = data["count"].int, c != list[idx].count {
                        list[idx].count = c
                        needsDetailSync = true
                    }
                    if let d = data["duration"].int, d > 0 { list[idx].durationMs = d }
                    list[idx].overtimeMs = 0
                    list[idx].receivedAt = Date()
                    if list[idx].effectDesc.isEmpty { needsDetailSync = true }
                }
            case "add":
                if var buff = parseBuff(data) {
                    if let idx = list.firstIndex(where: { $0.sid == buff.sid }) {
                        if buff.effectDesc.isEmpty && list[idx].count == buff.count {
                            buff.effectDesc = list[idx].effectDesc
                        }
                        list[idx] = buff
                    } else {
                        list.append(buff)
                    }
                    if buff.effectDesc.isEmpty {
                        needsDetailSync = true
                    }
                }
            default:
                break
            }
        }

        let isSelfTarget = (targetId == playerId || targetId.isEmpty)
        if isSelfTarget {
            mutate(&playerBuffs)
        }
        if let idx = roomEntities.firstIndex(where: { $0.id == targetId }) {
            mutate(&roomEntities[idx].buffs)
        }

        if needsDetailSync {
            if isSelfTarget {
                requestBuffDetailsSync(for: playerId)
            } else if isShowingBuffFloat || autoShowBuffFloat || activeEntitySheet?.id == targetId {
                requestBuffDetailsSync(for: targetId)
            }
        }
    }

    private func pruneExpiredBuffs() {
        let now = Date()
        let isExpired: (MudActiveBuff) -> Bool = { buff in
            guard buff.durationMs > 0 else { return false }
            let remainingMs = Double(buff.durationMs - buff.overtimeMs)
            guard remainingMs > 0 else { return true }
            return now.timeIntervalSince(buff.receivedAt) * 1000.0 > remainingMs + 1500.0
        }
        playerBuffs.removeAll(where: isExpired)
        for idx in roomEntities.indices where !roomEntities[idx].buffs.isEmpty {
            roomEntities[idx].buffs.removeAll(where: isExpired)
        }
    }

    public static func extractPureCharacterName(_ raw: String) -> String {
        var cleaned = MudRichText.stripAllTags(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        while let lt = cleaned.lastIndex(of: "<"), cleaned.hasSuffix(">"), lt > cleaned.startIndex {
            cleaned = String(cleaned[..<lt]).trimmingCharacters(in: .whitespaces)
        }
        if let lastSpace = cleaned.lastIndex(of: " ") {
            let suffix = cleaned[cleaned.index(after: lastSpace)...].trimmingCharacters(in: .whitespaces)
            if suffix.count >= 2 {
                return suffix
            }
        }
        return cleaned
    }

    private func updateCombatSkills(from rawSkills: MudJSONValue) {
        guard let arr = rawSkills.array else { return }
        let oldMap = Dictionary(uniqueKeysWithValues: combatSkillSlots.map { ($0.id, $0) })
        combatSkillSlots = arr.compactMap { item in
            let rawId = normalizeSkillActionId(item["id"].stringValue)
            guard !rawId.isEmpty else { return nil }
            let rawName = item["name"].stringValue
            let baseCd = item["distime"].intValue
            let prev = oldMap[rawId]
            return MudSkillActionSlot(
                id: rawId,
                rawName: rawName,
                plainName: MudRichText.stripAllTags(rawName),
                baseCooldownMs: baseCd,
                cooldownEndAt: prev?.cooldownEndAt,
                cooldownTotalMs: max(prev?.cooldownTotalMs ?? 0, max(500, baseCd)),
                isQuickItem: false
            )
        }
    }

    private func applySkillCooldown(_ data: MudJSONValue) {
        let now = Date()
        let sid = normalizeSkillActionId(data["id"].stringValue)
        let rtimeMs = data["rtime"].intValue
        let distimeMs = data["distime"].intValue

        // 公共释放僵直 rtime 应用于全部未处于更长冷却中的技能
        if rtimeMs > 0 {
            let globalEnd = now.addingTimeInterval(Double(rtimeMs) / 1000.0)
            for idx in combatSkillSlots.indices {
                if let cur = combatSkillSlots[idx].cooldownEndAt, cur > globalEnd {
                    continue
                }
                combatSkillSlots[idx].cooldownTotalMs = max(rtimeMs, combatSkillSlots[idx].baseCooldownMs)
                combatSkillSlots[idx].cooldownEndAt = globalEnd
            }
        }

        if sid == "all" && distimeMs > 0 {
            let allEnd = now.addingTimeInterval(Double(distimeMs) / 1000.0)
            for idx in combatSkillSlots.indices {
                combatSkillSlots[idx].cooldownTotalMs = max(distimeMs, combatSkillSlots[idx].baseCooldownMs)
                combatSkillSlots[idx].cooldownEndAt = allEnd
            }
        } else if !sid.isEmpty, distimeMs > 0, let idx = combatSkillSlots.firstIndex(where: { $0.id == sid }) {
            combatSkillSlots[idx].cooldownTotalMs = max(distimeMs, combatSkillSlots[idx].baseCooldownMs)
            combatSkillSlots[idx].cooldownEndAt = now.addingTimeInterval(Double(distimeMs) / 1000.0)
        }
    }

    private func normalizeSkillActionId(_ raw: String) -> String {
        raw.replacingOccurrences(of: "/", with: ".")
    }

    private func requestThrottledScoreSync(force: Bool) {
        let now = Date()
        if force || now.timeIntervalSince(lastAutoScoreSyncAt) >= 4.0 {
            lastAutoScoreSyncAt = now
            sendCommand("score", fromAutomation: true)
        }
    }

    private func syncExpAndPotFromLogIfPresent(_ plain: String) {
        if plain.contains("恭喜你成为") || plain.contains("脱离") || plain.contains("金钱变动") || plain.contains("已生效") {
            requestThrottledScoreSync(force: true)
            return
        }
        guard plain.contains("经验") || plain.contains("潜能") else { return }

        var matchedDelta = false
        let isGainLine = plain.contains("获得") || plain.contains("转化") || plain.contains("兑换") || plain.contains("经验+") || plain.contains("潜能+")
        if isGainLine {
            if let expRange = plain.range(of: #"(?:\d+\s*点经验|经验\+\s*\d+)"#, options: .regularExpression) {
                let sub = String(plain[expRange])
                if let numRange = sub.range(of: #"\d+"#, options: .regularExpression), let dExp = Int(sub[numRange]) {
                    myScore.exp += dExp
                    matchedDelta = true
                }
            }
            if let potRange = plain.range(of: #"(?:\d+\s*点潜能|潜能\+\s*\d+)"#, options: .regularExpression) {
                let sub = String(plain[potRange])
                if let numRange = sub.range(of: #"\d+"#, options: .regularExpression), let dPot = Int(sub[numRange]) {
                    myScore.pot += dPot
                    matchedDelta = true
                }
            }
        }
        if !matchedDelta && (plain.contains("潜能不够") || plain.contains("潜能不足")) {
            requestThrottledScoreSync(force: true)
        }
    }

    private func parseSkillEntry(_ val: MudJSONValue) -> MudSkillEntry? {
        let sid = val["id"].stringValue
        guard !sid.isEmpty else { return nil }
        let rawName = val["name"].stringValue
        let en = val["enable_skill"].string
        let enSlots = val["enabled_slots"].string
        return MudSkillEntry(
            id: sid,
            rawName: rawName,
            plainName: MudRichText.stripAllTags(rawName),
            grade: val["grade"].intValue,
            level: val["level"].intValue,
            expPercent: val["exp"].intValue,
            enabledSkillId: (en == nil || en == "none" || en == "false" || en?.isEmpty == true) ? nil : en,
            canEnables: (val["can_enables"].array ?? []).compactMap { $0.string },
            enabledSlotsLabel: (enSlots?.isEmpty == true) ? nil : enSlots
        )
    }

    private func detectInteractiveInputPrompt(plainText: String) {
        let trimmed = plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if trimmed.contains("请说出你的先天属性") {
            activeEntitySheet = nil
            inspectedPackItem = nil
            pendingInputPrompt = MudPendingInputPrompt(
                title: "洗髓重塑先天属性",
                promptText: trimmed,
                placeholder: "臂力 根骨 身法 悟性（如：20 20 20 20）",
                cancelCommand: "quxiao"
            )
            return
        }
        if trimmed.contains("请说出你要增加的先天属性") {
            activeEntitySheet = nil
            pendingInputPrompt = MudPendingInputPrompt(
                title: "分配先天属性",
                promptText: trimmed,
                placeholder: "臂力 根骨 身法 悟性（如：10 0 0 10）",
                cancelCommand: "quxiao"
            )
            return
        }
        if trimmed.contains("请说出你的名字") {
            activeEntitySheet = nil
            inspectedPackItem = nil
            pendingInputPrompt = MudPendingInputPrompt(
                title: "改名符 · 更改名号",
                promptText: "请输入 2~5 个纯汉字新名字：",
                placeholder: "例如：沈惊鸿",
                cancelCommand: "clearwait"
            )
            return
        }
        if trimmed.contains("请说出你要追杀的玩家的名字") {
            activeEntitySheet = nil
            inspectedPackItem = nil
            pendingInputPrompt = MudPendingInputPrompt(
                title: "门派追杀令",
                promptText: "请输入要追杀的在线玩家姓名（2~5 个汉字）：",
                placeholder: "输入目标角色名",
                cancelCommand: "clearwait"
            )
            return
        }
        if trimmed.contains("告诉我你要锻造的武器的名字") {
            activeEntitySheet = nil
            pendingInputPrompt = MudPendingInputPrompt(
                title: "铁匠铺 · 神兵题名",
                promptText: "请输入你要锻造的武器名称（2~5 个纯汉字）：",
                placeholder: "例如：青冥剑",
                cancelCommand: "cancle"
            )
            return
        }
        if trimmed.contains("输入你要赋予这件装备的新名称") {
            guard Date() > suppressNextRenamePromptUntil else { return }
            activeEntitySheet = nil
            inspectedPackItem = nil
            pendingInputPrompt = MudPendingInputPrompt(
                title: "自制装备题名",
                promptText: "请输入赋予该装备的新名称（2~6 个纯汉字）：",
                placeholder: "例如：龙渊神剑",
                cancelCommand: "cancel"
            )
            return
        }

        // 书架秘籍「条件」查询结果直接以顶部轻提示展示，无需关闭书架窗
        if trimmed.hasPrefix("一本武功秘籍，里面记载了") {
            let toast = MudWarnToast(rawContent: trimmed, commands: [])
            activeWarnToast = toast
            let toastId = toast.id
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                if self?.activeWarnToast?.id == toastId {
                    self?.activeWarnToast = nil
                }
            }
            return
        }

        // 若当前处于输入校验报错，更新提示文本并重新弹出输入框，避免卡在 wait_input
        if let existing = pendingInputPrompt ?? lastSubmittedInputPrompt {
            let validationErrors = [
                "臂力需要在", "根骨需要在", "身法需要在", "悟性需要在",
                "总计需要是", "四项总计需要是", "单项的值",
                "中文字符", "2-5个汉字", "2~6 个纯汉字", "不能用这个名字", "禁用字词", "已经有人使用了"
            ]
            if validationErrors.contains(where: { trimmed.contains($0) }) {
                let refreshed = MudPendingInputPrompt(
                    title: existing.title,
                    promptText: trimmed,
                    placeholder: existing.placeholder,
                    cancelCommand: existing.cancelCommand
                )
                pendingInputPrompt = refreshed
                lastSubmittedInputPrompt = refreshed
                return
            }
        }

        // 洗髓丹 / 先天分配进入二次确认时，捕获提示以便搭配随后抵达的 cmds 弹出全局确认浮窗
        if (trimmed.contains("属性调整为臂力：") || trimmed.contains("增加先天属性设置为臂力：")) && trimmed.contains("是否确认") {
            pendingInputPrompt = nil
            lastSubmittedInputPrompt = nil
            pendingConfirmBannerText = trimmed
            return
        }

        let finishMarkers = [
            "已取消", "停止使用", "属性调整完成", "你的名字已经改为：",
            "已正式题名为：", "铁匠给你", "追杀令已发出", "好吧，可惜了",
            "没有这个玩家", "没有恩怨", "没有改名符", "没有洗髓丹", "没有追杀令", "材料不够"
        ]
        if finishMarkers.contains(where: { trimmed.contains($0) }) {
            pendingInputPrompt = nil
            lastSubmittedInputPrompt = nil
        }
    }

    private func resetRuntimeWorldState() {
        playerId = ""
        userLevel = 0
        inCombat = false
        isDead = false
        stopStateFlavorLoop()
        activityState = nil
        roomEntities = []
        activeEntitySheet = nil
        pendingInputPrompt = nil
        lastSubmittedInputPrompt = nil
        pendingConfirmBannerText = nil
        logLines = []
        pausedUnreadLogCount = 0
        latestContextCommands = []
        combatSkillSlots = []
        quickItemSlots = []
        packItems = []
        equippedSlots = [:]
        inspectedPackItem = nil
        inspectedAuctionDesc = nil
        auctionNotice = nil
        inspectedSkillDesc = nil
        inspectedBookDesc = nil
        inspectedLeaderboardDesc = nil
        leaderboardRuleDesc = nil
        activeInspectNpcId = nil
        masterInspectEnables = []
        masterInspectFallbackNote = ""
        inspectedEntityEquipDesc = nil
        isShowingVendorSheet = false
        isShowingMasterSheet = false
        isShowingTradeSheet = false
        isShowingFollowerPackSheet = false
        shenxingBookmarks = []
        shenxingSyncedPath = ""
        shenxingCanSaveCurrent = false
        shenxingBlockReason = ""
        shenxingNotice = nil
        isShowingShenxingSheet = false
        meridianState = MudMeridianState()
        shibingState = MudShibingState()
        zichuangState = MudZichuangState()
        gmAuditState = MudGMAuditState()
        activeCultivationSubTab = .meridian
        activeCharacterSection = 0
        activeBagFilterType = -1
        selectedPackItemForDetail = nil
        selectedEquippedSlotForDetail = nil
        customForgeTargetItem = nil
        activeMartialSubTab = 0
        activeMarketMode = 0
        activeMallSubTab = 0
        activeJhCategory = "fb"
        activeTasksMode = 0
        activeSocialSubTab = 0
        activeRankType = "score"
        activeRankSubFilter = ""
        activeAutomationSubTab = 0
        activeGuideCategory = "all"
        activeGuideSearch = ""
        isShowingCompassSheet = false
        isShowingChatSheet = false
        isShowingGMPanel = false
        isShowingCommandInput = false
        hudDockBadges = [:]
        hudActionPills = []
        hudPackLinks = []
    }

    // MARK: - 全局通用 UI 指令引擎（SDUI v2：`ui_nav` / `ui_toast` / `ui_prompt` / `ui_action` / 全 dialog 通用 close & open）

    public func triggerTabRefresh(for tab: MudMainTab) {
        switch tab {
        case .jianghu:
            break
        case .characterPack:
            sendCommand("pack", fromAutomation: true)
            sendCommand("score", fromAutomation: true)
            sendCommand("score2", fromAutomation: true)
            sendCommand("score title", fromAutomation: true)
            if activeCharacterSection == 3 {
                sendCommand("store", fromAutomation: true)
            }
        case .martial:
            sendCommand("score", fromAutomation: true)
            sendCommand("cha", fromAutomation: true)
            if activeMartialSubTab == 2 {
                sendCommand("sbook", fromAutomation: true)
            }
        case .market:
            if activeMarketMode == 1 {
                sendCommand("pm list", fromAutomation: true)
            } else {
                sendCommand("shop", fromAutomation: true)
                sendCommand("pm list", fromAutomation: true)
            }
        case .realms:
            sendCommand("jh", fromAutomation: true)
        case .tasks:
            sendCommand("tasks", fromAutomation: true)
            sendCommand("events", fromAutomation: true)
        case .mail:
            sendCommand("message", fromAutomation: true)
            if let sid = selectedMailSenderId {
                sendCommand("message \(sid)", fromAutomation: true)
            }
        case .social:
            sendCommand("relation", fromAutomation: true)
            sendCommand("team", fromAutomation: true)
            sendCommand("party load", fromAutomation: true)
        case .rank:
            let cmd = activeRankSubFilter.isEmpty ? "stats \(activeRankType)" : "stats \(activeRankType) \(activeRankSubFilter)"
            sendCommand(cmd, fromAutomation: true)
        case .automation:
            sendCommand("ota", fromAutomation: true)
        case .cultivation:
            sendCommand("score", fromAutomation: true)
            switch activeCultivationSubTab {
            case .meridian:
                sendCommand("jingmai", fromAutomation: true)
            case .zichuang:
                sendCommand("zichuang", fromAutomation: true)
            case .shibing:
                let sel = shibingState.selectedId
                sendCommand(sel.isEmpty ? "shibing" : "shibing select \(sel)", fromAutomation: true)
                sendCommand("pack", fromAutomation: true)
            }
        case .guide:
            let ver = serverGuideBook?.version ?? ""
            sendCommand(ver.isEmpty ? "help sync" : "help sync \(ver)", fromAutomation: true)
        }
    }

    public func closeAllSheets(includeSdui: Bool = false) {
        isShowingVendorSheet = false
        isShowingMasterSheet = false
        isShowingTradeSheet = false
        isShowingFollowerPackSheet = false
        isShowingShenxingSheet = false
        isShowingCompassSheet = false
        isShowingChatSheet = false
        isShowingGMPanel = false
        isShowingCommandInput = false
        isShowingBuffFloat = false
        activeEntitySheet = nil
        selectedPackItemForDetail = nil
        selectedEquippedSlotForDetail = nil
        customForgeTargetItem = nil
        if includeSdui {
            dismissActiveSduiModal()
            activeWarnToast = nil
            pendingInputPrompt = nil
        }
    }

    public func setSheetVisibility(_ rawKey: String, isOpen: Bool) {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch key {
        case "all":
            if !isOpen { closeAllSheets(includeSdui: true) }
        case "shenxing":
            if isOpen {
                shenxingNotice = nil
                isShowingShenxingSheet = true
                sendCommand("shenxing", fromAutomation: true)
            } else {
                isShowingShenxingSheet = false
            }
        case "compass":
            if isOpen { compassInitialSegment = 0 }
            isShowingCompassSheet = isOpen
        case "map":
            if isOpen {
                compassInitialSegment = 1
                sendCommand("map", fromAutomation: true)
            }
            isShowingCompassSheet = isOpen
        case "chat", "channel":
            if isOpen { unreadChatCount = 0 }
            isShowingChatSheet = isOpen
        case "vendor", "list":
            isShowingVendorSheet = isOpen
        case "master":
            isShowingMasterSheet = isOpen
        case "trade":
            isShowingTradeSheet = isOpen
        case "follower_pack", "pack2":
            isShowingFollowerPackSheet = isOpen
        case "entity":
            if !isOpen { activeEntitySheet = nil }
        case "pack_detail":
            if !isOpen {
                selectedPackItemForDetail = nil
                selectedEquippedSlotForDetail = nil
            }
        case "custom_forge", "forge":
            if !isOpen { customForgeTargetItem = nil }
        case "buff":
            isShowingBuffFloat = isOpen
        case "sdui", "modal":
            if !isOpen { dismissActiveSduiModal() }
        case "warn", "toast":
            if !isOpen { activeWarnToast = nil }
        case "prompt", "input":
            if !isOpen { pendingInputPrompt = nil }
        case "command_input", "terminal":
            isShowingCommandInput = isOpen
        case "gm":
            isShowingGMPanel = isOpen ? isAdmin : false
        default:
            break
        }
    }

    public func applySubTabSelection(for tab: MudMainTab, rawTabAlias: String = "", subKey: String = "", filterKey: String = "") {
        let alias = rawTabAlias.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let sub = subKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let flt = filterKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveSub = sub.isEmpty ? alias : sub

        switch tab {
        case .characterPack:
            switch effectiveSub {
            case "0", "bag", "pack": activeCharacterSection = 0
            case "1", "equipped", "eq": activeCharacterSection = 1
            case "2", "score", "attr": activeCharacterSection = 2
            case "3", "warehouse", "store": activeCharacterSection = 3
            default: break
            }
            switch flt.lowercased() {
            case "-1", "all": activeBagFilterType = -1
            case "4", "equip", "eq": activeBagFilterType = 4
            case "0", "drug": activeBagFilterType = 0
            case "1", "book": activeBagFilterType = 1
            case "2", "gem", "stone": activeBagFilterType = 2
            case "3", "material", "mat": activeBagFilterType = 3
            default: break
            }

        case .martial:
            switch effectiveSub {
            case "0", "enable", "slots": activeMartialSubTab = 0
            case "1", "skills", "all": activeMartialSubTab = 1
            case "2", "bookshelf", "books", "sbook": activeMartialSubTab = 2
            default: break
            }

        case .market:
            switch effectiveSub {
            case "0", "mall", "shop": activeMarketMode = 0
            case "1", "auction", "pm": activeMarketMode = 1
            default: break
            }
            if let mallIdx = Int(flt), (0...2).contains(mallIdx) {
                activeMallSubTab = mallIdx
            }

        case .realms:
            if effectiveSub == "ar" || effectiveSub == "1" {
                activeJhCategory = "ar"
            } else if effectiveSub == "fb" || effectiveSub == "0" {
                activeJhCategory = "fb"
            }

        case .tasks:
            switch effectiveSub {
            case "0", "daily", "tasks", "task": activeTasksMode = 0
            case "1", "events", "event": activeTasksMode = 1
            default: break
            }

        case .cultivation:
            switch effectiveSub {
            case "0", "meridian", "jingmai": activeCultivationSubTab = .meridian
            case "1", "zichuang": activeCultivationSubTab = .zichuang
            case "2", "shibing": activeCultivationSubTab = .shibing
            default: break
            }

        case .social:
            switch effectiveSub {
            case "0", "relation", "follower": activeSocialSubTab = 0
            case "1", "team": activeSocialSubTab = 1
            case "2", "party": activeSocialSubTab = 2
            default: break
            }

        case .rank:
            if !sub.isEmpty {
                activeRankType = sub
            }
            if !filterKey.isEmpty {
                activeRankSubFilter = (flt == "all") ? "" : flt
            }

        case .automation:
            switch effectiveSub {
            case "0", "general", "ota": activeAutomationSubTab = 0
            case "1", "triggers", "macro": activeAutomationSubTab = 1
            case "2", "scripts", "js": activeAutomationSubTab = 2
            default: break
            }

        case .guide:
            if !sub.isEmpty {
                activeGuideCategory = sub
            }
            if !filterKey.isEmpty {
                activeGuideSearch = (flt == "clear") ? "" : flt
            }

        case .jianghu, .mail:
            break
        }
    }

    public func executeSduiButtonEffects(_ btn: MudSduiButton) {
        if !btn.copyText.isEmpty {
            UIPasteboard.general.string = btn.copyText
            WuxiaHaptics.notify(.success)
        }
        if !btn.closeTab.isEmpty {
            let ct = btn.closeTab.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if ct == "any" || ct == "all" || ct == "1" || ct == "true" {
                selectedTab = .jianghu
            } else if let target = MudMainTab.resolve(ct), selectedTab == target {
                selectedTab = .jianghu
            }
        }
        if !btn.openSheet.isEmpty {
            setSheetVisibility(btn.openSheet, isOpen: true)
        }
        if !btn.openTab.isEmpty, let targetTab = MudMainTab.resolve(btn.openTab) {
            applySubTabSelection(for: targetTab, rawTabAlias: btn.openTab, subKey: btn.openSubTab)
            selectedTab = targetTab
            if targetTab != .jianghu && btn.cmd.isEmpty {
                triggerTabRefresh(for: targetTab)
            }
        } else if !btn.openSubTab.isEmpty && selectedTab != .jianghu {
            applySubTabSelection(for: selectedTab, subKey: btn.openSubTab)
        }
    }

    private func handleUniversalDialogNavigation(dialogName: String, data: MudJSONValue) -> Bool {
        // 1. 任意 dialog 支持携带 `open_tab` / `sub_tab` 实现服务端一键深链跳页
        let openTabRaw = data["open_tab"].stringValue
        let subTabRaw = data["sub_tab"].stringValue
        if !openTabRaw.isEmpty, let targetTab = MudMainTab.resolve(openTabRaw) {
            applySubTabSelection(for: targetTab, rawTabAlias: openTabRaw, subKey: subTabRaw)
            selectedTab = targetTab
        } else if data["open"].boolValue, let mappedTab = Self.defaultTabForDialog(dialogName) {
            applySubTabSelection(for: mappedTab, rawTabAlias: dialogName, subKey: subTabRaw)
            selectedTab = mappedTab
        } else if !subTabRaw.isEmpty, let mappedTab = Self.defaultTabForDialog(dialogName) {
            applySubTabSelection(for: mappedTab, rawTabAlias: dialogName, subKey: subTabRaw)
        }

        // 2. 全部 18+ 类 dialog 统一支持 `close: 1` / `close: true` / `close: "all"` 关闭对应原生面板或抽屉
        guard !data["close"].isNull else { return false }
        let closeStr = data["close"].stringValue.lowercased()
        let shouldClose = data["close"].boolValue || closeStr == "all" || closeStr == "any"
        guard shouldClose else { return false }

        if closeStr == "all" {
            closeAllSheets(includeSdui: false)
            selectedTab = .jianghu
        } else {
            switch dialogName {
            case "list":
                isShowingVendorSheet = false
            case "master":
                isShowingMasterSheet = false
            case "trade":
                isShowingTradeSheet = false
            case "pack2":
                isShowingFollowerPackSheet = false
            case "shenxing":
                isShowingShenxingSheet = false
            case "jh":
                if selectedTab == .realms || selectedTab == .tasks {
                    selectedTab = .jianghu
                }
            default:
                if closeStr == "any" {
                    selectedTab = .jianghu
                } else if let mappedTab = Self.defaultTabForDialog(dialogName) {
                    if selectedTab == mappedTab {
                        selectedTab = .jianghu
                    }
                }
            }
        }

        if dialogName == "events" {
            sendCommand("events", fromAutomation: true)
        }
        return true
    }

    private static func defaultTabForDialog(_ dialogName: String) -> MudMainTab? {
        switch dialogName {
        case "pack", "score": return .characterPack
        case "skills": return .martial
        case "shop", "pm": return .market
        case "jh": return .realms
        case "tasks", "events": return .tasks
        case "message": return .mail
        case "relation", "team", "party": return .social
        case "stats": return .rank
        case "ota": return .automation
        case "jingmai", "shibing", "zichuang": return .cultivation
        default: return nil
        }
    }

    private func handleUiNavPacket(_ data: MudJSONValue) {
        if data["close_all"].boolValue {
            closeAllSheets(includeSdui: true)
            selectedTab = .jianghu
        } else if data["close_sheets"].boolValue {
            closeAllSheets(includeSdui: false)
        }

        if !data["close"].isNull {
            if let closeTarget = data["close"].string, !closeTarget.isEmpty {
                let lowered = closeTarget.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if lowered == "all" {
                    closeAllSheets(includeSdui: true)
                    selectedTab = .jianghu
                } else if lowered == "any" || lowered == "tab" || lowered == "true" || lowered == "1" {
                    selectedTab = .jianghu
                } else if let targetTab = MudMainTab.resolve(lowered) {
                    if selectedTab == targetTab {
                        selectedTab = .jianghu
                    }
                } else {
                    setSheetVisibility(lowered, isOpen: false)
                }
            } else if data["close"].boolValue {
                selectedTab = .jianghu
            }
        }

        let sheetName = data["sheet"].stringValue
        if !sheetName.isEmpty {
            let shouldOpen = data["sheet_open"].isNull ? !data["close_sheet"].boolValue : data["sheet_open"].boolValue
            setSheetVisibility(sheetName, isOpen: shouldOpen)
        }

        let rawTab = data["tab"].string ?? data["open"].stringValue
        let subKey = data["sub"].string ?? data["sub_tab"].stringValue
        let filterKey = data["filter"].stringValue
        if !rawTab.isEmpty, let targetTab = MudMainTab.resolve(rawTab) {
            applySubTabSelection(for: targetTab, rawTabAlias: rawTab, subKey: subKey, filterKey: filterKey)
            selectedTab = targetTab
            let shouldRefresh = data["refresh"].isNull ? true : data["refresh"].boolValue
            if shouldRefresh && targetTab != .jianghu {
                triggerTabRefresh(for: targetTab)
            }
        } else if !subKey.isEmpty || !filterKey.isEmpty {
            applySubTabSelection(for: selectedTab, subKey: subKey, filterKey: filterKey)
        }

        if let singleCmd = data["cmd"].string, !singleCmd.isEmpty {
            sendCommand(singleCmd, fromAutomation: data["silent"].boolValue)
        }
        if let cmdArr = data["cmds"].array {
            for c in cmdArr {
                let s = c.stringValue
                if !s.isEmpty {
                    sendCommand(s, fromAutomation: data["silent"].boolValue)
                }
            }
        }
    }

    private func triggerHapticByName(_ rawMode: String, defaultMode: String) {
        let mode = (rawMode.isEmpty ? defaultMode : rawMode).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch mode {
        case "none", "off", "silent", "0":
            break
        case "light", "tap":
            WuxiaHaptics.lightTap()
        case "success", "ok":
            WuxiaHaptics.notify(.success)
        case "error", "danger":
            WuxiaHaptics.notify(.error)
        default:
            WuxiaHaptics.notify(.warning)
        }
    }

    private func handleUiToastPacket(_ data: MudJSONValue, isLegacyWarn: Bool) {
        if data["close"].boolValue {
            activeWarnToast = nil
            return
        }
        let content = data["content"].string ?? data["text"].stringValue
        guard !content.isEmpty else { return }
        let cmds = parseCommandButtons(data["cmds"])
        let kind = data["kind"].stringValue
        let title = MudRichText.stripAllTags(data["title"].stringValue)
        let icon = data["icon"].string ?? (isLegacyWarn ? "" : "sparkles")
        let tintTag = data["tint"].string ?? data["color"].string ?? (isLegacyWarn ? "" : "HIY")
        let toast = MudWarnToast(
            rawContent: content,
            commands: cmds,
            kind: kind,
            title: title,
            icon: icon,
            tintTag: tintTag
        )
        if kind == "quest_next" && isShowingVendorSheet {
            isShowingVendorSheet = false
        }
        activeWarnToast = toast
        let defaultHaptic = isLegacyWarn ? (kind == "quest_next" ? "success" : "warning") : "none"
        triggerHapticByName(data["haptic"].stringValue, defaultMode: defaultHaptic)

        let autoMs = data["duration_ms"].int ?? data["time"].int ?? (isLegacyWarn ? 0 : 2800)
        if cmds.isEmpty && autoMs > 0 {
            let toastId = toast.id
            let delayNs = UInt64(max(800, min(autoMs, 20000))) * 1_000_000
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: delayNs)
                if self?.activeWarnToast?.id == toastId {
                    self?.activeWarnToast = nil
                }
            }
        }
    }

    private func handleUiPromptPacket(_ data: MudJSONValue) {
        if data["close"].boolValue {
            pendingInputPrompt = nil
            return
        }
        let title = MudRichText.stripAllTags(data["title"].string ?? "江湖输入")
        let msg = MudRichText.stripAllTags(data["message"].string ?? data["prompt"].stringValue)
        pendingInputPrompt = MudPendingInputPrompt(
            title: title,
            promptText: msg,
            placeholder: MudRichText.stripAllTags(data["placeholder"].string ?? "请输入内容"),
            cancelCommand: data["cancel_cmd"].stringValue,
            defaultValue: data["default_value"].stringValue,
            submitLabel: MudRichText.stripAllTags(data["submit_label"].string ?? "确认提交"),
            cancelLabel: MudRichText.stripAllTags(data["cancel_label"].string ?? "取消"),
            cmdTemplate: data["cmd_template"].stringValue,
            keyboard: data["keyboard"].string ?? "text"
        )
        triggerHapticByName(data["haptic"].stringValue, defaultMode: "light")
    }

    private func handleUiActionPacket(_ data: MudJSONValue) {
        if let copyStr = data["copy_text"].string ?? data["copy"].string, !copyStr.isEmpty {
            UIPasteboard.general.string = copyStr
        }
        if let hap = data["haptic"].string, !hap.isEmpty {
            triggerHapticByName(hap, defaultMode: "light")
        }
        if data["clear_log"].boolValue {
            logLines.removeAll()
            pausedUnreadLogCount = 0
        }
        if data["scroll_bottom"].boolValue {
            autoScrollLog = true
            logScrollRevision &+= 1
        }
        if let toastText = data["toast"].string, !toastText.isEmpty {
            handleUiToastPacket(.object([
                "content": .string(toastText),
                "icon": .string(data["icon"].string ?? "checkmark.circle.fill"),
                "tint": .string(data["tint"].string ?? "HIG"),
                "duration_ms": .int(data["duration_ms"].int ?? 2200),
                "haptic": .string("none")
            ]), isLegacyWarn: false)
        }
        let delayMs = max(0, min(30000, data["delay_ms"].intValue))
        var cmdsToRun: [String] = []
        if let single = data["cmd"].string, !single.isEmpty {
            cmdsToRun.append(single)
        }
        if let arr = data["cmds"].array {
            cmdsToRun.append(contentsOf: arr.map(\.stringValue).filter { !$0.isEmpty })
        }
        if !cmdsToRun.isEmpty {
            let silent = data["silent"].boolValue
            if delayMs > 0 {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: UInt64(delayMs) * 1_000_000)
                    guard let self else { return }
                    for c in cmdsToRun {
                        self.sendCommand(c, fromAutomation: silent)
                    }
                }
            } else {
                for c in cmdsToRun {
                    sendCommand(c, fromAutomation: silent)
                }
            }
        }
    }

    // MARK: - 神行快速移动与特殊地点校验

    public var effectiveShenxingSaveState: (canSave: Bool, reason: String) {
        if !roomPath.isEmpty && shenxingSyncedPath == roomPath {
            return (shenxingCanSaveCurrent, shenxingBlockReason)
        }
        let fallbackReason = Self.localSpecialRoomBlockReason(path: roomPath, myFamilyName: myScore.family)
        return (fallbackReason.isEmpty, fallbackReason)
    }

    public static func localSpecialRoomBlockReason(path: String, myFamilyName: String) -> String {
        let p = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty else { return "当前位置未知，不可保存" }
        let prefixRules: [(String, String)] = [
            ("bj/", "京城与关外副本秘境属特殊地点，不可保存"),
            ("yz/lw/", "树林副本属特殊地点，不可保存"),
            ("yz/cuifu/", "财主家副本属特殊地点，不可保存"),
            ("yz/lmw/", "流氓巷副本属特殊地点，不可保存"),
            ("yz/lcy/", "丽春院副本属特殊地点，不可保存"),
            ("yz/by/", "兵营副本属特殊地点，不可保存"),
            ("yz/hy/", "黑鹰禁地属特殊地点，不可保存"),
            ("yz/leitai/", "比武擂台属特殊地点，不可保存"),
            ("home/", "私人住宅内部不可保存（请使用快捷神行「回住宅」）"),
            ("banghui/", "帮会驻地内部不可保存（请使用快捷神行「回帮会」）"),
            ("bangpai/", "帮会驻地内部不可保存（请使用快捷神行「回帮会」）"),
            ("kezhan/", "客栈客房属特殊地点，不可保存"),
            ("new/", "新手引导室属特殊地点，不可保存")
        ]
        for (prefix, msg) in prefixRules where p.hasPrefix(prefix) {
            return msg
        }
        if p.hasPrefix("wudao/") && p != "wudao/men" {
            return "武道塔挑战层属特殊地点，不可保存"
        }
        if p.hasPrefix("xiangyang/") && p != "xiangyang/guangchang" {
            return "襄阳城防战区属特殊地点，不可保存"
        }
        let exactRules: [String: String] = [
            "huashan/qiaobi": "悬崖峭壁秘境属特殊地点，不可保存",
            "huashan/shangu": "舍身崖底秘境属特殊地点，不可保存",
            "huashan/pingdi": "舍身崖底秘境属特殊地点，不可保存",
            "huashan/xiaowu": "隐居剑庐秘境属特殊地点，不可保存",
            "huashan/jueding": "落雁峰绝顶秘境属特殊地点，不可保存",
            "yz/tree1": "大榕树顶隐秘处属特殊地点，不可保存",
            "shashou/ange1": "杀手楼暗阁迷阵属特殊地点，不可保存",
            "shashou/ange2": "杀手楼暗阁迷阵属特殊地点，不可保存",
            "shashou/ange3": "杀手楼暗阁迷阵属特殊地点，不可保存"
        ]
        if let exact = exactRules[p] {
            return exact
        }
        let sectMap: [(prefix: String, entrance: String, sectLabel: String)] = [
            ("wd/", "wd/guangchang", "武当派"),
            ("shaolin/", "shaolin/guangchang", "少林派"),
            ("huashan/", "huashan/zhenyue", "华山派"),
            ("emei/", "emei/jinding", "峨眉派"),
            ("xiaoyao/", "xiaoyao/qingcaop", "逍遥派"),
            ("gaibang/", "gaibang/shudong", "丐帮"),
            ("shashou/", "shashou/damen", "杀手楼")
        ]
        let fam = MudRichText.stripAllTags(myFamilyName).trimmingCharacters(in: .whitespacesAndNewlines)
        if !fam.isEmpty {
            for rule in sectMap where p.hasPrefix(rule.prefix) && p != rule.entrance {
                if !fam.contains(rule.sectLabel.replacingOccurrences(of: "派", with: "")) {
                    return "非\(rule.sectLabel)弟子不可保存他派内部地点"
                }
            }
        }
        return ""
    }

    private func handleShenxingDialog(_ data: MudJSONValue) {
        if data["close"].boolValue {
            isShowingShenxingSheet = false
            return
        }
        if let cur = data["curPath"].string {
            shenxingSyncedPath = cur
        }
        if data["canSave"].bool != nil {
            shenxingCanSaveCurrent = data["canSave"].boolValue
            shenxingBlockReason = MudRichText.stripAllTags(data["reason"].stringValue)
        }
        if let maxVal = data["max"].int, maxVal > 0 {
            shenxingMaxCount = maxVal
        }
        if let arr = data["items"].array {
            shenxingBookmarks = arr.enumerated().compactMap { idx, entry in
                guard let cols = entry.array, cols.count >= 2 else { return nil }
                let path = cols[0].stringValue
                guard !path.isEmpty else { return nil }
                let alias = MudRichText.stripAllTags(cols[1].stringValue)
                let rName = cols.count > 2 ? MudRichText.stripAllTags(cols[2].stringValue) : alias
                return MudShenxingBookmark(
                    index: idx,
                    path: path,
                    alias: alias.isEmpty ? rName : alias,
                    roomName: rName
                )
            }
        }
        if let notice = data["notice"].string, !notice.isEmpty {
            let isErr = data["error"].boolValue
            shenxingNotice = (MudRichText.stripAllTags(notice), isErr)
            if isErr {
                WuxiaHaptics.notify(.warning)
            } else {
                WuxiaHaptics.notify(.success)
            }
        }
    }
}
