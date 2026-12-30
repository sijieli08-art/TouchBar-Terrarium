import Foundation
import Combine
import ServiceManagement

public enum ControlTab: String, CaseIterable, Identifiable {
    case sleep = "防休眠"
    case performance = "性能"
    case network = "网络"
    case process = "任务"
    case power = "电量"
    case log = "设置"

    public var id: String { rawValue }

    public var symbolName: String {
        switch self {
        case .sleep: return "bolt.shield"
        case .performance: return "gauge.with.dots.needle.67percent"
        case .network: return "wifi"
        case .process: return "checklist"
        case .power: return "battery.75percent"
        case .log: return "gearshape"
        }
    }
}

@MainActor
public final class AppState: ObservableObject {
    public let settingsStore: SettingsStore
    public let activityLog: ActivityLog
    public let notifications: NotificationService
    public let statusBridge: StatusBridge

    public let sleepGuard: SleepGuardModule
    public let performanceGuard: PerformanceGuardModule
    public let networkGuard: NetworkGuardModule
    public let powerGuard: PowerGuardModule
    public let processGuard: ProcessGuardModule

    /// Callback set by AppDelegate to open the menu bar popover on `keeprun://panel`.
    public var onRequestOpenPanel: (() -> Void)?

    /// Registry of all installed modules for extensible lifecycle management.
    public var modules: [any KeepRunModule] {
        [sleepGuard, performanceGuard, networkGuard, powerGuard, processGuard]
    }

    @Published public var selectedTab: ControlTab = .sleep
    @Published public var launchAtLoginEnabled: Bool = false
    @Published public var launchAtLoginError: String?

    // View-level persistent UI draft/filter state (preserved across tab switches)
    @Published public var customMinutesDraft: String = "90"
    @Published public var customProbeURLDraft: String = ""
    @Published public var processSearchQuery: String = ""
    @Published public var processOnlyCommonTasks: Bool = true
    @Published public var activityLogFilter: ActivityCategory? = nil

    private var cancellables: Set<AnyCancellable> = []

    public init(pmsetExecutor: any PMSetExecutor = SystemPMSetExecutor()) {
        let store = SettingsStore()
        let log = ActivityLog()
        let notif = NotificationService()

        self.settingsStore = store
        self.activityLog = log
        self.notifications = notif
        self.statusBridge = StatusBridge()

        self.sleepGuard = SleepGuardModule(
            settingsStore: store,
            activityLog: log,
            notifications: notif,
            pmsetExecutor: pmsetExecutor
        )
        self.performanceGuard = PerformanceGuardModule(settingsStore: store)
        self.networkGuard = NetworkGuardModule(settingsStore: store, activityLog: log, notifications: notif)
        self.powerGuard = PowerGuardModule(settingsStore: store, activityLog: log)
        self.processGuard = ProcessGuardModule(settingsStore: store, activityLog: log, notifications: notif)

        self.customMinutesDraft = "\(store.settings.customDurationMinutes)"
        self.customProbeURLDraft = store.settings.networkProbeURL

        wireModuleInteractions()
        forwardChildChanges()
        refreshLaunchAtLoginStatus()
    }

    public func start() {
        notifications.requestAuthorizationIfNeeded()
        activityLog.record(.system, "KeepRun 已启动", severity: .info)
        for module in modules {
            module.startMonitoring()
        }
        publishStatusSnapshot()
    }

    public func shutdown() {
        for module in modules {
            module.shutdown()
        }
        statusBridge.writeStoppedSnapshot()
    }

    // MARK: - URL Scheme Automation (`keeprun://...`)

    /// Handles external triggers from Touch Bar (MTMR / BTT), Shortcuts, or CLI:
    /// - `keeprun://toggle`
    /// - `keeprun://start` / `keeprun://stop`
    /// - `keeprun://timer/<minutes>` (0 = indefinite)
    /// - `keeprun://clamshell/toggle` | `on` | `off` (maps to unified forced sleep guard)
    /// - `keeprun://panel`
    @discardableResult
    public func handleURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "keeprun" else { return false }
        let host = (url.host ?? "").lowercased()
        let pathParts = url.pathComponents.filter { $0 != "/" }.map { $0.lowercased() }

        switch host {
        case "toggle":
            Task {
                await sleepGuard.toggle(reason: "Touch Bar / 快捷触发")
                publishStatusSnapshot()
            }
        case "start":
            Task {
                if !sleepGuard.isActive {
                    await sleepGuard.start(reason: "Touch Bar / 快捷触发")
                }
                publishStatusSnapshot()
            }
        case "stop":
            Task {
                await sleepGuard.stop(reason: "Touch Bar / 快捷触发")
                publishStatusSnapshot()
            }
        case "timer":
            if let first = pathParts.first, let mins = Int(first) {
                let preset: SleepDurationPreset = mins <= 0 ? .indefinite : .minutes(mins)
                sleepGuard.applyDuration(preset)
                Task {
                    if !sleepGuard.isActive {
                        await sleepGuard.start(duration: preset, reason: "Touch Bar 快捷定时")
                    }
                    publishStatusSnapshot()
                }
            }
        case "clamshell":
            let sub = pathParts.first ?? "toggle"
            Task {
                switch sub {
                case "on":
                    await sleepGuard.start(reason: "Touch Bar 开启")
                case "off":
                    await sleepGuard.stop(reason: "Touch Bar 关闭")
                default:
                    await sleepGuard.toggle(reason: "Touch Bar 切换")
                }
                publishStatusSnapshot()
            }
        case "panel", "open":
            onRequestOpenPanel?()
        default:
            return false
        }

