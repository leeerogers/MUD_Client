import SwiftUI
import WebKit

/// 轻量内联 SVG 验证码视图（渲染 `/api/user/validimage` 返回的 Base64 SVG）
struct SVGCaptchaWebView: UIViewRepresentable {
    let svgBase64: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard !svgBase64.isEmpty else { return }
        let html = """
        <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
        <style>html,body{margin:0;padding:0;background:transparent;display:flex;align-items:center;justify-content:center;height:100%;overflow:hidden;}
        img{height:40px;width:auto;border-radius:6px;}</style></head>
        <body><img src="data:image/svg+xml;base64,\(svgBase64)" alt="验证码"/></body></html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }
}

/// 登录、注册、服务器配置与多账号保险箱界面
struct AuthContainerView: View {
    @Bindable var store: MudGameStore

    enum AuthMode: String, CaseIterable {
        case login = "入世登录"
        case register = "开宗注册"
    }

    @State private var mode: AuthMode = .login
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var captchaCode: String = ""
    @State private var captchaSVGBase64: String = ""
    @State private var isShowingServerSheet = false
    @State private var registrationSuccessTip: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // 品牌卷首
                    VStack(spacing: 10) {
                        SealStatusBadge("武", isAlert: true)
                            .scaleEffect(1.35)
                            .padding(.bottom, 4)
                        Text("武神传说 贰")
                            .font(WuxiaTheme.largeTitleSerifFont)
                            .foregroundStyle(WuxiaTheme.primaryInk)
                        Text("水墨江湖 · 竖屏原生重制版")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.secondaryInk)
                    }
                    .padding(.top, 18)

                    // 当前服务器与区服切换条
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("当前驿站")
                                        .font(WuxiaTheme.captionFont)
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                    Text(store.currentProfile.name)
                                        .font(WuxiaTheme.sectionSerifFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                    Text(store.currentProfile.webBaseURL)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(WuxiaTheme.mutedInk)
                                }
                                Spacer()
                                WuxiaActionChip("切换驿站", systemImage: "server.rack", style: .gold) {
                                    isShowingServerSheet = true
                                }
                            }

                            if store.remoteNodes.count > 1 {
                                Picker("选择区服", selection: Binding(
                                    get: { store.selectedRemoteNodeId ?? store.remoteNodes.first?.id ?? 100 },
                                    set: { store.selectedRemoteNodeId = $0 }
                                )) {
                                    ForEach(store.remoteNodes) { node in
                                        Text("\(node.name) (\(node.ip):\(node.port))").tag(node.id)
                                    }
                                }
                                .pickerStyle(.menu)
                            }
                        }
                    }

                    // 登录 / 注册主卡片
                    WuxiaCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Picker("登录或注册", selection: $mode) {
                                ForEach(AuthMode.allCases, id: \.self) { m in
                                    Text(m.rawValue).tag(m)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: mode) { _, newMode in
                                store.authErrorMessage = nil
                                registrationSuccessTip = nil
                                if newMode == .register {
                                    Task { await reloadCaptcha() }
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("账号名称")
                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                TextField("3~15 位字母、数字或下划线", text: $username)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 46)
                                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("通行口令")
                                    .font(WuxiaTheme.captionFont.weight(.semibold))
                                    .foregroundStyle(WuxiaTheme.secondaryInk)
                                SecureField("请输入 6~20 位密码", text: $password)
                                    .textInputAutocapitalization(.never)
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 46)
                                    .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))
                            }

                            if mode == .register {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("图形验证码")
                                        .font(WuxiaTheme.captionFont.weight(.semibold))
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                    HStack(spacing: 10) {
                                        TextField("4 位验证码", text: $captchaCode)
                                            .textInputAutocapitalization(.never)
                                            .autocorrectionDisabled()
                                            .padding(.horizontal, 12)
                                            .frame(minHeight: 46)
                                            .background(WuxiaTheme.elevatedSlotBackground, in: RoundedRectangle(cornerRadius: 10))

                                        Button {
                                            Task { await reloadCaptcha() }
                                        } label: {
                                            ZStack {
                                                RoundedRectangle(cornerRadius: 10)
                                                    .fill(WuxiaTheme.elevatedSlotBackground)
                                                if captchaSVGBase64.isEmpty {
                                                    Text("点击加载")
                                                        .font(WuxiaTheme.captionFont)
                                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                                } else {
                                                    SVGCaptchaWebView(svgBase64: captchaSVGBase64)
                                                        .allowsHitTesting(false)
                                                }
                                            }
                                            .frame(width: 118, height: 46)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("刷新图形验证码")
                                    }
                                }
                            }

                            if let err = store.authErrorMessage, !err.isEmpty {
                                Label(err, systemImage: "exclamationmark.triangle.fill")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.cinnabarRed)
                            }

                            if let ok = registrationSuccessTip {
                                Label(ok, systemImage: "checkmark.seal.fill")
                                    .font(WuxiaTheme.captionFont)
                                    .foregroundStyle(WuxiaTheme.jadeGreen)
                            }

                            Button {
                                WuxiaHaptics.mediumImpact()
                                Task {
                                    if mode == .login {
                                        await store.loginAndConnect(username: username, password: password)
                                    } else {
                                        await performRegistration()
                                    }
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    if store.isBusyLoadingAuth || store.connectionPhase == .connecting || store.connectionPhase == .authenticating {
                                        ProgressView()
                                            .tint(.white)
                                    }
                                    Text(mode == .login ? "踏入江湖" : "注册并登录")
                                        .font(.system(.headline, design: .serif, weight: .bold))
                                }
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .background(WuxiaTheme.cinnabarRed, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(store.isBusyLoadingAuth)
                        }
                    }

                    // Keychain 多账号保险箱一键秒切
                    if !store.savedAccounts.isEmpty {
                        WuxiaCard {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Label("侠客名录（Keychain 多号秒切）", systemImage: "key.horizontal.fill")
                                        .font(WuxiaTheme.sectionSerifFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                    Spacer()
                                }

                                ForEach(store.savedAccounts) { acc in
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(acc.username)
                                                .font(WuxiaTheme.subheadlineFont)
                                                .foregroundStyle(WuxiaTheme.primaryInk)
                                            Text(acc.lastRoleName.map { "上次角色：\($0)" } ?? "尚未绑定默认角色")
                                                .font(WuxiaTheme.captionFont)
                                                .foregroundStyle(WuxiaTheme.secondaryInk)
                                        }
                                        Spacer()
                                        if acc.lastRoleId != nil {
                                            WuxiaActionChip("直入", style: .primary) {
                                                Task { await store.quickSwitchAccount(acc, enterLastRoleDirectly: true) }
                                            }
                                        }
                                        WuxiaActionChip("选角", style: .secondary) {
                                            username = acc.username
                                            password = acc.password
                                            Task { await store.quickSwitchAccount(acc, enterLastRoleDirectly: false) }
                                        }
                                        Button {
                                            KeychainVault.removeAccount(id: acc.id)
                                            store.savedAccounts = KeychainVault.loadAccounts()
                                        } label: {
                                            Image(systemName: "trash")
                                                .foregroundStyle(WuxiaTheme.mutedInk)
                                                .frame(width: 44, height: 44)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("移除保存账号 \(acc.username)")
                                    }
                                    .padding(.vertical, 4)
                                    Divider()
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .background(WuxiaTheme.canvasBackground)
            .task {
                await store.refreshServerNodes()
            }
            .sheet(isPresented: $isShowingServerSheet) {
                ServerProfileEditorSheet(store: store)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    private func reloadCaptcha() async {
        do {
            captchaSVGBase64 = try await store.apiClient.fetchCaptchaSVGBase64(baseURL: store.currentProfile.webBaseURL)
        } catch {
            store.authErrorMessage = "验证码获取失败：\(error.localizedDescription)"
        }
    }

    private func performRegistration() async {
        store.isBusyLoadingAuth = true
        store.authErrorMessage = nil
        defer { store.isBusyLoadingAuth = false }
        do {
            try await store.apiClient.register(
                username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                captcha: captchaCode.trimmingCharacters(in: .whitespacesAndNewlines),
                baseURL: store.currentProfile.webBaseURL
            )
            registrationSuccessTip = "账号注册成功，正在自动登入江湖…"
            mode = .login
            await store.loginAndConnect(username: username, password: password)
        } catch {
            store.authErrorMessage = error.localizedDescription
            await reloadCaptcha()
        }
    }
}

/// 服务器地址管理抽屉（支持 `http://ip:8088` 分端口直连与 `https://domain` + `wss://domain/ws` 反代隧道）
struct ServerProfileEditorSheet: View {
    @Bindable var store: MudGameStore
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var webBaseURL: String = "http://127.0.0.1:8088"
    @State private var wsOverrideURL: String = ""

    var body: some View {
        NavigationStack {
            List {
                Section("已保存驿站") {
                    ForEach(store.serverProfiles) { profile in
                        Button {
                            store.selectedProfileId = profile.id
                            Task { await store.refreshServerNodes() }
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(profile.name)
                                        .font(WuxiaTheme.subheadlineFont)
                                        .foregroundStyle(WuxiaTheme.primaryInk)
                                    Text(profile.webBaseURL)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(WuxiaTheme.secondaryInk)
                                    if !profile.wsOverrideURL.isEmpty {
                                        Text("WS: \(profile.wsOverrideURL)")
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(WuxiaTheme.bronzeGold)
                                    }
                                }
                                Spacer()
                                if profile.id == store.selectedProfileId {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(WuxiaTheme.cinnabarRed)
                                }
                            }
                            .frame(minHeight: 44)
                        }
                        .swipeActions {
                            if store.serverProfiles.count > 1 {
                                Button("删除", role: .destructive) {
                                    store.deleteServerProfile(id: profile.id)
                                }
                            }
                        }
                    }
                }

                Section("新增或自定义服务器") {
                    TextField("驿站名称（如：公网正式服）", text: $name)
                        .frame(minHeight: 44)
                    TextField("Web 地址 (如 http://192.168.1.10:8088 或 https://mud.example.com)", text: $webBaseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .frame(minHeight: 44)
                    TextField("可选 WS 地址 (留空自动推导；反代可填 wss://mud.example.com/ws)", text: $wsOverrideURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .frame(minHeight: 44)

                    Button {
                        let cleanWeb = webBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleanWeb.isEmpty else { return }
                        let profile = MudServerProfile(
                            name: name.isEmpty ? cleanWeb : name,
                            webBaseURL: cleanWeb,
                            wsOverrideURL: wsOverrideURL.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                        store.upsertServerProfile(profile)
                        Task { await store.refreshServerNodes() }
                        dismiss()
                    } label: {
                        Text("保存并切换至该服务器")
                            .font(WuxiaTheme.subheadlineFont)
                            .foregroundStyle(WuxiaTheme.cinnabarRed)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
            }
            .navigationTitle("江湖驿站配置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
