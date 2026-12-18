import SwiftUI

// MARK: - 服务端驱动协议化动态 UI 原生渲染器（100% 严守既有窗口坐标、圆角、阴影与尺寸规范）

struct SduiFloatingCardView: View {
    @Bindable var store: MudGameStore
    let modal: MudSduiModal
    let availableSize: CGSize

    var body: some View {
        let cardWidth = max(280, availableSize.width - 28)
        let cardHeight = min(
            max(340, availableSize.height * 0.68),
            max(340, availableSize.height - 56)
        )

        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: modal.icon.isEmpty ? "sparkles.rectangle.stack.fill" : modal.icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(WuxiaTheme.cinnabarRed)

                Text(modal.title)
                    .font(WuxiaTheme.sectionSerifFont)
                    .foregroundStyle(WuxiaTheme.primaryInk)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if !modal.refreshCmd.isEmpty {
                    Button {
                        WuxiaHaptics.lightTap()
                        store.sendCommand(modal.refreshCmd)
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                            .frame(width: 34, height: 34)
                            .background(WuxiaTheme.elevatedSlotBackground, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("刷新当前面板")
                }

                Button {
                    WuxiaHaptics.lightTap()
                    store.dismissActiveSduiModal()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(WuxiaTheme.primaryInk)
                        .frame(width: 34, height: 34)
                        .background(WuxiaTheme.elevatedSlotBackground, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭面板")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(WuxiaTheme.cardBackground)

            Divider()

            SduiModalBodyContent(store: store, modal: modal, isCompactDialog: false)
                .id(modal.id)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: cardWidth, height: cardHeight)
        .background(WuxiaTheme.canvasBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.55), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.38), radius: 22, y: 8)
    }
}

struct SduiCenterDialogView: View {
    @Bindable var store: MudGameStore
    let modal: MudSduiModal

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                if !modal.seal.isEmpty {
                    SealStatusBadge(modal.seal, isAlert: false)
                } else {
                    Image(systemName: modal.icon.isEmpty ? "hammer.fill" : modal.icon)
                        .foregroundStyle(WuxiaTheme.bronzeGold)
                }
                Text(modal.title)
                    .font(WuxiaTheme.titleSerifFont)
                    .foregroundStyle(WuxiaTheme.bronzeGold)
                    .lineLimit(1)
                Spacer()
                Button {
                    WuxiaHaptics.lightTap()
                    store.dismissActiveSduiModal()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
            }

            Divider()

            SduiModalBodyContent(store: store, modal: modal, isCompactDialog: true)
                .id(modal.id)
        }
        .padding(18)
        .background(WuxiaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(WuxiaTheme.bronzeGold.opacity(0.65), lineWidth: 1.2)
        )
        .padding(.horizontal, 26)
        .frame(maxHeight: .infinity, alignment: .center)
        .shadow(color: .black.opacity(0.38), radius: 18, y: 6)
    }
}

struct SduiBannerOverlayView: View {
    @Bindable var store: MudGameStore
    let modal: MudSduiModal
    let topOverlayPad: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: modal.icon.isEmpty ? "bell.badge.fill" : modal.icon)
                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                Text(modal.title)
                    .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                    .foregroundStyle(WuxiaTheme.primaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    WuxiaHaptics.lightTap()
                    store.dismissActiveSduiModal()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
            }

            SduiModalBodyContent(store: store, modal: modal, isCompactDialog: true)
                .id(modal.id)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(WuxiaTheme.cinnabarRed.opacity(0.45), lineWidth: 1)
        )
        .padding(.horizontal, 16)
        .padding(.top, topOverlayPad)
        .shadow(color: .black.opacity(0.16), radius: 12, y: 4)
    }
}

struct SduiSheetContainerView: View {
    @Bindable var store: MudGameStore
    let modal: MudSduiModal

    var body: some View {
        NavigationStack {
            SduiModalBodyContent(store: store, modal: modal, isCompactDialog: false)
                .id(modal.id)
                .background(WuxiaTheme.canvasBackground)
                .navigationTitle(modal.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if !modal.refreshCmd.isEmpty {
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                store.sendCommand(modal.refreshCmd)
                            } label: {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") {
                            store.dismissActiveSduiModal()
                        }
                    }
                }
        }
    }
}

// MARK: - 通用积木块渲染体（保持同一 modal.id 滚动偏移、展开态与输入框草稿不丢失）

