import SwiftUI

// MARK: - 江湖宝典 · 分类玩法攻略百科（主屏右侧「榜单」下方「帮助」悬浮窗）

private enum GuideCategory: String, CaseIterable, Identifiable {
    case all = "全部"
    case beginner = "新手与四维"
    case realm = "武道七境"
    case sect = "门派与武学"
    case daily = "日常与历练"
    case meridian = "大小周天"
    case equip = "神兵与精炼"
    case shibing = "本命十兵"
    case world = "坊市与奇遇"

    var id: String { rawValue }

    var sfSymbol: String {
        switch self {
        case .all: return "square.grid.2x2.fill"
        case .beginner: return "sparkles"
        case .realm: return "flame.fill"
        case .sect: return "figure.martial.arts"
        case .daily: return "scroll.fill"
        case .meridian: return "circle.hexagongrid.fill"
        case .equip: return "hammer.fill"
        case .shibing: return "bolt.horizontal.fill"
        case .world: return "building.columns.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .all: return WuxiaTheme.bronzeGold
        case .beginner: return WuxiaTheme.jadeGreen
        case .realm: return WuxiaTheme.cinnabarRed
        case .sect: return WuxiaTheme.qiAzure
        case .daily: return WuxiaTheme.bronzeGold
        case .meridian: return WuxiaTheme.mudColor("HIZ")
        case .equip: return WuxiaTheme.mudColor("HIO")
        case .shibing: return WuxiaTheme.mudColor("ORD")
        case .world: return WuxiaTheme.mudColor("HIC")
        }
    }
}

private enum GuideQuickJump: Equatable {
    case tab(MudMainTab)
    case cultivation(MudCultivationSubTab)
    case command(label: String, cmd: String)

    var label: String {
        switch self {
        case .tab(.characterPack): return "打开人物面板"
        case .tab(.martial): return "打开武学面板"
        case .tab(.market): return "前往江湖坊市"
        case .tab(.realms): return "打开江湖副本"
        case .tab(.tasks): return "打开江湖历练"
        case .tab(.rank): return "查看江湖风云榜"
        case .tab: return "前往对应面板"
        case .cultivation(.meridian): return "打开奇经八脉"
        case .cultivation(.zichuang): return "打开自创武功"
        case .cultivation(.shibing): return "打开本命十兵"
        case let .command(lbl, _): return lbl
        }
    }

    var icon: String {
        switch self {
        case .tab(let t): return t.sfSymbol
        case .cultivation(.meridian): return "circle.hexagongrid.fill"
        case .cultivation(.zichuang): return "scroll.fill"
        case .cultivation(.shibing): return "bolt.horizontal.fill"
        case .command: return "sparkles"
        }
    }

    static func fromServerCode(_ code: String) -> GuideQuickJump? {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        switch trimmed {
        case "tab:characterPack": return .tab(.characterPack)
        case "tab:martial": return .tab(.martial)
        case "tab:market": return .tab(.market)
        case "tab:realms": return .tab(.realms)
        case "tab:tasks": return .tab(.tasks)
        case "tab:rank": return .tab(.rank)
        case "cultivation:meridian": return .cultivation(.meridian)
        case "cultivation:zichuang": return .cultivation(.zichuang)
        case "cultivation:shibing": return .cultivation(.shibing)
        default:
            if trimmed.hasPrefix("cmd:") {
                let rest = String(trimmed.dropFirst(4))
                let parts = rest.split(separator: "|", maxSplits: 1).map(String.init)
                if parts.count == 2 {
                    return .command(label: parts[0], cmd: parts[1])
                } else if !rest.isEmpty {
                    return .command(label: "立即前往", cmd: rest)
                }
            }
            return nil
        }
    }
}

private struct DisplayGuideCategory: Identifiable, Equatable {
    let id: String
    let name: String
    let sfSymbol: String
    let accentColor: Color
}

private struct GuideHighlightRow: Identifiable {
    let id = UUID()
    let badge: String
    let detail: String
}

private struct GuideArticle: Identifiable {
    let id: String
    let category: GuideCategory
    var categoryId: String = ""
    var categoryName: String = ""
    var categoryIcon: String = ""
    var customAccent: Color?
    let title: String
    let subtitle: String
    let bullets: [String]
    let tableRows: [GuideHighlightRow]
    let tip: String?
    let quickJump: GuideQuickJump?

    var effectiveCategoryId: String {
        if !categoryId.isEmpty { return categoryId }
        switch category {
        case .all: return "all"
        case .beginner: return "beginner"
        case .realm: return "realm"
        case .sect: return "sect"
        case .daily: return "daily"
        case .meridian: return "meridian"
        case .equip: return "equip"
        case .shibing: return "shibing"
        case .world: return "world"
        }
    }

    var effectiveCategoryName: String {
        categoryName.isEmpty ? category.rawValue : categoryName
    }

    var effectiveCategoryIcon: String {
        categoryIcon.isEmpty ? category.sfSymbol : categoryIcon
    }

    var effectiveAccent: Color {
        customAccent ?? category.accentColor
    }

    func matches(_ keyword: String) -> Bool {
        let kw = keyword.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !kw.isEmpty else { return true }
        if title.lowercased().contains(kw) || subtitle.lowercased().contains(kw) { return true }
        if effectiveCategoryName.lowercased().contains(kw) { return true }
        if bullets.contains(where: { $0.lowercased().contains(kw) }) { return true }
        if tableRows.contains(where: { $0.badge.lowercased().contains(kw) || $0.detail.lowercased().contains(kw) }) { return true }
        if let tip, tip.lowercased().contains(kw) { return true }
        return false
    }
}

