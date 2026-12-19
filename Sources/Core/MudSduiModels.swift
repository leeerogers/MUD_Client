import Foundation

// MARK: - 服务端驱动协议化动态 UI 模型（SDUI v1：ui_modal / ui_patch / ui_hud / guide_data）

public enum MudSduiMode: String, Sendable, Equatable {
    case card
    case center
    case sheet
    case banner
}

public struct MudSduiNotice: Sendable, Equatable {
    public var text: String
    public var isError: Bool

    public init(text: String, isError: Bool) {
        self.text = text
        self.isError = isError
    }

    public static func parse(from val: MudJSONValue) -> MudSduiNotice? {
        guard !val.isNull else { return nil }
        if let str = val.string, val.object == nil {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : MudSduiNotice(text: trimmed, isError: false)
        }
        let txt = val["text"].stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !txt.isEmpty else { return nil }
        return MudSduiNotice(text: txt, isError: val["is_error"].boolValue || val["error"].boolValue)
    }
}

public struct MudSduiTab: Identifiable, Sendable, Equatable {
    public var id: String
    public var label: String
    public var cmd: String
    public var active: Bool
    public var badge: Int

    public static func parse(from val: MudJSONValue, fallbackIndex: Int) -> MudSduiTab? {
        let label = MudRichText.stripAllTags(val["label"].stringValue)
        let cmd = val["cmd"].stringValue
        guard !label.isEmpty else { return nil }
        let rawId = val["id"].stringValue
        return MudSduiTab(
            id: rawId.isEmpty ? "tab_\(fallbackIndex)" : rawId,
            label: label,
            cmd: cmd,
            active: val["active"].boolValue,
            badge: val["badge"].intValue
        )
    }
}

public struct MudSduiButton: Identifiable, Sendable, Equatable {
    public var id: String
    public var label: String
    public var cmd: String
    public var style: String
    public var icon: String
    public var disabled: Bool
    public var close: Bool
    public var confirm: String
    public var openTab: String
    public var openSubTab: String
    public var openSheet: String
    public var closeTab: String
    public var copyText: String

    public static func parse(from val: MudJSONValue, fallbackIndex: Int) -> MudSduiButton? {
        let label = MudRichText.stripAllTags(val["label"].string ?? val["name"].stringValue)
        let cmd = val["cmd"].stringValue
        guard !label.isEmpty else { return nil }
        let rawId = val["id"].stringValue
        return MudSduiButton(
            id: rawId.isEmpty ? "\(fallbackIndex)_\(cmd)_\(label)" : rawId,
            label: label,
            cmd: cmd,
            style: val["style"].string ?? "primary",
            icon: val["icon"].stringValue,
            disabled: val["disabled"].boolValue,
            close: val["close"].boolValue || val["close_on_tap"].boolValue,
            confirm: MudRichText.stripAllTags(val["confirm"].stringValue),
            openTab: val["open_tab"].stringValue,
            openSubTab: val["sub_tab"].string ?? val["open_sub_tab"].stringValue,
            openSheet: val["open_sheet"].string ?? val["sheet"].stringValue,
            closeTab: val["close_tab"].stringValue,
            copyText: val["copy_text"].string ?? val["copy"].stringValue
        )
    }
}

public struct MudSduiKvItem: Identifiable, Sendable, Equatable {
    public var id: String
    public var label: String
    public var value: String

    public static func parse(from val: MudJSONValue, fallbackIndex: Int) -> MudSduiKvItem? {
        let label = MudRichText.stripAllTags(val["label"].stringValue)
        let value = val["value"].stringValue
        guard !label.isEmpty || !value.isEmpty else { return nil }
        return MudSduiKvItem(
            id: val["id"].string ?? "kv_\(fallbackIndex)_\(label)",
            label: label,
            value: value
        )
    }
}