struct SduiModalBodyContent: View {
    @Bindable var store: MudGameStore
    let modal: MudSduiModal
    let isCompactDialog: Bool

    @State private var inputDrafts: [String: String] = [:]
    @State private var expandedRowIds: Set<String> = []
    @State private var initializedRows: Set<String> = []
    @State private var pendingConfirmButton: MudSduiButton?

    var body: some View {
        VStack(spacing: 0) {
            if !modal.subtitle.isEmpty {
                HStack {
                    Text(MudRichText.parse(modal.subtitle).attributed)
                        .font(WuxiaTheme.captionFont.weight(.medium))
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, isCompactDialog ? 0 : 12)
                .padding(.vertical, isCompactDialog ? 2 : 7)
                .background(isCompactDialog ? Color.clear : WuxiaTheme.cardBackground)

                if !isCompactDialog {
                    Divider()
                }
            }

            if !modal.tabs.isEmpty {
                tabsStrip
                if !isCompactDialog {
                    Divider()
                }
            }

            if isCompactDialog {
                blocksStack
                    .padding(.top, (!modal.subtitle.isEmpty || !modal.tabs.isEmpty) ? 6 : 0)
            } else {
                ScrollView {
                    blocksStack
                        .padding(12)
                }
            }
        }
        .alert(
            "确认操作",
            isPresented: Binding(
                get: { pendingConfirmButton != nil },
                set: { if !$0 { pendingConfirmButton = nil } }
            ),
            presenting: pendingConfirmButton
        ) { btn in
            Button("取消", role: .cancel) {
                pendingConfirmButton = nil
            }
            Button(btn.label, role: btn.style == "danger" ? .destructive : nil) {
                executeButtonAction(btn, skipConfirm: true)
                pendingConfirmButton = nil
            }
        } message: { btn in
            Text(btn.confirm)
        }
    }

    private var tabsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(modal.tabs) { tab in
                    Button {
                        WuxiaHaptics.lightTap()
                        if !tab.cmd.isEmpty {
                            store.sendCommand(tab.cmd)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(tab.label)
                                .font(.system(size: 12.5, weight: tab.active ? .bold : .medium))
                            if tab.badge > 0 {
                                Text("\(min(99, tab.badge))")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(WuxiaTheme.cinnabarRed, in: Capsule())
                            }
                        }
                        .foregroundStyle(tab.active ? Color.white : WuxiaTheme.primaryInk)
                        .padding(.horizontal, 12)
                        .frame(height: 29)
                        .background(
                            Capsule()
                                .fill(tab.active ? WuxiaTheme.cinnabarRed : WuxiaTheme.elevatedSlotBackground)
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    tab.active ? WuxiaTheme.cinnabarRed : WuxiaTheme.hairlineBorder,
                                    lineWidth: 0.8
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, isCompactDialog ? 0 : 12)
            .padding(.vertical, 7)
        }
        .background(isCompactDialog ? Color.clear : WuxiaTheme.cardBackground)
    }

    private var blocksStack: some View {
        VStack(alignment: .leading, spacing: 11) {
            if let notice = modal.notice {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: notice.isError ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(notice.isError ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                        .padding(.top, 1)
                    Text(MudRichText.parse(notice.text).attributed)
                        .font(WuxiaTheme.captionFont.weight(.medium))
                        .foregroundStyle(notice.isError ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(9)
                .background(
                    (notice.isError ? WuxiaTheme.cinnabarRed : WuxiaTheme.jadeGreen).opacity(0.11),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }

            ForEach(modal.blocks) { blk in
                renderBlock(blk)
            }
        }
    }

    @ViewBuilder
    private func renderBlock(_ blk: MudSduiBlock) -> some View {
        switch blk.payload {
        case let .richText(content, useCard):
            let txt = Text(MudRichText.parse(content).attributed)
                .font(WuxiaTheme.subheadlineFont)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if useCard && !isCompactDialog {
                WuxiaCard(padding: 12) { txt }
            } else {
                txt
            }

        case let .kvGrid(columns, items):
            let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: max(1, min(4, columns)))
            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(items) { kv in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(kv.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(WuxiaTheme.mutedInk)
                            .lineLimit(1)
                        Text(MudRichText.parse(kv.value).attributed)
                            .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                            .foregroundStyle(WuxiaTheme.primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(WuxiaTheme.hairlineBorder, lineWidth: 0.8)
                    )
                }
            }

        case let .progress(label, current, total, rightText, tint):
            let ratio = max(0.0, min(1.0, total > 0 ? (current / total) : 0.0))
            let barColor = resolveTintColor(tint)
            WuxiaCard(padding: 11) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(label)
                            .font(WuxiaTheme.captionFont.weight(.semibold))
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        Spacer()
                        Text(rightText.isEmpty ? "\(Int(current)) / \(Int(total))" : rightText)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(barColor)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(WuxiaTheme.elevatedSlotBackground)
                            Capsule()
                                .fill(barColor)
                                .frame(width: max(4, geo.size.width * ratio))
                        }
                    }
                    .frame(height: 8)
                }
            }

