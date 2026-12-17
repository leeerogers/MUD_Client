import Foundation
import Network

/// 原生 WebSocket 连接状态
public enum MudConnectionPhase: Equatable, Sendable {
    case disconnected
    case connecting
    case authenticating
    case connected
    case reconnecting(attempt: Int)
}

/// 武神传说2 原生 WebSocket 引擎
/// - 支持首次握手 `"${u} ${p}"`、断线无感热重连 `"${u} ${p} ${roleId}"`（不中断后台打坐/战斗/挖矿）以及跨服 `"${u} ${p} ${pid} ${sid}"`
/// - 内置 20 秒 WebSocket Ping 保活与指数退避重连
@MainActor
public final class MudWebSocketClient {
    public var onPhaseChanged: ((MudConnectionPhase) -> Void)?
    public var onFrameReceived: ((String) -> Void)?
    public var onForegroundAliveConfirmed: (() -> Void)?

    private var urlSession: URLSession?
    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var pathMonitor: NWPathMonitor?
    private var lastNetworkSignature: String = ""

    private var targetURL: URL?
    private var authU: String = ""
    private var authP: String = ""
    private var hotReloginRoleId: String?
    private var crossServerId: String?

    private var manualDisconnect = false
    private var reconnectAttempt = 0
    private(set) public var phase: MudConnectionPhase = .disconnected {
        didSet {
            if oldValue != phase {
                onPhaseChanged?(phase)
            }
        }
    }

    public init() {
        startNetworkPathMonitor()
    }

    public func connect(
        url: URL,
        u: String,
        p: String,
        roleIdForHotRelogin: String? = nil,
        crossServerId: String? = nil
    ) {
        tearDownTasksOnly()
        self.manualDisconnect = false
        self.targetURL = url
        self.authU = u
        self.authP = p
        self.hotReloginRoleId = roleIdForHotRelogin
        self.crossServerId = crossServerId
        self.reconnectAttempt = 0
        openSocket(isReconnect: false)
    }

    public func bindActiveRoleForHotRelogin(_ roleId: String?) {
        self.hotReloginRoleId = roleId
    }

    public func disconnect() {
        manualDisconnect = true
        reconnectAttempt = 0
        tearDownTasksOnly()
        phase = .disconnected
    }

    /// App 从后台切回前台或发生网络切换时立即检查（0.75s 快速半开死连接探测，存活则同步状态，失联则秒级无感热重连）
    public func resumeIfNeeded() {
        guard !manualDisconnect, targetURL != nil, !authU.isEmpty, !authP.isEmpty else { return }
        if let task = webSocketTask, task.state == .running, phase == .connected {
            var resolved = false
            let watchdog = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 750_000_000)
                guard !Task.isCancelled, !resolved else { return }
                resolved = true
                self?.scheduleReconnect(immediate: true)
            }
            task.sendPing { [weak self] error in
                Task { @MainActor in
                    watchdog.cancel()
                    guard !resolved else { return }
                    resolved = true
                    if error != nil {
                        self?.scheduleReconnect(immediate: true)
                    } else {
                        self?.onForegroundAliveConfirmed?()
                    }
                }
            }
        } else {
            scheduleReconnect(immediate: true)
        }
    }

    private func startNetworkPathMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let sig: String
            if path.status == .satisfied {
                sig = path.availableInterfaces.map { "\($0.type):\($0.name)" }.joined(separator: "|")
            } else {
                sig = "unsatisfied"
            }
            Task { @MainActor in
                guard let self else { return }
                let prev = self.lastNetworkSignature
                self.lastNetworkSignature = sig
                guard !prev.isEmpty, prev != sig, sig != "unsatisfied", !self.manualDisconnect, self.targetURL != nil else {
                    return
                }
                // Wi-Fi <-> 蜂窝移动网络切换时主动即时自愈，无需等 20s 心跳超时
                self.resumeIfNeeded()
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.wushenmud.netpath"))
        self.pathMonitor = monitor
    }

    public func send(_ command: String) {
        guard let task = webSocketTask, task.state == .running else { return }
        task.send(.string(command)) { [weak self] error in
            if error != nil {
                Task { @MainActor in
                    self?.handleSocketDrop()
                }
            }
        }
    }

    // MARK: - 内部连接生命周期

    private func openSocket(isReconnect: Bool) {
        guard let url = targetURL else { return }
        phase = isReconnect ? .reconnecting(attempt: max(1, reconnectAttempt)) : .connecting

        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: config)
        let task = session.webSocketTask(with: url)
        task.maximumMessageSize = 512 * 1024

        self.urlSession = session
        self.webSocketTask = task
        task.resume()

        phase = .authenticating
        let handshakeFrame: String
        if let roleId = hotReloginRoleId, !roleId.isEmpty {
            if let sid = crossServerId, !sid.isEmpty {
                handshakeFrame = "\(authU) \(authP) \(roleId) \(sid)"
            } else {
                handshakeFrame = "\(authU) \(authP) \(roleId)"
            }
        } else {
            handshakeFrame = "\(authU) \(authP)"
        }

        task.send(.string(handshakeFrame)) { [weak self] error in
            Task { @MainActor in
                guard let self else { return }
                if error != nil {
                    self.handleSocketDrop()
                } else {
                    self.reconnectAttempt = 0
                    self.phase = .connected
                }
            }
        }

        startReceiveLoop(for: task)
        startPingLoop(for: task)
    }

    private func startReceiveLoop(for task: URLSessionWebSocketTask) {
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    guard let self else { return }
                    switch message {
                    case let .string(text):
                        self.onFrameReceived?(text)
                    case let .data(data):
                        if let text = String(data: data, encoding: .utf8) {
                            self.onFrameReceived?(text)
                        }
                    @unknown default:
                        break
                    }
                } catch {
                    if !Task.isCancelled {
                        self?.handleSocketDrop()
                    }
                    break
                }
            }
        }
    }

    private func startPingLoop(for task: URLSessionWebSocketTask) {
        pingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000_000) // 20s 心跳
                guard !Task.isCancelled, task.state == .running else { break }
                task.sendPing { [weak self] error in
                    if error != nil {
                        Task { @MainActor in
                            self?.handleSocketDrop()
                        }
                    }
                }
            }
        }
    }

    private func handleSocketDrop() {
        guard !manualDisconnect else { return }
        scheduleReconnect(immediate: false)
    }

    private func scheduleReconnect(immediate: Bool) {
        guard !manualDisconnect, targetURL != nil else { return }
        tearDownTasksOnly()
        reconnectAttempt += 1
        phase = .reconnecting(attempt: reconnectAttempt)

        let delaySeconds: Double
        if immediate {
            delaySeconds = 0.15
        } else {
            let steps = [0.3, 1.0, 2.0, 3.5, 5.0]
            delaySeconds = steps[min(steps.count - 1, max(0, reconnectAttempt - 1))]
        }

        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            guard !Task.isCancelled, let self, !self.manualDisconnect else { return }
            self.openSocket(isReconnect: true)
        }
    }

    private func tearDownTasksOnly() {
        reconnectTask?.cancel()
        reconnectTask = nil
        pingTask?.cancel()
        pingTask = nil
        receiveTask?.cancel()
        receiveTask = nil

        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
    }
}
