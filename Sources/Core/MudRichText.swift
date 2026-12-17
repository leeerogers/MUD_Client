import Foundation
import SwiftUI

/// 从富文本日志/场景描述中提取出的可交互快捷指令
public struct MudInlineCommand: Identifiable, Hashable, Sendable {
    public var id: String { "\(label)|\(command)" }
    public let label: String
    public let command: String

    public init(label: String, command: String) {
        self.label = label
        self.command = command
    }
}

/// 战斗日志语义高亮分级（在解析阶段一次性提取，滚动渲染 0 开销）
public struct MudCombatHighlight: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case criticalDamage(amount: Int, incoming: Bool)
        case specialDamage(label: String, amount: Int, incoming: Bool)
        case normalDamage(amount: Int, incoming: Bool)
        case dodgeOrParry(label: String)
        case defeatOrReward
        case statusParenthesis
    }

    public let kind: Kind

    public init(kind: Kind) {
        self.kind = kind
    }
}

/// 解析后的单条富文本结构
public struct MudParsedRichText: Sendable {
    public let attributed: AttributedString
    public let plainText: String
    public let inlineCommands: [MudInlineCommand]
    public let dividerTitle: String?
    public let combatHighlight: MudCombatHighlight?

    public init(
        attributed: AttributedString,
        plainText: String,
        inlineCommands: [MudInlineCommand],
        dividerTitle: String? = nil,
        combatHighlight: MudCombatHighlight? = nil
    ) {
        self.attributed = attributed
        self.plainText = plainText
        self.inlineCommands = inlineCommands
        self.dividerTitle = dividerTitle
        self.combatHighlight = combatHighlight
    }
}

/// 武神传说2 MUD 富文本标签与内联交互指令解析器
/// - 支持全部大小写无关颜色标签（`<HIG>` ~ `<ORD>` / `<NOR>` 等）、背景色标签、`<DEL>` 删除线、`<mem>`/`<opt>` 弱化标签、`<line>` 分割线、`<br>` 换行
/// - 支持 `<cmd cmd='...'>...</cmd>`、`<hig cmd="...">...</hig>`、`<span onclick="...">...</span>` 提取与内联点击跳转 (`wushencmd://`)
/// - 对未闭合标签或同名二次开启标签（如 `<HIK>文字<HIK>`）全容错
public enum MudRichText {
    public static let commandURLScheme = "wushencmd"

    private static let knownColorTags: Set<String> = [
        "NOR", "GRE", "BLK", "BLU", "GRN", "CYN", "RED", "MAG", "YEL", "YELLOW", "WHT", "ORA", "HIK",
        "HIB", "HIG", "HIC", "HIY", "HIZ", "HIO", "ORD", "HIM", "HIR", "HIW", "HIJ"
    ]

    private static let knownBgColorMap: [String: String] = [
        "BBLK": "BLK", "BBLU": "BLU", "BGRN": "HIG", "BCYN": "CYN", "BRED": "RED",
        "BMAG": "MAG", "BYEL": "YEL", "BWHT": "WHT", "BHIK": "HIK",
        "HBBLU": "HIB", "HBGRN": "HIG", "HBCYN": "HIC", "HBRED": "HIR",
        "HBMAG": "HIM", "HBYEL": "HIY", "HBWHT": "HIW"
    ]

    private struct StyleFrame {
        var tagName: String
        var colorTag: String?
        var bgTag: String?
        var strikethrough: Bool = false
        var isMuted: Bool = false
        var isDimmed: Bool = false
        var command: String?
    }

    public static func parse(_ raw: String, defaultColorTag: String? = nil) -> MudParsedRichText {
        guard !raw.isEmpty else {
            return MudParsedRichText(attributed: AttributedString(""), plainText: "", inlineCommands: [])
        }

        // 检查是否为 `<line>标题</line>` 分隔标题行
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let divider = extractLineDivider(trimmed) {
            let plain = stripAllTags(divider)
            var attr = AttributedString(plain)
            attr.foregroundColor = WuxiaTheme.bronzeGold
            return MudParsedRichText(attributed: attr, plainText: plain, inlineCommands: [], dividerTitle: plain)
        }

        let normalized = preprocessInlineLayoutTags(
            raw
                .replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "<br/>", with: "\n", options: .caseInsensitive)
                .replacingOccurrences(of: "<br />", with: "\n", options: .caseInsensitive)
                .replacingOccurrences(of: "<br>", with: "\n", options: .caseInsensitive)
        )