        case let .itemList(items):
            VStack(spacing: 8) {
                ForEach(items) { row in
                    renderListRow(row)
                }
            }

        case let .buttonGroup(title, layout, buttons):
            VStack(alignment: .leading, spacing: 7) {
                if !title.isEmpty {
                    Text(title)
                        .font(WuxiaTheme.captionFont.weight(.semibold))
                        .foregroundStyle(WuxiaTheme.secondaryInk)
                }
                renderButtons(buttons, layout: layout)
            }

        case let .formInput(title, placeholder, defaultValue, keyboard, submitLabel, cmdTemplate, closeOnSubmit):
            WuxiaCard(padding: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    if !title.isEmpty {
                        Text(title)
                            .font(WuxiaTheme.captionFont.weight(.semibold))
                            .foregroundStyle(WuxiaTheme.primaryInk)
                    }
                    HStack(spacing: 8) {
                        TextField(
                            placeholder,
                            text: Binding(
                                get: { inputDrafts[blk.id] ?? defaultValue },
                                set: { inputDrafts[blk.id] = $0 }
                            )
                        )
                        .keyboardType(keyboard == "number" ? .numberPad : .default)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(WuxiaTheme.subheadlineFont)
                        .padding(.horizontal, 11)
                        .frame(minHeight: 38)
                        .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                        WuxiaActionChip(submitLabel, style: .primary) {
                            let val = (inputDrafts[blk.id] ?? defaultValue).trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !val.isEmpty else { return }
                            let finalCmd = cmdTemplate.replacingOccurrences(of: "${value}", with: val)
                            store.sendCommand(finalCmd)
                            inputDrafts[blk.id] = ""
                            if closeOnSubmit {
                                store.dismissActiveSduiModal(skipCloseCmd: true)
                            }
                        }
                    }
                }
            }

        case .divider:
            Divider()
        }
    }

    private func renderListRow(_ row: MudSduiListItem) -> some View {
        let isExpanded = expandedRowIds.contains(row.id) || (row.defaultExpanded && !initializedRows.contains(row.id))

        return WuxiaCard(padding: 11) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 8) {
                    if let g = row.grade {
                        GradeTagBadge(grade: g)
                    } else if !row.icon.isEmpty {
                        Image(systemName: row.icon)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(MudRichText.parse(row.title).attributed)
                                .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                                .foregroundStyle(WuxiaTheme.primaryInk)
                            if !row.badge.isEmpty {
                                Text(row.badge)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(WuxiaTheme.bronzeGold)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(WuxiaTheme.bronzeGold.opacity(0.14), in: RoundedRectangle(cornerRadius: 4))
                            }
                        }
                        if !row.subtitle.isEmpty {
                            Text(MudRichText.parse(row.subtitle).attributed)
                                .font(WuxiaTheme.captionFont)
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                        }
                    }

                    Spacer(minLength: 4)

                    if !row.buttons.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(row.buttons) { btn in
                                WuxiaActionChip(btn.label, systemImage: btn.icon.isEmpty ? nil : btn.icon, style: mapChipStyle(btn.style)) {
                                    executeButtonAction(btn, skipConfirm: false)
                                }
                                .disabled(btn.disabled)
                                .opacity(btn.disabled ? 0.45 : 1.0)
                            }
                        }
                    } else if row.expandable && !row.detail.isEmpty {
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(WuxiaTheme.mutedInk)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    guard row.expandable, !row.detail.isEmpty else { return }
                    WuxiaHaptics.lightTap()
                    initializedRows.insert(row.id)
                    if isExpanded {
                        expandedRowIds.remove(row.id)
                    } else {
                        expandedRowIds.insert(row.id)
                    }
                }

                if (!row.expandable || isExpanded) && !row.detail.isEmpty {
                    Divider()
                    Text(MudRichText.parse(row.detail).attributed)
                        .font(WuxiaTheme.captionFont)
                        .foregroundStyle(WuxiaTheme.primaryInk)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private func renderButtons(_ buttons: [MudSduiButton], layout: String) -> some View {
        switch layout {
        case "grid-3":
            let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(buttons) { btn in
                    gridButtonCell(btn)
                }
            }
        case "grid-2":
            let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
            LazyVGrid(columns: cols, spacing: 8) {
                ForEach(buttons) { btn in
                    gridButtonCell(btn)
                }
            }
        case "stack":
            VStack(spacing: 8) {
                ForEach(buttons) { btn in
                    gridButtonCell(btn)
                }
            }
        default:
            WuxiaFlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(buttons) { btn in
                    WuxiaActionChip(
                        btn.label,
                        systemImage: btn.icon.isEmpty ? nil : btn.icon,
                        style: mapChipStyle(btn.style)
                    ) {
                        executeButtonAction(btn, skipConfirm: false)
                    }
                    .disabled(btn.disabled)
                    .opacity(btn.disabled ? 0.45 : 1.0)
                }
            }
        }
    }

    private func gridButtonCell(_ btn: MudSduiButton) -> some View {
        let fg: Color = {
            switch btn.style {
            case "gold": return WuxiaTheme.bronzeGold
            case "secondary": return WuxiaTheme.secondaryInk
            default: return .white
            }
        }()
        let bg: Color = {
            switch btn.style {
            case "gold": return WuxiaTheme.bronzeGold.opacity(0.15)
            case "secondary": return WuxiaTheme.elevatedSlotBackground
            default: return WuxiaTheme.cinnabarRed
            }
        }()
        let border: Color = {
            switch btn.style {
            case "gold": return WuxiaTheme.bronzeGold.opacity(0.5)
            case "secondary": return WuxiaTheme.hairlineBorder
            default: return WuxiaTheme.cinnabarRed
            }
        }()

        return Button {
            WuxiaHaptics.lightTap()
            executeButtonAction(btn, skipConfirm: false)
        } label: {
            HStack(spacing: 5) {
                if !btn.icon.isEmpty {
                    Image(systemName: btn.icon)
                        .font(.caption.weight(.bold))
                }
                Text(btn.label)
                    .font(WuxiaTheme.subheadlineFont.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity, minHeight: btn.style == "secondary" ? 34 : 38)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(bg))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(border, lineWidth: 0.9)
            )
        }
        .buttonStyle(.plain)
        .disabled(btn.disabled)
        .opacity(btn.disabled ? 0.42 : 1.0)
    }

    private func executeButtonAction(_ btn: MudSduiButton, skipConfirm: Bool) {
        guard !btn.disabled else { return }
        if !skipConfirm && !btn.confirm.isEmpty {
            pendingConfirmButton = btn
            return
        }
        if !btn.cmd.isEmpty {
            store.sendCommand(btn.cmd)
        }
        if !btn.openTab.isEmpty, let targetTab = resolveMainTab(btn.openTab) {
            store.selectedTab = targetTab
        }
        if btn.close {
            store.dismissActiveSduiModal(skipCloseCmd: true)
        }
    }

    private func resolveMainTab(_ key: String) -> MudMainTab? {
        if let intVal = Int(key), let t = MudMainTab(rawValue: intVal) {
            return t
        }
        switch key {
        case "jianghu": return .jianghu
        case "characterPack", "pack", "character": return .characterPack
        case "martial", "skills": return .martial
        case "market", "shop": return .market
        case "realms", "fb": return .realms
        case "tasks": return .tasks
        case "mail": return .mail
        case "social": return .social
        case "rank": return .rank
        case "automation", "settings": return .automation
        case "cultivation": return .cultivation
        case "guide", "help": return .guide
        default: return nil
        }
    }

    private func mapChipStyle(_ raw: String) -> WuxiaActionChip.Style {
        switch raw {
        case "gold": return .gold
        case "secondary": return .secondary
        case "danger": return .danger
        default: return .primary
        }
    }

    private func resolveTintColor(_ raw: String) -> Color {
        switch raw {
        case "green": return WuxiaTheme.jadeGreen
        case "red": return WuxiaTheme.cinnabarRed
        case "azure": return WuxiaTheme.qiAzure
        default: return WuxiaTheme.bronzeGold
        }
    }
}