public struct MudSduiListItem: Identifiable, Sendable, Equatable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var detail: String
    public var grade: Int?
    public var badge: String
    public var icon: String
    public var expandable: Bool
    public var defaultExpanded: Bool
    public var buttons: [MudSduiButton]

    public static func parse(from val: MudJSONValue, fallbackIndex: Int) -> MudSduiListItem? {
        let title = val["title"].stringValue
        guard !title.isEmpty else { return nil }
        let rawId = val["id"].stringValue
        let btns = (val["buttons"].array ?? []).enumerated().compactMap { idx, b in
            MudSduiButton.parse(from: b, fallbackIndex: idx)
        }
        return MudSduiListItem(
            id: rawId.isEmpty ? "item_\(fallbackIndex)" : rawId,
            title: title,
            subtitle: val["subtitle"].stringValue,
            detail: val["detail"].stringValue,
            grade: val["grade"].int,
            badge: MudRichText.stripAllTags(val["badge"].stringValue),
            icon: val["icon"].stringValue,
            expandable: val["expandable"].boolValue,
            defaultExpanded: val["expanded"].boolValue,
            buttons: btns
        )
    }
}

public struct MudSduiBlock: Identifiable, Sendable, Equatable {
    public enum Payload: Sendable, Equatable {
        case richText(content: String, card: Bool)
        case kvGrid(columns: Int, items: [MudSduiKvItem])
        case progress(label: String, current: Double, total: Double, rightText: String, tint: String)
        case itemList(items: [MudSduiListItem])
        case buttonGroup(title: String, layout: String, buttons: [MudSduiButton])
        case formInput(
            title: String,
            placeholder: String,
            defaultValue: String,
            keyboard: String,
            submitLabel: String,
            cmdTemplate: String,
            closeOnSubmit: Bool
        )
        case divider
    }

    public var id: String
    public var payload: Payload

    public static func parse(from val: MudJSONValue, fallbackIndex: Int) -> MudSduiBlock? {
        let kind = val["kind"].stringValue
        let rawId = val["id"].stringValue
        let blockId = rawId.isEmpty ? "blk_\(fallbackIndex)_\(kind)" : rawId

        switch kind {
        case "rich_text":
            let content = val["content"].stringValue
            guard !content.isEmpty else { return nil }
            let useCard = val["card"].isNull ? true : val["card"].boolValue
            return MudSduiBlock(id: blockId, payload: .richText(content: content, card: useCard))

        case "kv_grid":
            let cols = max(1, min(4, val["columns"].int ?? 2))
            let items = (val["items"].array ?? []).enumerated().compactMap { idx, it in
                MudSduiKvItem.parse(from: it, fallbackIndex: idx)
            }
            guard !items.isEmpty else { return nil }
            return MudSduiBlock(id: blockId, payload: .kvGrid(columns: cols, items: items))

        case "progress":
            let label = MudRichText.stripAllTags(val["label"].stringValue)
            let cur = val["current"].doubleValue
            let tot = max(1.0, val["total"].double ?? 100.0)
            let right = MudRichText.stripAllTags(val["right_text"].stringValue)
            let tint = val["tint"].string ?? "gold"
            return MudSduiBlock(
                id: blockId,
                payload: .progress(label: label, current: cur, total: tot, rightText: right, tint: tint)
            )

        case "item_list":
            let items = (val["items"].array ?? []).enumerated().compactMap { idx, it in
                MudSduiListItem.parse(from: it, fallbackIndex: idx)
            }
            return MudSduiBlock(id: blockId, payload: .itemList(items: items))

        case "button_group":
            let btns = (val["buttons"].array ?? []).enumerated().compactMap { idx, b in
                MudSduiButton.parse(from: b, fallbackIndex: idx)
            }
            guard !btns.isEmpty else { return nil }
            return MudSduiBlock(
                id: blockId,
                payload: .buttonGroup(
                    title: MudRichText.stripAllTags(val["title"].stringValue),
                    layout: val["layout"].string ?? "flow",
                    buttons: btns
                )
            )

        case "form_input":
            let cmdTemplate = val["cmd_template"].stringValue
            guard !cmdTemplate.isEmpty else { return nil }
            return MudSduiBlock(
                id: blockId,
                payload: .formInput(
                    title: MudRichText.stripAllTags(val["title"].stringValue),
                    placeholder: MudRichText.stripAllTags(val["placeholder"].stringValue),
                    defaultValue: val["default_value"].stringValue,
                    keyboard: val["keyboard"].string ?? "text",
                    submitLabel: MudRichText.stripAllTags(val["submit_label"].string ?? "确认提交"),
                    cmdTemplate: cmdTemplate,
                    closeOnSubmit: val["close_on_submit"].boolValue
                )
            )

        case "divider":
            return MudSduiBlock(id: blockId, payload: .divider)

        default:
            return nil
        }
    }
}