        var stack: [StyleFrame] = []
        if let defaultColorTag {
            stack.append(StyleFrame(tagName: "__ROOT__", colorTag: defaultColorTag))
        }

        var result = AttributedString()
        var plainOut = ""
        var commands: [MudInlineCommand] = []
        var seenCommands = Set<String>()
        var currentCmdLabelBuffer = ""

        let chars = Array(normalized)
        let count = chars.count
        var i = 0

        func appendTextSegment(_ text: String) {
            guard !text.isEmpty else { return }
            let unescaped = decodeHTMLEntities(text)
            plainOut.append(unescaped)

            let active = mergedStyle(from: stack)
            if active.command != nil {
                currentCmdLabelBuffer.append(unescaped)
            }

            var segment = AttributedString(unescaped)
            if let cmd = active.command {
                segment.foregroundColor = WuxiaTheme.mudColor(active.colorTag ?? "HIY")
                segment.underlineStyle = Text.LineStyle.single
                var comps = URLComponents()
                comps.scheme = commandURLScheme
                comps.host = "run"
                comps.queryItems = [URLQueryItem(name: "c", value: cmd)]
                if let url = comps.url {
                    segment.link = url
                }
            } else if active.isMuted {
                segment.foregroundColor = WuxiaTheme.mutedInk
            } else if let cTag = active.colorTag {
                let baseColor = WuxiaTheme.mudColor(cTag)
                segment.foregroundColor = active.isDimmed ? baseColor.opacity(0.6) : baseColor
            } else {
                segment.foregroundColor = active.isDimmed ? WuxiaTheme.secondaryInk : WuxiaTheme.primaryInk
            }

            if let bgTag = active.bgTag {
                segment.backgroundColor = WuxiaTheme.mudColor(bgTag).opacity(0.20)
            }
            if active.strikethrough {
                segment.strikethroughStyle = Text.LineStyle.single
            }
            result.append(segment)
        }

        func flushActiveCommandIfNeeded(closingFrame: StyleFrame) {
            guard let cmd = closingFrame.command else { return }
            let cleanLabel = currentCmdLabelBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
            currentCmdLabelBuffer = ""
            guard !cleanLabel.isEmpty, !cmd.isEmpty else { return }
            let item = MudInlineCommand(label: cleanLabel, command: cmd)
            if seenCommands.insert(item.id).inserted {
                commands.append(item)
            }
        }