struct GuideTabView: View {
    @Bindable var store: MudGameStore
    @State private var expandedIds: Set<String> = ["beginner_stats", "realm_ladder"]

    private var activeCategories: [DisplayGuideCategory] {
        if let book = store.serverGuideBook, !book.categories.isEmpty {
            return book.categories.map { c in
                DisplayGuideCategory(
                    id: c.id,
                    name: c.name,
                    sfSymbol: c.icon,
                    accentColor: WuxiaTheme.mudColor(c.color)
                )
            }
        }
        return GuideCategory.allCases.map { c in
            let cid: String = {
                switch c {
                case .all: return "all"
                case .beginner: return "beginner"
                case .realm: return "realm"
                case .sect: return "sect"
                case .daily: return "daily"
                case .meridian: return "meridian"
                case .equip: return "equip"
                case .shibing: return "shibing"
                case .world: return "world"
                }
            }()
            return DisplayGuideCategory(id: cid, name: c.rawValue, sfSymbol: c.sfSymbol, accentColor: c.accentColor)
        }
    }

    private var activeArticles: [GuideArticle] {
        if let book = store.serverGuideBook, !book.articles.isEmpty {
            let catMap = Dictionary(uniqueKeysWithValues: activeCategories.map { ($0.id, $0) })
            return book.articles.map { a in
                let cInfo = catMap[a.category]
                return GuideArticle(
                    id: a.id,
                    category: .beginner,
                    categoryId: a.category,
                    categoryName: cInfo?.name ?? a.category,
                    categoryIcon: cInfo?.sfSymbol ?? "book.fill",
                    customAccent: cInfo?.accentColor ?? WuxiaTheme.bronzeGold,
                    title: a.title,
                    subtitle: a.subtitle,
                    bullets: a.bullets,
                    tableRows: a.tableRows.map { GuideHighlightRow(badge: $0.badge, detail: $0.detail) },
                    tip: a.tip.isEmpty ? nil : a.tip,
                    quickJump: GuideQuickJump.fromServerCode(a.quickJump)
                )
            }
        }
        return Self.articles
    }

    private var filteredArticles: [GuideArticle] {
        activeArticles.filter { item in
            let catOK = (store.activeGuideCategory == "all" || item.effectiveCategoryId == store.activeGuideCategory)
            return catOK && item.matches(store.activeGuideSearch)
        }
    }