public struct MudSduiModal: Identifiable, Sendable, Equatable {
    public var id: String
    public var mode: MudSduiMode
    public var title: String
    public var subtitle: String
    public var icon: String
    public var seal: String
    public var refreshCmd: String
    public var closeCmd: String
    public var notifyClose: Bool
    public var autoDismissMs: Int
    public var notice: MudSduiNotice?
    public var tabs: [MudSduiTab]
    public var blocks: [MudSduiBlock]

    public static func parse(from data: MudJSONValue) -> MudSduiModal {
        let rawId = data["id"].stringValue
        let modalId = rawId.isEmpty ? "default_modal" : rawId
        let mode = MudSduiMode(rawValue: data["mode"].stringValue) ?? .card
        let tabs = (data["tabs"].array ?? []).enumerated().compactMap { idx, t in
            MudSduiTab.parse(from: t, fallbackIndex: idx)
        }
        let blocks = (data["blocks"].array ?? []).enumerated().compactMap { idx, b in
            MudSduiBlock.parse(from: b, fallbackIndex: idx)
        }
        return MudSduiModal(
            id: modalId,
            mode: mode,
            title: MudRichText.stripAllTags(data["title"].string ?? "江湖面板"),
            subtitle: data["subtitle"].stringValue,
            icon: data["icon"].stringValue,
            seal: MudRichText.stripAllTags(data["seal"].stringValue),
            refreshCmd: data["refresh_cmd"].stringValue,
            closeCmd: data["close_cmd"].stringValue,
            notifyClose: data["notify_close"].boolValue,
            autoDismissMs: data["auto_dismiss_ms"].intValue,
            notice: MudSduiNotice.parse(from: data["notice"]),
            tabs: tabs,
            blocks: blocks
        )
    }

    public mutating func applyPatch(_ data: MudJSONValue) {
        if let newTitle = data["title"].string {
            title = MudRichText.stripAllTags(newTitle)
        }
        if let newSub = data["subtitle"].string {
            subtitle = newSub
        }
        if !data["notice"].isNull {
            notice = MudSduiNotice.parse(from: data["notice"])
        } else if data["clear_notice"].boolValue {
            notice = nil
        }
        if let activeTabId = data["active_tab"].string {
            for idx in tabs.indices {
                tabs[idx].active = (tabs[idx].id == activeTabId)
            }
        }
        if let newTabsArr = data["tabs"].array {
            tabs = newTabsArr.enumerated().compactMap { idx, t in
                MudSduiTab.parse(from: t, fallbackIndex: idx)
            }
        }
        if let newBlocksArr = data["blocks"].array {
            blocks = newBlocksArr.enumerated().compactMap { idx, b in
                MudSduiBlock.parse(from: b, fallbackIndex: idx)
            }
        }
        if let replaceMap = data["replace_blocks"].object {
            for (targetId, rawBlk) in replaceMap {
                if let parsed = MudSduiBlock.parse(from: rawBlk, fallbackIndex: 0) {
                    var fixed = parsed
                    fixed.id = targetId
                    if let idx = blocks.firstIndex(where: { $0.id == targetId }) {
                        blocks[idx] = fixed
                    } else {
                        blocks.append(fixed)
                    }
                }
            }
        }
        if let removeArr = data["remove_blocks"].array {
            let removeIds = Set(removeArr.map(\.stringValue))
            blocks.removeAll { removeIds.contains($0.id) }
        }
    }
}

