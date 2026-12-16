import Foundation
import JavaScriptCore
import Observation

/// 原生触发器、宏录制与 JavaScriptCore 挂机脚本引擎
@MainActor
@Observable
public final class MudAutomationEngine {
    private let triggersStorageKey = "wushen_ios_triggers_v1"
    private let scriptStorageKey = "wushen_ios_js_script_v1"

    public var triggers: [MudTriggerRule] = [] {
        didSet { persistTriggers() }
    }

    public var userScriptSource: String = MudAutomationEngine.defaultSampleScript {
        didSet { UserDefaults.standard.set(userScriptSource, forKey: scriptStorageKey) }
    }

    public private(set) var isScriptRunning: Bool = false
    public private(set) var isRecordingMacro: Bool = false
    public private(set) var recordedMacroCommands: [String] = []
    public private(set) var scriptLogs: [String] = []

    private var lastFiredAt: [UUID: Date] = [:]
    private var scriptTask: Task<Void, Never>?

    public var onSendCommand: ((String) -> Void)?
    public var stateSnapshotProvider: (() -> [String: Any])?

    public static let defaultSampleScript = """
    // 武神传说2 iOS 原生挂机脚本示例
    // 可用 API: send(cmd), state(), log(text)
    const s = state();
    log("当前房间：" + s.roomName + " | 气血：" + s.hpPercent + "%");
    if (!s.inCombat && s.hpPercent < 75 && !s.isBusy) {
        send("liaoshang");
    } else if (!s.inCombat && s.mpPercent < 80 && !s.isBusy) {
        send("dazuo");
    }
    """

    public init() {
        if let savedScript = UserDefaults.standard.string(forKey: scriptStorageKey), !savedScript.isEmpty {
            self.userScriptSource = savedScript
        }
        loadTriggers()
    }

    public func setTriggerEnabled(id: UUID, isEnabled: Bool) {
        if let idx = triggers.firstIndex(where: { $0.id == id }) {
            triggers[idx].isEnabled = isEnabled
        }
    }

    public func removeTrigger(id: UUID) {
        triggers.removeAll { $0.id == id }
    }

    // MARK: - 宏指令录制

    public func toggleMacroRecording() {
        if isRecordingMacro {
            isRecordingMacro = false
        } else {
            recordedMacroCommands.removeAll()
            isRecordingMacro = true
        }
    }

    public func recordOutgoingCommandIfNeeded(_ cmd: String) {
        guard isRecordingMacro else { return }
        recordedMacroCommands.append(cmd)
    }

    public func replayMacro() {
        let cmds = recordedMacroCommands
        guard !cmds.isEmpty else { return }
        Task { @MainActor [weak self] in
            for cmd in cmds {
                self?.onSendCommand?(cmd)
                try? await Task.sleep(nanoseconds: 350_000_000)
            }
        }
    }

    // MARK: - 日志触发器匹配

    public func evaluateIncomingLog(plainText: String) {
        guard !plainText.isEmpty else { return }
        let now = Date()
        for rule in triggers where rule.isEnabled && !rule.pattern.isEmpty {
            if let last = lastFiredAt[rule.id], now.timeIntervalSince(last) < rule.cooldownSeconds {
                continue
            }
            let matched: Bool
            if rule.isRegex {
                matched = (try? NSRegularExpression(pattern: rule.pattern))
                    .map { regex in
                        let range = NSRange(plainText.startIndex..<plainText.endIndex, in: plainText)
                        return regex.firstMatch(in: plainText, range: range) != nil
                    } ?? false
            } else {
                matched = plainText.contains(rule.pattern)
            }

            if matched {
                lastFiredAt[rule.id] = now
                let cmds = rule.responseCommands
                    .split(separator: ";")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                for cmd in cmds {
                    onSendCommand?(cmd)
                }
            }
        }
    }

    // MARK: - JavaScriptCore 定时沙盒脚本

    public func startLoopScript(intervalSeconds: Double = 3.0) {
        stopScript()
        isScriptRunning = true
        appendScriptLog("▶ 已启动定时挂机脚本（周期 \(String(format: "%.1f", intervalSeconds)) 秒）")

        let source = userScriptSource
        let nanos = UInt64(max(1.0, intervalSeconds) * 1_000_000_000)
        scriptTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, self.isScriptRunning else { break }
                self.runJavaScriptOnce(source)
                try? await Task.sleep(nanoseconds: nanos)
            }
        }
    }

    public func runOnce() {
        runJavaScriptOnce(userScriptSource)
    }

    public func stopScript() {
        scriptTask?.cancel()
        scriptTask = nil
        if isScriptRunning {
            isScriptRunning = false
            appendScriptLog("■ 已停止挂机脚本")
        }
    }

    private func runJavaScriptOnce(_ code: String) {
        guard let context = JSContext() else { return }
        context.exceptionHandler = { [weak self] _, exception in
            let msg = exception?.toString() ?? "未知脚本错误"
            Task { @MainActor in
                self?.appendScriptLog("⚠️ JS异常: \(msg)")
            }
        }

        let sendBlock: @convention(block) (String) -> Void = { [weak self] cmd in
            let trimmed = cmd.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            Task { @MainActor in
                self?.onSendCommand?(trimmed)
            }
        }

        let logBlock: @convention(block) (String) -> Void = { [weak self] text in
            Task { @MainActor in
                self?.appendScriptLog(text)
            }
        }

        let snapshot = stateSnapshotProvider?() ?? [:]
        let stateBlock: @convention(block) () -> [String: Any] = {
            snapshot
        }

        context.setObject(sendBlock, forKeyedSubscript: "send" as NSString)
        context.setObject(sendBlock, forKeyedSubscript: "SendCommand" as NSString)
        context.setObject(logBlock, forKeyedSubscript: "log" as NSString)
        context.setObject(stateBlock, forKeyedSubscript: "state" as NSString)
        _ = context.evaluateScript(code)
    }

    private func appendScriptLog(_ text: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        scriptLogs.append("[\(formatter.string(from: Date()))] \(text)")
        if scriptLogs.count > 80 {
            scriptLogs.removeFirst(scriptLogs.count - 80)
        }
    }

    // MARK: - 持久化

    private func loadTriggers() {
        if let data = UserDefaults.standard.data(forKey: triggersStorageKey),
           let decoded = try? JSONDecoder().decode([MudTriggerRule].self, from: data) {
            self.triggers = decoded
        } else {
            self.triggers = [
                MudTriggerRule(
                    name: "内力打坐满自动停",
                    pattern: "你的内力接近圆满",
                    isRegex: false,
                    responseCommands: "state stop",
                    isEnabled: false
                ),
                MudTriggerRule(
                    name: "气血危急自动服金创药",
                    pattern: "你已经陷入半昏迷状态",
                    isRegex: false,
                    responseCommands: "use jinchuang",
                    isEnabled: false
                )
            ]
        }
    }

    private func persistTriggers() {
        if let data = try? JSONEncoder().encode(triggers) {
            UserDefaults.standard.set(data, forKey: triggersStorageKey)
        }
    }
}
