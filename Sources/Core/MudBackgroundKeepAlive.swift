import AVFoundation
import Foundation
import UIKit

/// iOS 真后台常驻保活引擎
/// - 结合 `UIBackgroundModes: [audio]`、`AVAudioSession(.playback, options: [.mixWithOthers])` 与内存合成静音 PCM 循环流，
///   使切后台、回微信、锁屏期间进程与 WebSocket 心跳、本地挂机脚本持续常驻不断线；
/// - 采用 `.mixWithOthers` 且音量恒为 `0.0`，不打断、不压低任何音乐/视频 App，也不占用锁屏媒体卡片；
/// - 同时内置 `beginBackgroundTask` 瞬态护航，即便用户手动关闭「后台常驻」开关，短时间切后台（约 30 秒内）也不会掉线。
@MainActor
public final class MudBackgroundKeepAlive {
    public static let shared = MudBackgroundKeepAlive()

    private var silentPlayer: AVAudioPlayer?
    private var backgroundTaskId: UIBackgroundTaskIdentifier = .invalid
    private var isPersistentEnabled: Bool = false
    private var observersInstalled: Bool = false
    private var otaSuspensionUntil: Date = .distantPast
    private let silentWavData: Data

    public var isSuspendedForOTA: Bool {
        Date() < otaSuspensionUntil
    }

    private init() {
        self.silentWavData = Self.makeSilentWAVData(sampleRate: 8000, durationSeconds: 1)
        installAudioSessionObserversIfNeeded()
    }

    /// 发起 Ad-Hoc OTA 覆盖安装前调用：立刻停掉静音流、注销 AVAudioSession 并释放 beginBackgroundTask，
    /// 确保 iOS `appstored / installd` 在后台检测到 0 个进程保活断言从而无需手动划后台即可原地覆盖安装。
    public func suspendForOTAUpdate(seconds: TimeInterval = 120) {
        otaSuspensionUntil = Date().addingTimeInterval(seconds)
        endTransientBackgroundGuard()
        stopSilentAudio()
    }

    public func clearOTASuspension(shouldKeepAlive: Bool) {
        otaSuspensionUntil = .distantPast
        updatePersistentState(shouldKeepAlive: shouldKeepAlive)
    }

    /// 同步常驻状态（仅当已进入游戏世界且开启「后台常驻不断线」时激活静音保活流）
    public func updatePersistentState(shouldKeepAlive: Bool) {
        isPersistentEnabled = shouldKeepAlive
        if isSuspendedForOTA {
            endTransientBackgroundGuard()
            stopSilentAudio()
            return
        }
        if shouldKeepAlive {
            startSilentAudioIfNeeded()
        } else {
            stopSilentAudio()
        }
    }

    /// App 退入后台时调用：确保静音流在播，同时申请系统瞬态后台执行配额兜底
    public func handleDidEnterBackground(shouldKeepAlive: Bool) {
        isPersistentEnabled = shouldKeepAlive
        if isSuspendedForOTA {
            endTransientBackgroundGuard()
            stopSilentAudio()
            return
        }
        beginTransientBackgroundGuard()
        if shouldKeepAlive {
            startSilentAudioIfNeeded()
        }
    }

    /// App 即将失活（下拉通知中心/上滑切应用瞬间，仍在进入 `.background` 之前）预先唤醒音频会话，避免后台激活被系统拒绝
    public func handleWillResignActive(shouldKeepAlive: Bool) {
        isPersistentEnabled = shouldKeepAlive
        if isSuspendedForOTA {
            endTransientBackgroundGuard()
            stopSilentAudio()
            return
        }
        if shouldKeepAlive {
            startSilentAudioIfNeeded()
        }
    }

    /// App 回到前台时释放瞬态 backgroundTask，按需维持静音流就绪
    public func handleDidBecomeActive(shouldKeepAlive: Bool) {
        isPersistentEnabled = shouldKeepAlive
        endTransientBackgroundGuard()
        if isSuspendedForOTA {
            stopSilentAudio()
            return
        }
        if shouldKeepAlive {
            startSilentAudioIfNeeded()
        } else {
            stopSilentAudio()
        }
    }

    // MARK: - 静音音频循环

    private func startSilentAudioIfNeeded() {
        guard !isSuspendedForOTA else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])

            if let player = silentPlayer {
                if !player.isPlaying {
                    player.volume = 0.0
                    player.play()
                }
                return
            }

            let player = try AVAudioPlayer(data: silentWavData, fileTypeHint: AVFileType.wav.rawValue)
            player.numberOfLoops = -1
            player.volume = 0.0
            player.prepareToPlay()
            player.play()
            self.silentPlayer = player
        } catch {
            // 个别通话/独占音频场景下激活受限，交由瞬态 backgroundTask 与回前台秒级热重连兜底
        }
    }

    private func stopSilentAudio() {
        if let player = silentPlayer {
            player.stop()
            silentPlayer = nil
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private func installAudioSessionObserversIfNeeded() {
        guard !observersInstalled else { return }
        observersInstalled = true

        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let typeRaw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor in
                guard let self, self.isPersistentEnabled else { return }
                if typeRaw == AVAudioSession.InterruptionType.ended.rawValue {
                    self.startSilentAudioIfNeeded()
                }
            }
        }

        NotificationCenter.default.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.silentPlayer = nil
                if self.isPersistentEnabled {
                    self.startSilentAudioIfNeeded()
                }
            }
        }
    }

    // MARK: - 系统瞬态后台任务护航

    private func beginTransientBackgroundGuard() {
        endTransientBackgroundGuard()
        guard !isSuspendedForOTA else { return }
        backgroundTaskId = UIApplication.shared.beginBackgroundTask(withName: "WuShenMudSocketKeepAlive") { [weak self] in
            Task { @MainActor in
                self?.endTransientBackgroundGuard()
            }
        }
    }

    private func endTransientBackgroundGuard() {
        guard backgroundTaskId != .invalid else { return }
        let id = backgroundTaskId
        backgroundTaskId = .invalid
        UIApplication.shared.endBackgroundTask(id)
    }

    // MARK: - 纯内存合成 16-bit 单声道全零 PCM WAV

    private static func makeSilentWAVData(sampleRate: UInt32, durationSeconds: UInt32) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let bytesPerSample = UInt32(bitsPerSample / 8)
        let pcmDataSize = sampleRate * durationSeconds * UInt32(numChannels) * bytesPerSample
        let riffChunkSize = 36 + pcmDataSize
        let byteRate = sampleRate * UInt32(numChannels) * bytesPerSample
        let blockAlign = numChannels * (bitsPerSample / 8)

        var data = Data(capacity: Int(44 + pcmDataSize))
        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendLE(&data, riffChunkSize)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendLE(&data, UInt32(16))                       // Subchunk1Size
        appendLE(&data, UInt16(1))                        // AudioFormat = PCM
        appendLE(&data, numChannels)
        appendLE(&data, sampleRate)
        appendLE(&data, byteRate)
        appendLE(&data, blockAlign)
        appendLE(&data, bitsPerSample)
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendLE(&data, pcmDataSize)
        data.append(Data(count: Int(pcmDataSize)))        // 全 0 静音采样
        return data
    }

    private static func appendLE(_ data: inout Data, _ value: UInt32) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func appendLE(_ data: inout Data, _ value: UInt16) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }
}