        var textStart = 0
        while i < count {
            if chars[i] == "<", let closeIdx = findTagEnd(chars, from: i, limit: count) {
                if i > textStart {
                    appendTextSegment(String(chars[textStart..<i]))
                }
                let rawTagContent = String(chars[(i + 1)..<closeIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
                handleTag(
                    rawTagContent,
                    stack: &stack,
                    defaultColorTag: defaultColorTag,
                    onCloseFrame: flushActiveCommandIfNeeded
                )
                i = closeIdx + 1
                textStart = i
            } else {
                i += 1
            }
        }
        if textStart < count {
            appendTextSegment(String(chars[textStart..<count]))
        }
        while let top = stack.popLast() {
            flushActiveCommandIfNeeded(closingFrame: top)
        }

        let highlight = detectAndEmphasizeCombat(plainText: plainOut, attributed: &result)

        return MudParsedRichText(
            attributed: result,
            plainText: plainOut,
            inlineCommands: commands,
            combatHighlight: highlight
        )
    }

    public static func decodeCommandURL(_ url: URL) -> String? {
        guard url.scheme == commandURLScheme else { return nil }
        if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let cmd = comps.queryItems?.first(where: { $0.name == "c" })?.value,
           !cmd.isEmpty {
            return cmd
        }
        let path = url.path.hasPrefix("/") ? String(url.path.dropFirst()) : url.path
        return path.removingPercentEncoding ?? path
    }

    public static func stripAllTags(_ raw: String) -> String {
        guard raw.contains("<") else { return decodeHTMLEntities(raw) }
        var out = ""
        let chars = Array(raw)
        var i = 0
        while i < chars.count {
            if chars[i] == "<", let end = findTagEnd(chars, from: i, limit: chars.count) {
                i = end + 1
            } else {
                out.append(chars[i])
                i += 1
            }
        }
        return decodeHTMLEntities(out)
    }

    // MARK: - 内部标签解析辅助

    private static func findTagEnd(_ chars: [Character], from start: Int, limit: Int) -> Int? {
        let maxScan = min(limit, start + 240)
        var idx = start + 1
        var inQuote: Character?
        while idx < maxScan {
            let c = chars[idx]
            if let q = inQuote {
                if c == q { inQuote = nil }
            } else {
                if c == "'" || c == "\"" {
                    inQuote = c
                } else if c == ">" {
                    return idx
                } else if c == "<" {
                    return nil
                }
            }
            idx += 1
        }
        return nil
    }

    private static func handleTag(
        _ rawContent: String,
        stack: inout [StyleFrame],
        defaultColorTag: String?,
        onCloseFrame: (StyleFrame) -> Void
    ) {
        guard !rawContent.isEmpty else { return }

        if rawContent.hasPrefix("/") {
            let closeName = rawContent.dropFirst().trimmingCharacters(in: .whitespaces).uppercased()
            if let matchIdx = stack.lastIndex(where: { $0.tagName == closeName }) {
                while stack.count > matchIdx {
                    let removed = stack.removeLast()
                    onCloseFrame(removed)
                }
            } else if stack.count > (defaultColorTag == nil ? 0 : 1) {
                let removed = stack.removeLast()
                onCloseFrame(removed)
            }
            return
        }

        let cleanContent = rawContent.hasSuffix("/")
            ? String(rawContent.dropLast()).trimmingCharacters(in: .whitespaces)
            : rawContent

        let parts = cleanContent.split(maxSplits: 1, whereSeparator: { $0.isWhitespace })
        guard let firstPart = parts.first else { return }
        let upperName = String(firstPart).uppercased()
        let attrPart = parts.count > 1 ? String(parts[1]) : ""

        let cmdAttr = extractAttribute("cmd", from: attrPart)
            ?? extractReloginOnClick(from: attrPart)

        // `<NOR>` 重置当前颜色栈
        if upperName == "NOR" && cmdAttr == nil {
            while let top = stack.last, top.tagName != "__ROOT__" {
                let removed = stack.removeLast()
                onCloseFrame(removed)
            }
            return
        }

        // MUD 常见写法 `<HIK>没有出口<HIK>`：无属性同名颜色标签再次出现时视作闭合
        if cmdAttr == nil,
           knownColorTags.contains(upperName),
           let last = stack.last,
           last.tagName == upperName,
           last.command == nil {
            let removed = stack.removeLast()
            onCloseFrame(removed)
            return
        }

        var frame = StyleFrame(tagName: upperName)
        if knownColorTags.contains(upperName) {
            frame.colorTag = upperName
        } else if let mappedBg = knownBgColorMap[upperName] {
            frame.bgTag = mappedBg
        } else if upperName == "DEL" || upperName == "S" {
            frame.strikethrough = true
        } else if upperName == "MEM" {
            frame.isMuted = true
        } else if upperName == "OPT" {
            frame.isDimmed = true
        } else if upperName == "CMD" {
            frame.colorTag = "HIY"
        }
        frame.command = cmdAttr
        stack.append(frame)
    }

    private static func mergedStyle(from stack: [StyleFrame]) -> StyleFrame {
        var out = StyleFrame(tagName: "")
        for f in stack {
            if let c = f.colorTag { out.colorTag = c }
            if let bg = f.bgTag { out.bgTag = bg }
            if f.strikethrough { out.strikethrough = true }
            if f.isMuted { out.isMuted = true }
            if f.isDimmed { out.isDimmed = true }
            if let cmd = f.command { out.command = cmd }
        }
        return out
    }

    private static func extractAttribute(_ attrName: String, from rawAttrs: String) -> String? {
        guard !rawAttrs.isEmpty else { return nil }
        let lower = rawAttrs.lowercased()
        guard let keyRange = lower.range(of: "\(attrName.lowercased())=") else { return nil }
        let afterEq = rawAttrs[keyRange.upperBound...].drop(while: { $0.isWhitespace })
        guard let first = afterEq.first else { return nil }
        if first == "'" || first == "\"" {
            let rest = afterEq.dropFirst()
            if let endQuote = rest.firstIndex(of: first) {
                return decodeHTMLEntities(String(rest[..<endQuote]))
            }
        } else {
            let token = afterEq.prefix(while: { !$0.isWhitespace })
            return decodeHTMLEntities(String(token))
        }
        return nil
    }

    private static func extractReloginOnClick(from rawAttrs: String) -> String? {
        guard !rawAttrs.isEmpty else { return nil }
        let lower = rawAttrs.lowercased()
        if lower.contains("relogin") || lower.contains("login_panel") {
            return "__relogin__"
        }
        return nil
    }

    private static func preprocessInlineLayoutTags(_ input: String) -> String {
        var s = input
        // 多行技能/物品详情内部嵌有的 `<line>绝招</line>` 转为醒目金线小标题
        if s.range(of: "<line>", options: .caseInsensitive) != nil {
            s = s.replacingOccurrences(
                of: #"(?i)<line>(.*?)</line>"#,
                with: "\n<HIY>─── $1 ───</HIY>\n",
                options: .regularExpression
            )
        }
        // HTML 块级容器 `<div ...>` / `<p>` / `<h3>` / `<hr>` 补换行，避免与前文粘连
        if s.range(of: #"(?i)<(?:div|p|h3|hr)\b"#, options: .regularExpression) != nil {
            s = s.replacingOccurrences(
                of: #"(?i)<(?:div|p|h3)\b[^>]*>"#,
                with: "\n",
                options: .regularExpression
            )
            s = s.replacingOccurrences(
                of: #"(?i)</(?:div|p|h3)>"#,
                with: "",
                options: .regularExpression
            )
            s = s.replacingOccurrences(
                of: #"(?i)<hr\b[^>]*/?>"#,
                with: "\n────────────\n",
                options: .regularExpression
            )
        }
        // 相邻 `</span><span cmd=...>` 或 `</cmd><cmd ...>` 之间插入双空格，防止按钮文字粘连
        if s.range(of: #"(?i)</(?:span|cmd)>\s*<(?:span|cmd)\b"#, options: .regularExpression) != nil {
            s = s.replacingOccurrences(
                of: #"(?i)(</(?:span|cmd)>)\s*(<(?:span|cmd)\b)"#,
                with: "$1  $2",
                options: .regularExpression
            )
        }
        return s
    }

    private static func extractLineDivider(_ trimmed: String) -> String? {
        guard !trimmed.contains("\n") else { return nil }
        let lower = trimmed.lowercased()
        guard lower.hasPrefix("<line>") else { return nil }
        if lower.hasSuffix("</line>") {
            let start = trimmed.index(trimmed.startIndex, offsetBy: 6)
            let end = trimmed.index(trimmed.endIndex, offsetBy: -7)
            return start <= end ? String(trimmed[start..<end]) : ""
        }
        return String(trimmed.dropFirst(6))
    }

    private static let combatDamageRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"(?:造成|附加|追加|承受了?|反弹了?|返还了?|受到)\s*(\d+)\s*点(暴击|真实|内力|灼烧|反震|毒|额外)?伤害"#
    )

