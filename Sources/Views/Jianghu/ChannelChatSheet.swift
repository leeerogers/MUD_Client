import SwiftUI

/// 多频道江湖传音抽屉（世界闲聊 / 组队 / 门派 / 帮派 / 全区 / 当前房间 + 快捷表情）
struct ChannelChatSheet: View {
    @Bindable var store: MudGameStore
    @Environment(\.dismiss) private var dismiss

    @State private var filterChannel: String = "all"
    @State private var sendChannel: String = "chat"
    @State private var tellTarget: String = ""
    @State private var messageDraft: String = ""

    private let filterOptions: [(id: String, name: String)] = [
        ("all", "全部"),
        ("chat", "闲聊"),
        ("fam", "门派"),
        ("pty", "帮派"),
        ("tm", "队伍/密语"),
        ("es", "全区"),
        ("rumor", "谣言"),
        ("sys", "系统")
    ]

    private let sendOptions: [(cmd: String, name: String)] = [
        ("chat", "闲聊"),
        ("say", "当前"),
        ("fam", "门派"),
        ("pty", "帮派"),
        ("tm", "队伍"),
        ("tell", "密语"),
        ("es", "全区")
    ]

    private let quickEmotes: [(verb: String, label: String)] = [
        ("微笑", "微笑"),
        ("哈哈", "哈哈大笑"),
        ("作揖", "躬身作揖"),
        ("打招呼", "抱拳问好"),
        ("佩服", "滔滔景仰"),
        ("恭喜", "恭喜道贺"),
        ("感谢", "衷心感谢"),
        ("好样的", "竖大拇指"),
        ("无奈", "无奈耸肩"),
        ("叹气", "深深叹气"),
        ("大哭", "嚎啕大哭"),
        ("后会有期", "后会有期")
    ]