        return true
    }

    public func makeStatusSnapshot() -> KeepRunStatusSnapshot {
        let remText = sleepGuard.remainingSeconds.map { SleepGuardModule.formatCompactDuration($0) }
        let elapsedText = sleepGuard.isActive ? SleepGuardModule.formatCompactDuration(sleepGuard.elapsedSeconds) : nil

        let netCode: String
        switch networkGuard.connectionState {
        case .online: netCode = "online"
        case .degraded: netCode = "degraded"
        case .offline: netCode = "offline"
        case .checking: netCode = "checking"
        }

        let label: String
        let mood: String
        if sleepGuard.isActive && networkGuard.connectionState == .offline {
            label = "⚠️ 断网"
            mood = "alert"
        } else if sleepGuard.isActive {
            if let remText {
                label = "🔒 \(remText)"
            } else if !processGuard.boundProcesses.isEmpty {
                label = "🔒 \(processGuard.boundProcesses.count)任务"
            } else {
                label = "🔒 防休眠"
            }
            mood = "clamshell"
        } else {
            label = "🌙 待机"
            mood = powerGuard.snapshot.isOnBattery && powerGuard.snapshot.percentage <= settingsStore.settings.lowBatteryThreshold
                ? "low_battery" : "idle"
        }

        return KeepRunStatusSnapshot(
            running: true,
            updatedAt: Date().timeIntervalSince1970,
            sleepActive: sleepGuard.isActive,
            clamshellActive: sleepGuard.isActive,
            remainingText: remText,
            elapsedText: elapsedText,
            networkState: netCode,
            latencyMs: networkGuard.lastLatencyMs,
            batteryPercent: powerGuard.snapshot.percentage,
            isAC: powerGuard.snapshot.source == .acPower,
            boundProcessCount: processGuard.boundProcesses.count,
            touchBarLabel: label,
            agentMood: mood
        )
    }

    public func publishStatusSnapshot() {
        statusBridge.write(snapshot: makeStatusSnapshot())
    }

    // MARK: - Launch at Login (SMAppService)

    public func refreshLaunchAtLoginStatus() {
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            launchAtLoginEnabled = false
            return
        }
        launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            launchAtLoginError = "请从 KeepRun.app 启动以设置开机自启"
            return
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
                activityLog.record(.system, "已开启开机自启", severity: .success)
            } else {
                try SMAppService.mainApp.unregister()
                activityLog.record(.system, "已关闭开机自启", severity: .info)
            }
            refreshLaunchAtLoginStatus()
        } catch {
            launchAtLoginError = error.localizedDescription
            activityLog.record(.system, "设置开机自启失败：\(error.localizedDescription)", severity: .error)
            refreshLaunchAtLoginStatus()
        }
    }

    // MARK: - Menu Bar Summary Presentation

    public var menuBarSymbolName: String {
        if networkGuard.connectionState == .offline && sleepGuard.isActive {
            return "wifi.exclamationmark"
        }
        if sleepGuard.isActive {
            return "laptopcomputer.and.arrow.down"
        }
        if sleepGuard.hasOrphanedSystemSleepDisable {
            return "exclamationmark.shield.fill"
        }
        return "moon.zzz"
    }

    public var menuBarTitleText: String {
        guard settingsStore.settings.showStatusTextInMenuBar else { return "" }
        if sleepGuard.isActive {
            if let rem = sleepGuard.remainingSeconds {
                return SleepGuardModule.formatCompactDuration(rem)
            }
            if !processGuard.boundProcesses.isEmpty {
                return "\(processGuard.boundProcesses.count)任务"
            }
            return "合盖"
        }
        return ""
    }

    // MARK: - Wiring

    private func wireModuleInteractions() {
        powerGuard.onLowBatteryCutoff = { [weak self] pct, threshold in
            guard let self, self.sleepGuard.isActive else { return }
            Task {
                await self.sleepGuard.stop(
                    reason: "电量低至 \(pct)%（低于 \(threshold)% 阈值），已自动停止防休眠保护电池",
                    notify: true
                )
            }
        }

        powerGuard.onUnpluggedCutoff = { [weak self] in
            guard let self, self.sleepGuard.isActive else { return }
            Task {
                await self.sleepGuard.stop(reason: "已拔掉电源，自动停止防休眠", notify: true)
            }
        }

        powerGuard.onThermalCutoff = { [weak self] level in
            guard let self, self.sleepGuard.isActive else { return }
            Task {
                await self.sleepGuard.stop(
                    reason: "检测到机身\(level.displayLabel)，已自动关闭防休眠以保护硬件",
                    notify: true
                )
            }
        }

        processGuard.onProcessBound = { [weak self] record in
            guard let self else { return }
            if self.settingsStore.settings.autoStartSleepGuardOnBind && !self.sleepGuard.isActive {
                Task {
                    await self.sleepGuard.start(reason: "绑定进程 \(record.name)")
                }
            }
        }

        processGuard.onAllBoundProcessesFinished = { [weak self] in
            guard let self else { return }
            if self.settingsStore.settings.autoStopSleepGuardOnProcessesFinish && self.sleepGuard.isActive {
                Task {
                    await self.sleepGuard.stop(reason: "所有绑定进程已运行结束", notify: true)
                }
            }
        }
    }

    private func forwardChildChanges() {
        settingsStore.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        sleepGuard.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        performanceGuard.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        networkGuard.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        powerGuard.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        processGuard.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        activityLog.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
    }
}