    private static let incomingVictimRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"对你造成|划破你的皮肉|在你(?:的)?(?:左|右|小腹|胸前|后背|头部|颈部|后心)|刺入了?你(?:的)?|刺进你的|只听见你一声惨|你的.{1,3}登时肿|你闷哼了一声|你退了两步|打得你连退|你「哇」地一声|你像一捆稻草|把你打得|你痛哼一声|你脸色一下变得惨白|你全身气血倒流|你一声惨叫|伤害给(?:了)?你|^你被.*承受了"#
    )

    private static let skillBracketRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"「[^」]{2,10}」"#
    )

    private static func detectAndEmphasizeCombat(
        plainText: String,
        attributed: inout AttributedString
    ) -> MudCombatHighlight? {
        let trimmed = plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. 战斗气血状态括号行：`(张大牛看起来可能有些累了。)`
        if (trimmed.hasPrefix("(") && trimmed.hasSuffix(")")) || (trimmed.hasPrefix("（") && trimmed.hasSuffix("）")) {
            return MudCombatHighlight(kind: .statusParenthesis)
        }

        // 排除武功说明文案，防止查看技能描述时误标战斗伤害胶囊
        if trimmed.contains("对敌人") || trimmed.contains("使敌人") || trimmed.contains("冷却时间") {
            return nil
        }

        // 2. 伤害数值检测与内联字重/字号强化
        let nsRange = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        if let regex = combatDamageRegex,
           let match = regex.firstMatch(in: trimmed, range: nsRange),
           match.numberOfRanges >= 2,
           let fullStrRange = Range(match.range(at: 0), in: trimmed),
           let numStrRange = Range(match.range(at: 1), in: trimmed),
           let amount = Int(trimmed[numStrRange]),
           amount > 0 {
            let kindToken: String
            if match.numberOfRanges >= 3, let kRange = Range(match.range(at: 2), in: trimmed) {
                kindToken = String(trimmed[kRange])
            } else {
                kindToken = ""
            }

            let isIncoming: Bool
            if let vRegex = incomingVictimRegex {
                isIncoming = vRegex.firstMatch(in: trimmed, range: nsRange) != nil
            } else {
                isIncoming = false
            }

            let isCrit = kindToken == "暴击" || trimmed.contains("暴击！")
            let fullPhrase = String(trimmed[fullStrRange])
            let numToken = String(trimmed[numStrRange])

            // 强化整段「造成 XXX 点伤害」与其中数字的字重及色彩对比
            if let phraseAttrRange = attributed.range(of: fullPhrase) {
                if isCrit || isIncoming {
                    attributed[phraseAttrRange].foregroundColor = WuxiaTheme.mudColor("HIR")
                    attributed[phraseAttrRange].font = .system(size: isCrit ? 14.5 : 14.0, weight: .bold)
                } else if !kindToken.isEmpty {
                    attributed[phraseAttrRange].foregroundColor = WuxiaTheme.mudColor("HIO")
                    attributed[phraseAttrRange].font = .system(size: 14.0, weight: .bold)
                } else {
                    attributed[phraseAttrRange].foregroundColor = WuxiaTheme.mudColor("HIY")
                    attributed[phraseAttrRange].font = .system(size: 14.0, weight: .semibold)
                }

                // 在该短语范围内进一步放大伤害数字本身
                if let numSubRange = attributed[phraseAttrRange].range(of: numToken) {
                    attributed[numSubRange].font = .system(
                        size: isCrit ? 16.0 : 15.0,
                        weight: .heavy,
                        design: .rounded
                    )
                    attributed[numSubRange].foregroundColor = (isCrit || isIncoming)
                        ? WuxiaTheme.mudColor("HIR")
                        : WuxiaTheme.mudColor("HIO")
                }
            }

            if isCrit {
                return MudCombatHighlight(kind: .criticalDamage(amount: amount, incoming: isIncoming))
            } else if !kindToken.isEmpty {
                let shortLabel: String
                switch kindToken {
                case "真实": shortLabel = "真伤"
                case "内力": shortLabel = "内伤"
                case "灼烧": shortLabel = "灼烧"
                case "反震": shortLabel = "反震"
                case "毒": shortLabel = "毒伤"
                default: shortLabel = kindToken
                }
                return MudCombatHighlight(kind: .specialDamage(label: shortLabel, amount: amount, incoming: isIncoming))
            } else if trimmed.contains("反弹") || trimmed.contains("返还") {
                return MudCombatHighlight(kind: .specialDamage(label: "反震", amount: amount, incoming: isIncoming))
            } else {
                return MudCombatHighlight(kind: .normalDamage(amount: amount, incoming: isIncoming))
            }
        }

        // 3. 招式名称 `「...」` 轻微提亮加粗，增强出招辨识度
        if let brRegex = skillBracketRegex {
            for m in brRegex.matches(in: trimmed, range: nsRange) {
                if let r = Range(m.range, in: trimmed) {
                    let token = String(trimmed[r])
                    if let attrR = attributed.range(of: token) {
                        attributed[attrR].font = .system(size: 13.5, weight: .semibold)
                    }
                }
            }
        }

        // 4. 击毙敌人或经验潜能收益结算
        if trimmed.hasSuffix("死了。")
            || trimmed.contains("扑在地上挣扎了几下，腿一伸，口中喷出几口鲜血，死了")
            || (trimmed.hasPrefix("你获得了") && (trimmed.contains("点经验") || trimmed.contains("点潜能"))) {
            return MudCombatHighlight(kind: .defeatOrReward)
        }

        // 5. 轻功闪避 / 兵刃招架格挡结果行
        if trimmed.contains("结果没有造成任何伤害") {
            return MudCombatHighlight(kind: .dodgeOrParry(label: "无伤"))
        }
        if (trimmed.hasPrefix("但是") || trimmed.hasPrefix("可是") || trimmed.hasPrefix("只见") || trimmed.hasPrefix("不料") || trimmed.hasPrefix("却被"))
            && (trimmed.contains("躲开") || trimmed.contains("闪开") || trimmed.contains("避开") || trimmed.contains("躲过") || trimmed.contains("扑了个空") || trimmed.contains("闪在一旁")) {
            return MudCombatHighlight(kind: .dodgeOrParry(label: "闪避"))
        }
        if (trimmed.hasPrefix("但是") || trimmed.hasPrefix("可是") || trimmed.hasPrefix("结果被") || trimmed.hasPrefix("却被"))
            && (trimmed.contains("架开") || trimmed.contains("格开") || trimmed.contains("挡开") || trimmed.contains("卸开") || trimmed.contains("招架")) {
            return MudCombatHighlight(kind: .dodgeOrParry(label: "招架"))
        }

        return nil
    }

    private static func decodeHTMLEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        return text
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
    }
}