    private var filteredMessages: [MudChatMessage] {
        if filterChannel == "all" { return store.chatMessages }
        return store.chatMessages.filter { $0.channel == filterChannel }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(0..<filterOptions.count, id: \.self) { idx in
                            let opt = filterOptions[idx]
                            WuxiaActionChip(
                                opt.name,
                                style: filterChannel == opt.id ? .primary : .secondary
                            ) {
                                filterChannel = opt.id
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                }
                .fixedSize(horizontal: false, vertical: true)

                Divider()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            if filteredMessages.isEmpty {
                                Text("暂无该频道传音")
                                    .font(WuxiaTheme.subheadlineFont)
                                    .foregroundStyle(WuxiaTheme.mutedInk)
                                    .padding(.top, 40)
                                    .frame(maxWidth: .infinity, alignment: .center)
                            } else {
                                ForEach(filteredMessages) { msg in
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(msg.channelLabel)
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(WuxiaTheme.bronzeGold, in: RoundedRectangle(cornerRadius: 4))

                                            if !msg.familyName.isEmpty {
                                                Text(msg.familyName)
                                                    .font(.caption2)
                                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                            }

                                            if !msg.senderName.isEmpty {
                                                Button {
                                                    let cleanSender = msg.senderName
                                                        .replacingOccurrences(of: "(密语)", with: "")
                                                        .trimmingCharacters(in: .whitespacesAndNewlines)
                                                    if !cleanSender.isEmpty, cleanSender != store.playerName {
                                                        tellTarget = msg.senderUid.isEmpty ? cleanSender : msg.senderUid
                                                        sendChannel = "tell"
                                                    }
                                                } label: {
                                                    Text(msg.senderName)
                                                        .font(WuxiaTheme.subheadlineFont)
                                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                        Text(MudRichText.parse(msg.rawContent).attributed)
                                            .font(WuxiaTheme.logBodyFont)
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(WuxiaTheme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
                                    .id(msg.id)
                                }
                            }

                            Color.clear
                                .frame(height: 2)
                                .id("__CHAT_BOTTOM__")
                        }
                        .padding(14)
                    }
                    .onAppear {
                        if store.autoScrollLog {
                            scrollChatToBottom(proxy: proxy, animated: false)
                        }
                    }
                    .onChange(of: filteredMessages.last?.id) { _, _ in
                        guard store.autoScrollLog else { return }
                        scrollChatToBottom(proxy: proxy, animated: false)
                    }
                    .onChange(of: filterChannel) { _, _ in
                        guard store.autoScrollLog else { return }
                        scrollChatToBottom(proxy: proxy, animated: false)
                    }
                    .onChange(of: store.autoScrollLog) { _, isEnabled in
                        if isEnabled {
                            scrollChatToBottom(proxy: proxy, animated: true)
                        }
                    }
                }

                Divider()

                VStack(spacing: 8) {
                    if sendChannel == "tell" {
                        HStack(spacing: 8) {
                            Image(systemName: "person.wave.2.fill")
                                .font(.caption)
                                .foregroundStyle(WuxiaTheme.cinnabarRed)
                            Text("密语对象：")
                                .font(WuxiaTheme.captionFont.weight(.semibold))
                                .foregroundStyle(WuxiaTheme.secondaryInk)
                            TextField("输入对方姓名或 ID（点上方玩家名可快速填入）", text: $tellTarget)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(WuxiaTheme.subheadlineFont)
                                .padding(.horizontal, 10)
                                .frame(minHeight: 36)
                                .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 8))
                        }
                    }

                    HStack(spacing: 8) {
                        Menu {
                            ForEach(0..<sendOptions.count, id: \.self) { idx in
                                let opt = sendOptions[idx]
                                Button(opt.name) { sendChannel = opt.cmd }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(sendOptions.first(where: { $0.cmd == sendChannel })?.name ?? "闲聊")
                                    .font(WuxiaTheme.captionFont.weight(.bold))
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption2)
                            }
                            .foregroundStyle(WuxiaTheme.bronzeGold)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))
                        }

                        Menu {
                            ForEach(0..<quickEmotes.count, id: \.self) { idx in
                                let em = quickEmotes[idx]
                                Button(em.label) {
                                    let ch = (sendChannel == "tell" || sendChannel == "say") ? "chat" : sendChannel
                                    store.sendCommand("\(ch) *\(em.verb)")
                                }
                            }
                        } label: {
                            Image(systemName: "face.smiling")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(WuxiaTheme.bronzeGold)
                                .frame(width: 40, height: 44)
                                .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))
                        }

                        TextField(sendChannel == "tell" ? "输入千里传音密语…" : "仗剑发言…", text: $messageDraft)
                            .submitLabel(.send)
                            .onSubmit { sendChat() }
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))

                        WuxiaActionChip("传音", style: .primary) {
                            sendChat()
                        }
                    }
                }
                .padding(12)
                .background(WuxiaTheme.cardBackground)
            }
            .background(WuxiaTheme.canvasBackground)
            .navigationTitle("江湖传音")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        WuxiaHaptics.lightTap()
                        store.autoScrollLog.toggle()
                    } label: {
                        Text(store.autoScrollLog ? "自动滚:开" : "自动滚:关")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(store.autoScrollLog ? WuxiaTheme.jadeGreen : WuxiaTheme.bronzeGold)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func scrollChatToBottom(proxy: ScrollViewProxy, animated: Bool) {
        if animated {
            DispatchQueue.main.async {
                withAnimation(.easeOut(duration: 0.18)) {
                    proxy.scrollTo("__CHAT_BOTTOM__", anchor: .bottom)
                }
            }
        } else {
            let snap = {
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    proxy.scrollTo("__CHAT_BOTTOM__", anchor: .bottom)
                }
            }
            snap()
            DispatchQueue.main.async {
                snap()
            }
        }
    }

    private func sendChat() {
        let content = messageDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return }
        if sendChannel == "tell" {
            let target = tellTarget.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !target.isEmpty else { return }
            store.sendCommand("tell \(target) \(content)")
        } else {
            store.sendCommand("\(sendChannel) \(content)")
        }
        messageDraft = ""
    }
}