    private var isSearching: Bool {
        !store.activeGuideSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            searchAndToolbarHeader
            categoryChipsBar
            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if filteredArticles.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 28))
                                .foregroundStyle(WuxiaTheme.mutedInk)
                            Text("未找到与「\(store.activeGuideSearch)」相关的攻略条目")
                                .font(WuxiaTheme.subheadlineFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                            Button {
                                WuxiaHaptics.lightTap()
                                store.activeGuideSearch = ""
                                store.activeGuideCategory = "all"
                            } label: {
                                Text("重置筛选条件")
                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(WuxiaTheme.bronzeGold.opacity(0.14), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 46)
                    } else {
                        ForEach(filteredArticles) { article in
                            articleCard(article)
                        }
                    }
                }
                .padding(12)
            }
        }
        .background(WuxiaTheme.canvasBackground)
        .onAppear {
            let ver = store.serverGuideBook?.version ?? ""
            store.sendCommand(ver.isEmpty ? "help sync" : "help sync \(ver)", fromAutomation: true)
        }
    }

    // MARK: - 顶部搜索与全部展开/折叠栏

    private var searchAndToolbarHeader: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(WuxiaTheme.mutedInk)

                TextField("搜攻略：悟性 / 任督二脉 / 三花聚顶 / 精炼 / 十兵…", text: $store.activeGuideSearch)
                    .font(WuxiaTheme.captionFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                if !store.activeGuideSearch.isEmpty {
                    Button {
                        WuxiaHaptics.lightTap()
                        store.activeGuideSearch = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(WuxiaTheme.mutedInk)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(WuxiaTheme.hairlineBorder, lineWidth: 0.8)
            )

            let allShownIds = Set(filteredArticles.map(\.id))
            let allExpanded = !allShownIds.isEmpty && allShownIds.isSubset(of: expandedIds)
            Button {
                WuxiaHaptics.lightTap()
                withAnimation(.easeInOut(duration: 0.16)) {
                    if allExpanded {
                        expandedIds.subtract(allShownIds)
                    } else {
                        expandedIds.formUnion(allShownIds)
                    }
                }
            } label: {
                Text(allExpanded ? "全收起" : "全展开")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                    .padding(.horizontal, 9)
                    .frame(height: 32)
                    .background(WuxiaTheme.bronzeGold.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.42), lineWidth: 0.8)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.top, 9)
        .padding(.bottom, 5)
        .background(WuxiaTheme.cardBackground)
    }

    // MARK: - 横向分类胶囊栏

    private var categoryChipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(activeCategories) { cat in
                    let isSelected = store.activeGuideCategory == cat.id
                    Button {
                        WuxiaHaptics.lightTap()
                        withAnimation(.easeInOut(duration: 0.15)) {
                            store.activeGuideCategory = cat.id
                            if cat.id != "all", let first = activeArticles.first(where: { $0.effectiveCategoryId == cat.id }) {
                                expandedIds.insert(first.id)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: cat.sfSymbol)
                                .font(.system(size: 10.5, weight: .bold))
                            Text(cat.name)
                                .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                        }
                        .foregroundStyle(isSelected ? Color.white : cat.accentColor)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(
                            Capsule()
                                .fill(isSelected ? cat.accentColor : cat.accentColor.opacity(0.13))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(cat.accentColor.opacity(isSelected ? 0.9 : 0.35), lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .background(WuxiaTheme.cardBackground)
    }

    // MARK: - 单条攻略折叠卡片

    private func articleCard(_ article: GuideArticle) -> some View {
        let isOpen = isSearching || expandedIds.contains(article.id)
        let accent = article.effectiveAccent

        return WuxiaCard(padding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Button {
                    WuxiaHaptics.lightTap()
                    withAnimation(.easeInOut(duration: 0.16)) {
                        if expandedIds.contains(article.id) {
                            expandedIds.remove(article.id)
                        } else {
                            expandedIds.insert(article.id)
                        }
                    }
                } label: {
                    HStack(alignment: .center, spacing: 9) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(accent.opacity(0.15))
                                .frame(width: 30, height: 30)
                            Image(systemName: article.effectiveCategoryIcon)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(accent)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(article.effectiveCategoryName)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(accent)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 4))

                                Text(article.title)
                                    .font(WuxiaTheme.sectionSerifFont)
                                    .foregroundStyle(WuxiaTheme.primaryInk)
                                    .lineLimit(1)
                            }
                            Text(article.subtitle)
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                .lineLimit(isOpen ? 2 : 1)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: 4)

                        Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(WuxiaTheme.mutedInk)
                            .frame(width: 24, height: 24)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isOpen {
                    Divider()

                    if !article.bullets.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(article.bullets.enumerated()), id: \.offset) { _, line in
                                HStack(alignment: .top, spacing: 6) {
                                    Text("◆")
                                        .font(.system(size: 10))
                                        .foregroundStyle(accent)
                                        .padding(.top, 3)
                                    Text(line)
                                        .font(WuxiaTheme.logBodyFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                        .lineSpacing(3)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }

                    if !article.tableRows.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(article.tableRows) { row in
                                HStack(alignment: .top, spacing: 8) {
                                    Text(row.badge)
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundStyle(accent)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .frame(minWidth: 82, alignment: .center)
                                        .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))

                                    Text(row.detail)
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                        .lineSpacing(2.5)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(.top, 2)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    WuxiaTheme.elevatedSlotBackground.opacity(0.68),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                )
                            }
                        }
                    }

                    if let tip = article.tip, !tip.isEmpty {
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: "lightbulb.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                                .padding(.top, 1)
                            Text(tip)
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                                .lineSpacing(2.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            WuxiaTheme.bronzeGold.opacity(0.11),
                            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.35), lineWidth: 0.8)
                        )
                    }

                    if let jump = article.quickJump {
                        HStack {
                            Spacer()
                            Button {
                                WuxiaHaptics.lightTap()
                                performQuickJump(jump)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: jump.icon)
                                        .font(.system(size: 11, weight: .bold))
                                    Text(jump.label)
                                        .font(.system(size: 12, weight: .semibold))
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .foregroundStyle(accent)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(accent.opacity(0.14), in: Capsule())
                                .overlay(Capsule().strokeBorder(accent.opacity(0.45), lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func performQuickJump(_ jump: GuideQuickJump) {
        switch jump {
        case .tab(let target):
            store.selectedTab = target
            switch target {
            case .characterPack:
                store.sendCommand("pack", fromAutomation: true)
                store.sendCommand("score", fromAutomation: true)
                store.sendCommand("score2", fromAutomation: true)
            case .martial:
                store.sendCommand("score", fromAutomation: true)
                store.sendCommand("cha", fromAutomation: true)
            case .market:
                store.sendCommand("shop", fromAutomation: true)
                store.sendCommand("pm list", fromAutomation: true)
            case .realms:
                store.sendCommand("jh", fromAutomation: true)
            case .tasks:
                store.sendCommand("tasks", fromAutomation: true)
                store.sendCommand("events", fromAutomation: true)
            case .rank:
                store.sendCommand("stats score", fromAutomation: true)
            default:
                break
            }
        case .cultivation(let sub):
            store.activeCultivationSubTab = sub
            store.selectedTab = .cultivation
            store.sendCommand("score", fromAutomation: true)
            switch sub {
            case .meridian:
                store.sendCommand("jingmai", fromAutomation: true)
            case .zichuang:
                store.sendCommand("zichuang", fromAutomation: true)
            case .shibing:
                store.sendCommand("shibing", fromAutomation: true)
                store.sendCommand("pack", fromAutomation: true)
            }
        case let .command(_, cmd):
            store.selectedTab = .jianghu
            store.sendCommand(cmd)
        }
    }

    // MARK: - 全系统权威攻略数据（与现网服务端公式 100% 同步）

    private static let articles: [GuideArticle] = [
        // ==================== 1. 新手与四维 ====================
        GuideArticle(
            id: "beginner_stats",
            category: .beginner,
            title: "先天四维属性与悟性机制详解",
            subtitle: "创角四维单项 15~30、总和 80；前中期高悟性冲级，成型后洗髓转实战",
            bullets: [
                "角色拥有「臂力、根骨、身法、悟性」四项核心属性，均分为【先天属性】（创角分配、突破与经脉奇穴奖励）和【后天属性】（武学被动、装备精炼、经脉穴位加成）。",
                "悟性不减少武功升级所需的总潜能（单级熟练度固定为 (等级+1)×(品阶+1)×5），也不增加任何直接战斗面板；但【先天悟性】在请教(xue)和练习(lianxi)公式中享受双重乘算（既加基础基数，又额外提供等同于先天悟性%的效率加成），还能加快无潜能研读秘籍(study)的速度！"
            ],
            tableRows: [
                GuideHighlightRow(badge: "臂力 STR", detail: "提升【攻击】与【招架】并附加少量防御，外功破防核心属性。"),
                GuideHighlightRow(badge: "根骨 CON", detail: "大幅提升【气血上限】与【防御】，配合内功转化率决定生存能力。"),
                GuideHighlightRow(badge: "身法 DEX", detail: "提升【命中】、【躲闪】与【暴击率】（每 10 点有效身法 +1% 暴击）。"),
                GuideHighlightRow(badge: "悟性 INT", detail: "大幅提升请教/练习/读书速度；总悟性 ≥80 在青草坪珍珑奇遇稀有率 +10%。")
            ],
            tip: "养成策略：发育期建议拉高先天悟性并优先去扬州书院找朱熹学满《读书写字》（10 倍请教速度且浩然气可减免学识技能潜能消耗）；大后期技能成型冲塔/比武时，可用「洗髓丹」将先天点改投臂力、根骨或身法。",
            quickJump: .tab(.characterPack)
        ),
        GuideArticle(
            id: "beginner_route",
            category: .beginner,
            title: "萌新开荒黄金路线与扬州地标",
            subtitle: "新手引导 → 书院读书/武馆百级 → 拜入七大门派 → 每日必做闭环",
            bullets: [
                "第一步（基础筑基）：完成新手训练室引导后，先到【扬州武馆】找教习将基本内功、拳脚、招架、轻功学至 100 级，再去【扬州书院】找朱熹修习《读书写字》堆高后天悟性。",
                "第二步（拜师入派）：前往心仪门派找入门师父拜师（点击任意师父在面板点「查看」即可弹窗预览其所授全部武功与激发状态），装备激发一门本门内功后，打坐将最大内力修至 1,000 即可找金古易晋升【武士】。",
                "第三步（日常滚雪球）：每日坚持完成「门派请安 + 师门历练 20 环 + 衙门追捕 20 环 + 副本 20 次 + 世界 BOSS 5 次」，闲暇离线或挂机时保持「打坐 / 练习 / 挖矿」。"
            ],
            tableRows: [
                GuideHighlightRow(badge: "扬州武庙", detail: "绝对安全区与死亡复活点，内设巫师会客方向，调息挂机首选。"),
                GuideHighlightRow(badge: "扬州钱庄", detail: "存取黄金与白银，身上大额现银及时存入钱庄更稳妥。"),
                GuideHighlightRow(badge: "扬州药铺", detail: "平一指坐镇，可购置基础金创/引气丹药及研习本草炼药之术。"),
                GuideHighlightRow(badge: "打铁铺后院", detail: "由扬州打铁铺穿入【中庭小院 → 铸剑庐】，干将莫邪传授自制神兵锻造。"),
                GuideHighlightRow(badge: "金古易", detail: "坐镇扬州印证天下武者修为，满足条件时点击「提升境界」破境升阶。")
            ],
            tip: "善用主屏右上角「舆图」查看区域拓扑与房间方向，以及右侧「神行」将常用NPC房间（如本门师父、金古易、铸剑庐、衙门正厅）收藏为快捷传送点。",
            quickJump: nil
        ),

        // ==================== 2. 武道七境 ====================
        GuideArticle(
            id: "realm_ladder",
            category: .realm,
            title: "武道七大境界完整突破门槛表",
            subtitle: "普通百姓 → 武士 → 武师 → 宗师 → 武圣 → 武帝 → 武神五尊号",
            bullets: [
                "角色武道境界共分七阶（0~6 阶）。除「普通百姓 → 武士」校验四项基础武功外，自「武士 → 武师」起均要求【五项已激发的特殊武功】（特殊内功、轻功、招架、拳脚 + 任意一种兵刃或暗器，且对应基础槽位亦达标）同时达到目标等级。",
                "武功等级上限由「实战经验」与「当前境界系数」共同决定：普通百姓 ∛(经验×10)、武士 ×20、武师 ×30、宗师 ×40、武圣 ×50、武帝/武神 ×60。卡武功上限时请先刷实战经验或突破境界。"
            ],
            tableRows: [
                GuideHighlightRow(badge: "1阶 武士", detail: "基本内/拳/招/轻均 100 级 + 至少激发 1 门特殊武功 + 最大内力 ≥ 1,000（找金古易）。"),
                GuideHighlightRow(badge: "2阶 武师", detail: "五项特殊武功均 300 级 + 最大内力 ≥ 10,000（找金古易）。"),
                GuideHighlightRow(badge: "3阶 宗师", detail: "五项特殊武功均 800 级 + 最大内力 ≥ 100,000 + 贯通经脉【任脉+督脉】（找金古易）。"),
                GuideHighlightRow(badge: "4阶 武圣", detail: "五项特殊武功均 1,500 级 + 最大内力 ≥ 500,000 + 华山绝顶凝成【三花聚顶 3/3】（找金古易）。"),
                GuideHighlightRow(badge: "5阶 武帝", detail: "五项特殊武功均 2,200 级 + 最大内力 ≥ 1,200,000 → 先找金古易指路，再赴【武道塔入口】找守门人问鼎武帝。"),
                GuideHighlightRow(badge: "6阶 武神", detail: "五项特殊武功均 3,000 级 + 华山绝顶修成【五气朝元】+ 通关武道塔 99 层登顶击败青龙/白虎/玄武/朱雀聚齐【四象真魂】，证道自选「武神/剑神/刀皇/兵主/战神」尊号！")
            ],
            tip: "避坑提醒：前往金古易处点击「提升境界」前，若身上挂有内功绝招开启的临时增益 Buff（如紫霞神功、混元功等状态），金古易会提示无法看清深浅，待状态结束或收功后再点即可。",
            quickJump: nil
        ),
        GuideArticle(
            id: "realm_daoguo",
            category: .realm,
            title: "三花聚顶 · 五气朝元 · 四象神魂",
            subtitle: "破境道果不仅解锁高阶境界，还永久提供高额四维与百分比减伤增伤",
            bullets: [
                "【三花聚顶】：贯通小周天全部 9 脉 195 穴后，登临华山最高峰【华山绝顶】点击房间动作「修炼」依次凝练人花、地花、天花。",
                "【五气朝元】：踏入【武帝】境后同样在【华山绝顶】闭关参悟，凝成后全四维 +6、最终伤害 +5%、伤害减免 +5%、内息恢复效率 +20%。",
                "【四象圣兽真魂】：闯过武道塔 99 层踏上塔顶四方圣台，击败四方守护圣兽即可永久吸收真魂之力。"
            ],
            tableRows: [
                GuideHighlightRow(badge: "三花聚顶", detail: "人花(+4根骨/+6000血) · 地花(+4身法/+4悟性/+1万内力上限) · 天花(+4臂力/+1.5万内力上限/+3%终伤/+3%减伤)。"),
                GuideHighlightRow(badge: "青龙/白虎魂", detail: "东方青龙台（气血+15000，忽视防御+4%）；西方白虎台（攻击+5%，暴击伤害+8%）。"),
                GuideHighlightRow(badge: "玄武/朱雀魂", detail: "北方玄武台（防御+5%，伤害减免+4%）；南方朱雀台（攻速+120，命中+5%）。")
            ],
            tip: "闭关冲击三花聚顶或五气朝元期间请勿随意移动房间，移动会自动中断当前闭关状态。",
            quickJump: nil
        ),

        // ==================== 3. 门派与武学 ====================
        GuideArticle(
            id: "sect_overview",
            category: .sect,
            title: "七大门派定位、梯度拜师与藏经秘籍",
            subtitle: "300 门武学 1~6 阶完整闭环，功绩可直兑本门紫/橙/红镇派秘籍",
            bullets: [
                "全服共设七大门派（少林、武当、华山、峨眉、丐帮、逍遥、杀手楼），每派均配备 1~6 阶分层武学与入门 → 中阶 → 掌门/太上长老多位师父。当前师父武功学满达标后，可同门挑战高阶师父继续深造（未满足条件时拜师会给出明确的括号条件提示）。",
                "各派驻地均设有【门派后勤管理员】：除了消耗功绩晋升门派职位（提升每小时师门物资收益）外，还开放「藏经秘籍」商店，可直接用门派功绩兑换本门高阶整本秘籍！"
            ],
            tableRows: [
                GuideHighlightRow(badge: "少林 / 武当", detail: "少林（仅收男弟子，易筋洗髓高血高防刚猛棍掌）；武当（太极神功以柔克刚，剑拳双绝续航极强）。"),
                GuideHighlightRow(badge: "华山 / 峨眉", detail: "华山（紫霞剑气、狂风快剑、独孤九剑极致破防爆发）；峨眉（临济九阳护体，剑掌控制与生存兼备）。"),
                GuideHighlightRow(badge: "丐帮 / 逍遥", detail: "丐帮（降龙掌法与打狗棒法，连击压制力极强）；逍遥（北冥神功/凌波微步，高闪灵动吸内反制）。"),
                GuideHighlightRow(badge: "杀手楼", detail: "隐秘刺客流派，专精暗器、奇刃与高暴击背刺绝杀。"),
                GuideHighlightRow(badge: "藏经兑换", detail: "四阶紫品秘籍（3,000 功绩，职位≥2）· 五阶橙品秘籍（10,000 功绩，职位≥3）· 六阶红品镇派神功（50,000 功绩，职位≥5 且达武帝境）。")
            ],
            tip: "主动绝招（pfm）的实际内力消耗公式为「基准耗蓝 × (1 + 武功等级/20)」，等级高后耗蓝随之上升，记得同步打坐提升最大内力并升级高品阶内功。",
            quickJump: .tab(.martial)
        ),
        GuideArticle(
            id: "sect_custom_skill",
            category: .sect,
            title: "宗师自创武功与自编绝招系统",
            subtitle: "宗师境开宗立派，每人最多自创 3 门专属橙/红绝学，创始人绝对独占",
            bullets: [
                "踏入【宗师】境界后，可在底部「养成 → 自创」中推演独属于你一人的武道绝学（其他玩家无法偷学或上拍，永久绑定创始人）。",
                "支持剑法、刀法、拳掌、棍法、杖法、鞭法、暗器（均自带招架激发槽位）及轻功共 8 大方向，可选破军刚猛（重攻破甲）、太虚灵动（迅捷暴击）、磐石厚重（固防反震）等流派倾向。",
                "自创成功后还可自由编撰专属主动绝招（自定义招式名与战斗出招富文本描述），实战与挂机出招栏均可直接装配释放。"
            ],
            tableRows: [
                GuideHighlightRow(badge: "创五阶橙品", detail: "消耗 200 万潜能 + 50 枚元晶；后续可补 300 万潜能 + 100 元晶晋升为六阶红品。"),
                GuideHighlightRow(badge: "创六阶红品", detail: "一步到位消耗 500 万潜能 + 150 枚元晶，拥有最高档成长曲线。"),
                GuideHighlightRow(badge: "自编新绝招", detail: "每次推演凝练专属绝招消耗 50 万潜能。")
            ],
            tip: "若放弃/遗忘武功，系统在重置到 100 级或彻底遗忘时会按规则返还投入潜能，但自创前建议先规划好主力兵器方向。",
            quickJump: .cultivation(.zichuang)
        ),

        // ==================== 4. 日常与历练 ====================
        GuideArticle(
            id: "daily_sm_ym",
            category: .daily,
            title: "师门历练 20 环 & 衙门追捕 20 环详解",
            subtitle: "飞鸽传书无缝续接，10/20 环里程碑稳拿黄金、玄晶、宝石与功绩",
            bullets: [
                "【师门历练（每日 20 环）】：向本门师父领命除恶，击败目标后自动收到飞鸽传书可一键「展信并轻功追剿」。每环获经验、潜能与门派功绩；第 10 环获半程嘉奖；第 20 环必得黄金（按境界 3~25 两）+ 150 功绩！当日贡献还会计入每晚 20:00 本门首席大弟子竞选。",
                "【衙门追捕（每日 20 环全额 + 超环刷熟练）】：扬州衙门找程药发开启。前 20 环享全额经验/潜能、玄晶与 50% 概率基础宝石，第 10 环额外赐 15 玄晶+宝石，第 20 环圆满赐黄金（3~25 两）+ 30 玄晶 + 蓝/紫宝石！20 环后仍可继续追捕累积官职熟练度，但单次仅发 15% 微量阅历且不掉材料。",
                "【挂机被动俸禄】：师门职位与衙门官职每满 1 小时都会自动产出一份「师门物资 / 衙门兼职报酬」（最高累积 60 小时封顶），记得每天在「历练」面板一键领取！"
            ],
            tableRows: [
                GuideHighlightRow(badge: "1~2阶官职", detail: "衙役（无门槛，15 次升阶）→ 捕快（需【武士】且实战经验 ≥ 100 万，30 次升阶）。"),
                GuideHighlightRow(badge: "3~4阶官职", detail: "捕头（需【武师】且经验 ≥ 500 万，50 次升阶）→ 总捕头（需【宗师】且经验 ≥ 1,700 万，80 次升阶）。"),
                GuideHighlightRow(badge: "5~6阶官职", detail: "巡检（需【武圣】且经验 ≥ 8,000 万，120 次升阶）→ 神捕（需【武帝】且经验 ≥ 2 亿，满阶最高俸禄）。")
            ],
            tip: "当官职功勋集满但境界或经验暂未达标时，功勋会保留满额（如 30/30），待破境且经验达标后再缉拿 1 名逃犯即可立刻擢升！",
            quickJump: .tab(.tasks)
        ),
        GuideArticle(
            id: "daily_fb_boss_tower",
            category: .daily,
            title: "江湖副本 · 世界 BOSS · 武道塔指南",
            subtitle: "每日 20 次副本刷套装残页、5 次世界 BOSS 拿黄金铜人灵粹、99 层武道塔",
            bullets: [
                "【江湖副本（每日 20 次）】：在底部「副本」选择对应等级秘境（如树林、财主家、流氓巷、丽春院、兵营、鳌拜府、天地会、神龙岛、关外、温府、五毒教、古墓等），产出各阶装备、武功秘籍残页与副本称号。",
                "【世界 BOSS（每日 5 次奖励）】：系统每小时刷新对应境界的世界首领并播报江湖传闻，可在「历练 → 盛事福利」一键传送讨伐。只要造成有效伤害，击败后无论是现场拾取尸体还是在「盛事福利」点【领取】均可获得大量黄金、玄晶、大小铜人（宗师以上首领还几率掉五行灵粹）。",
                "【武道塔（共 99 层）】：单人试炼高塔，首通层数越高，每日结算累积的武道残页与阅历越丰厚（最多累积 7 份），通关 99 层更是问鼎武帝、武神的核心前置。"
            ],
            tableRows: [
                GuideHighlightRow(badge: "副本上限", detail: "每日免费 20 次，可在聊天框输入 info 或打开历练随时查看当日剩余次数。"),
                GuideHighlightRow(badge: "世界 BOSS", detail: "每日最多拾取/领取 5 次讨伐战利品；支持打完在打坐/疗伤恢复期间直接点面板领取。"),
                GuideHighlightRow(badge: "武道塔奖励", detail: "每 24 小时自动累积 1 份，上限 7 份，建议先冲到当日极限层数再领。")
            ],
            tip: "开启「设置 → 自动拾取」可在击败普通怪物和首领时第一时间把战利品收入囊中；世界 BOSS 即使忘记捡尸体，也可在盛事福利面板安全补领。",
            quickJump: .tab(.realms)
        ),

        // ==================== 5. 大小周天经脉 ====================
        GuideArticle(
            id: "meridian_guide",
            category: .meridian,
            title: "大小周天经脉（21 脉 · 479 穴）全攻略",
            subtitle: "小周天 9 脉 195 穴 + 大周天 12 正经 284 穴，铜人稳冲零冷却送先天点",
            bullets: [
                "经脉系统位于底部「养成 → 经脉」，共分两重天：第一重【小周天】含奇经八脉 + 经外奇脉（共 9 脉 195 穴），随《经络学》等级逐步解锁；当小周天 195 穴全部贯通且基本内功达 500 级时，自动开启第二重【大周天十二正经】（12 脉 284 穴）！",
                "冲穴方式：推荐勾选【借铜人稳妥冲穴】（小周天消耗「无名小铜人」，大周天消耗「无名大铜人」），成功率 100% 且无任何冷却！若关闭铜人强行冲穴，失败将引发真气逆冲进入调息冷却期。",
                "关键里程碑：① 贯通【任脉 + 督脉】直接解锁宗师突破条件「打通任督二脉」；② 贯通小周天全部 195 穴解锁华山绝顶「三花聚顶」；③ 贯通【经外奇脉】与大周天终脉【足厥阴肝经】均会额外奖励珍贵的先天属性分配点！"
            ],
            tableRows: [
                GuideHighlightRow(badge: "小周天精选", detail: "冲脉(+3%攻/+2%破防) · 督脉(+8臂力/+8身法/+5%暴伤) · 任脉(+8根骨/+8悟性/+15%打坐) · 经外奇脉(+12悟性/+15%学习/+1先天点)。"),
                GuideHighlightRow(badge: "大周天十二经", detail: "手太阴肺经至足厥阴肝经共 284 穴，全面拔高四维百分比、终伤、减伤、破防与内力上限。"),
                GuideHighlightRow(badge: "铜人获取", detail: "世界 BOSS 讨伐、整点天地奇观奇遇、奇珍商城、副本与日常活动均可稳定获取大小铜人。")
            ],
            tip: "铜人充足时可在经脉面板直接点击「连冲十穴 / 一键贯通本脉」，几秒内即可无损冲通整条经脉。",
            quickJump: .cultivation(.meridian)
        ),

        // ==================== 6. 神兵与精炼 ====================
        GuideArticle(
            id: "equip_refine_gem",
            category: .equip,
            title: "11 部位穿戴、+12 精炼 7.7 倍放大与宝石",
            subtitle: "基础数值词条在 +12 满星放大 7.7 倍，百分比词条恒定；3 合 1 宝石镶嵌",
            bullets: [
                "角色全身共有 11 个装备部位：兵器、衣服、鞋子、头饰、披风、戒指、项链、饰品、护腕、腰带、暗器（还支持预设多套装备方案一键切换）。",
                "【装备精炼（+1 ~ +12 星）】：G1~G5 装备消耗「玄晶」精炼，G6 红装消耗「元晶」精炼。精炼只会按星级放大装备上的【基础固定数值词条】（如攻击、防御、命中、躲闪、招架、气血、四维等），+12 满星高达原始值的 7.7 倍！而【百分比词条】（如最终伤害%、忽视防御%、暴伤%）恒定不随精炼放大。",
                "【分解与清除精炼】：更换过渡装备时无需担心浪费材料，分解高星装备或执行「清除精炼」均会按星级精确退还投入的玄晶/元晶（G6 红装精确退还 (1+星级)×星级/2 枚元晶）！"
            ],
            tableRows: [
                GuideHighlightRow(badge: "红/绿/蓝/黄石", detail: "红宝石主攻杀伐、绿宝石主命中身法、蓝宝石主内力气海、黄宝石主防御护体。"),
                GuideHighlightRow(badge: "宝石三合一", detail: "每 3 颗同色同阶宝石可合成高一阶：碎裂(#0) → 普通(#1) → 精致(#2) → 完美(#3) → 璀璨(#4)。"),
                GuideHighlightRow(badge: "大圣五件套", detail: "集齐稀有套装部件可激活多档套装共鸣词条；重要装备记得先点「锁定」防误分解。")
            ],
            tip: "选胚子秘诀：因为固定数值词条 +12 会放大 7.7 倍，底子带高额「攻击/四维」再搭配「忽视防御%/最终伤害%」百分比词条的装备后期上限最高！",
            quickJump: .tab(.characterPack)
        ),
        GuideArticle(
            id: "equip_forging",
            category: .equip,
            title: "铸剑庐干将莫邪：自制神兵、洗练与神材晋升",
            subtitle: "16 类自制胚子 → 锁词条洗练 → 5 阳熔炼 → 100 元晶熔铸神材晋升 G6 红装",
            bullets: [
                "前往【扬州打铁铺 → 中庭小院 → 铸剑庐】拜访铸兵宗师干将、莫邪：在莫邪处购置锻造基材，收集成对神铁即可合成 16 类自制武器与防具胚子（含刀/剑/棍/杖/鞭/暗器/空手拳甲及全套防具饰品）。",
                "【元晶洗练】：消耗元晶随机重铸 1~4 条附加词条，遇到极品词条可将其锁定（最多同时锁 3 条）继续洗剩余槽位，直至四词条圆满。",
                "【熔炼升星与神材晋升 G6】：熔炼可选 1~5 阳火力（对应成长倍率 1.0x / 1.5x / 2.0x / 2.8x / 4.0x）；当胚子打磨成型后，投入 100 枚元晶与对应【稀世神材】（如空手拳甲对应「金刚石母」等），即可直接晋升为 **G6 红品神器** 并觉醒唯一被动特效，还能赋予 2~6 个纯汉字专属神兵题名！"
            ],
            tableRows: [
                GuideHighlightRow(badge: "1~5阳熔炼", detail: "阳数越高单次成长倍率越高（五阳高达 4.0 倍），追求极限面板首选高阳熔炼。"),
                GuideHighlightRow(badge: "唯一神材被动", detail: "不同神材觉醒不同唯一被动（注意全身穿戴同名唯一被动只生效一件，建议错开搭配）。"),
                GuideHighlightRow(badge: "神兵题名", detail: "在背包点开自制装备即可一键题名（2~6 纯汉字），登临神兵榜彰显宗师风范。")
            ],
            tip: "自制主手武器与暗器不仅能晋升 G6 红装，更是开启「养成 → 本命十兵」的唯一载体！",
            quickJump: .tab(.characterPack)
        ),

        // ==================== 7. 本命十兵 ====================
        GuideArticle(
            id: "shibing_guide",
            category: .shibing,
            title: "本命十兵：器魂饮血、内力圣化与御兵四诀",
            subtitle: "Lv.1~9 饮血磨砺 → 正邪器魂 → 内力圣化 → 灵粹浸入晋升上古/太古十兵",
            bullets: [
                "手持干将莫邪系自制武器或暗器，在底部「养成 → 十兵」即可缔结心血契约启灵为【本命神兵】。此后持该兵刃击杀敌人可累积饮血值，从 Lv.1 一路成长至 Lv.9 圆满（15,000 饮血值），并根据所杀目标的正邪倾向演化出【浩然正兵】、【修罗凶兵】或【唯我霸兵】器魂气象。",
                "【圣化与灵粹浸入（晋升 Lv.10 十兵）】：达 Lv.9（15,000 饮血）后，倾注本源内力上限完成「器魂圣化」，再择一浸入天地灵粹即可突破至 Lv.10 终极形态！",
                "【召 · 藏 · 插 · 追 四字秘诀】：本命神兵独享四大御兵神通——「藏兵」收入丹田温养；「召兵」跨空召回掌中并自动佩妥；「插兵」将神兵插入当前地面化作镇岳剑碑供万人瞻仰；「追魂」无论身在天涯海角，瞬间破空传送至神兵立碑所在房间！"
            ],
            tableRows: [
                GuideHighlightRow(badge: "太白庚金粹", detail: "晋升【上古十兵】(器魂增幅 28%) · 觉醒「庚金破甲」常驻忽视目标 6% 防御。"),
                GuideHighlightRow(badge: "青木长生粹", detail: "晋升【上古十兵】(器魂增幅 28%) · 觉醒「乙木汲生」命中 25% 几率汲取 12% 伤害回血。"),
                GuideHighlightRow(badge: "玄冥寒水粹", detail: "晋升【上古十兵】(器魂增幅 28%) · 觉醒「玄冥凝霜」命中 20% 几率降低目标 20% 攻速 6 秒。"),
                GuideHighlightRow(badge: "离火真阳粹", detail: "晋升【上古十兵】(器魂增幅 28%) · 觉醒「离火焚心」命中 25% 几率引爆赤阳真伤。"),
                GuideHighlightRow(badge: "戊己厚土粹", detail: "晋升【上古十兵】(器魂增幅 28%) · 觉醒「厚土震岳」常驻减伤 +5%，命中 15% 几率震麻 1.2 秒。"),
                GuideHighlightRow(badge: "太初混元神粹", detail: "五行合一晋升至高【太古十兵】(器魂增幅 35%) · 常驻忽视防御 +8%、最终伤害 +6%，攻击迸发混元真伤并汲取生机反哺自身！")
            ],
            tip: "「插兵立碑 + 追魂」相当于一个可随时部署在任意非副本房间的移动传送锚点，跑图刷怪妙用无穷！",
            quickJump: .cultivation(.shibing)
        ),

        // ==================== 8. 坊市、襄阳与奇遇 ====================
        GuideArticle(
            id: "world_market_xy_qiyu",
            category: .world,
            title: "全服拍卖行 · 襄阳军功商店 · 奇遇与随从",
            subtitle: "防秒顺延竞拍公共神功残页、军功兑宋元套装与终极红武、整点奇观与随从养成",
            bullets: [
                "【全服拍卖行】：在「坊市 → 全服拍卖行」参与竞拍或寄售珍宝。七大门派武学严格门派隔离不上拍，仅流通稀有材料、神装与公共江湖绝学残页；竞价银两实时托管、被超价即时退还（离线走信箱附件），截标前最后 3 分钟有人出价自动顺延防秒拍！",
                "【襄阳守城与郭靖军功商店】：赴襄阳找郭靖可报名守城抗元或捐献黄金换取军功（每周获取上限随境界 0~6 阶分别为 10/50/100/200/300/400/500 点）。军功可在郭靖处兑换 G1~G5 宋军套装、元军套装及终极 G6 红武《十方降龙》《元屠阿鼻》。",
                "【天地奇观整点奇遇】：留心聊天栏天象传闻（如逍遥林青草坪珍珑天局、汉水大潮等），限时赶到奇观房间参悟可获海量潜能、小铜人，并有几率夺得无名大铜人与五行灵粹！",
                "【随从伙伴与自动化挂机】：招募随从后点击房间内的随从即可为其穿戴/锁定装备、传授秘籍、配置激发武功并组队同行；配合底部「设置」中的正则触发器与定时脚本引擎，轻松实现全天候智能挂机。"
            ],
            tableRows: [
                GuideHighlightRow(badge: "军功周上限", detail: "百姓 10 · 武士 50 · 武师 100 · 宗师 200 · 武圣 300 · 武帝 400 · 武神 500（每周重置）。"),
                GuideHighlightRow(badge: "青草坪奇遇", detail: "按总悟性追加潜能奖励；总悟性（先天+后天）≥ 80 时稀有大奖触发率由 18% 提升至 28%！"),
                GuideHighlightRow(badge: "随从管理", detail: "在房间人物栏点击随从 → 可一站式查看随从属性、背包锁装、书架研读与技能配招。")
            ],
            tip: "输入 info 指令可随时在主界面汇总查看今日师门、衙门、副本、BOSS、武道塔及本周襄阳军功的全部剩余额度。",
            quickJump: .tab(.market)
        )
    ]
}