public struct MudSduiHudButton: Identifiable, Sendable, Equatable {
    public var id: String
    public var label: String
    public var icon: String
    public var colorTag: String
    public var cmd: String
    public var badge: Int

    public static func parse(from val: MudJSONValue, fallbackIndex: Int) -> MudSduiHudButton? {
        let label = MudRichText.stripAllTags(val["label"].stringValue)
        let cmd = val["cmd"].stringValue
        guard !label.isEmpty, !cmd.isEmpty else { return nil }
        let rawId = val["id"].stringValue
        return MudSduiHudButton(
            id: rawId.isEmpty ? "hud_\(fallbackIndex)" : rawId,
            label: label,
            icon: val["icon"].string ?? "sparkles",
            colorTag: val["color"].string ?? "HIY",
            cmd: cmd,
            badge: val["badge"].intValue
        )
    }
}

// MARK: - 服务端版本化同步《江湖宝典》攻略模型（支持 UserDefaults 持久化缓存与秒开）

public struct MudServerGuideCategory: Codable, Identifiable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var icon: String
    public var color: String
}

public struct MudServerGuideRow: Codable, Identifiable, Sendable, Equatable {
    public var id: String { "\(badge)|\(detail)" }
    public var badge: String
    public var detail: String
}

public struct MudServerGuideArticle: Codable, Identifiable, Sendable, Equatable {
    public var id: String
    public var category: String
    public var title: String
    public var subtitle: String
    public var bullets: [String]
    public var tableRows: [MudServerGuideRow]
    public var tip: String
    public var quickJump: String
}

public struct MudServerGuideBook: Codable, Sendable, Equatable {
    public var version: String
    public var categories: [MudServerGuideCategory]
    public var articles: [MudServerGuideArticle]

    public static func parse(from data: MudJSONValue) -> MudServerGuideBook? {
        let ver = data["version"].stringValue
        guard !ver.isEmpty else { return nil }
        let cats: [MudServerGuideCategory] = (data["categories"].array ?? []).compactMap { c in
            let id = c["id"].stringValue
            let name = c["name"].stringValue
            guard !id.isEmpty, !name.isEmpty else { return nil }
            return MudServerGuideCategory(
                id: id,
                name: name,
                icon: c["icon"].string ?? "book.fill",
                color: c["color"].string ?? "HIY"
            )
        }
        let arts: [MudServerGuideArticle] = (data["articles"].array ?? []).compactMap { a in
            let id = a["id"].stringValue
            let title = a["title"].stringValue
            guard !id.isEmpty, !title.isEmpty else { return nil }
            let bullets = (a["bullets"].array ?? []).map(\.stringValue).filter { !$0.isEmpty }
            let rows: [MudServerGuideRow] = (a["tableRows"].array ?? []).compactMap { r in
                let badge = r["badge"].stringValue
                let detail = r["detail"].stringValue
                guard !badge.isEmpty || !detail.isEmpty else { return nil }
                return MudServerGuideRow(badge: badge, detail: detail)
            }
            return MudServerGuideArticle(
                id: id,
                category: a["category"].stringValue,
                title: title,
                subtitle: a["subtitle"].stringValue,
                bullets: bullets,
                tableRows: rows,
                tip: a["tip"].stringValue,
                quickJump: a["quickJump"].stringValue
            )
        }
        guard !arts.isEmpty else { return nil }
        return MudServerGuideBook(version: ver, categories: cats, articles: arts)
    }
}
