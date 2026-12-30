import Foundation
import IOKit.ps

public enum PowerSourceKind: String, Sendable {
    case acPower = "电源供电"
    case battery = "电池供电"
    case unknown = "未知电源"
}

public enum ThermalLevel: Int, Comparable, Sendable {
    case nominal = 0
    case fair = 1
    case serious = 2
    case critical = 3

    public static func < (lhs: ThermalLevel, rhs: ThermalLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public init(from state: ProcessInfo.ThermalState) {
        switch state {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        @unknown default: self = .nominal
        }
    }

    public var displayLabel: String {
        switch self {
        case .nominal: return "温度正常"
        case .fair: return "微微发热"
        case .serious: return "机身较热"
        case .critical: return "严重发烫"
        }
    }

    public var shortLabel: String {
        switch self {
        case .nominal: return "正常"
        case .fair: return "微热"
        case .serious: return "较热"
        case .critical: return "发烫"
        }
    }
}

public struct BatterySnapshot: Equatable, Sendable {
    public let hasBattery: Bool
    public let percentage: Int
    public let source: PowerSourceKind
    public let isCharging: Bool
    public let isFullyCharged: Bool
    public let timeRemainingMinutes: Int?

    public init(
        hasBattery: Bool,
        percentage: Int,
        source: PowerSourceKind,
        isCharging: Bool,
        isFullyCharged: Bool,
        timeRemainingMinutes: Int?
    ) {
        self.hasBattery = hasBattery
        self.percentage = percentage
        self.source = source
        self.isCharging = isCharging
        self.isFullyCharged = isFullyCharged
        self.timeRemainingMinutes = timeRemainingMinutes
    }

    public static let unknown = BatterySnapshot(
        hasBattery: false,
        percentage: 100,
        source: .acPower,
        isCharging: false,
        isFullyCharged: true,
        timeRemainingMinutes: nil
    )

    public var isOnBattery: Bool {
        hasBattery && source == .battery
    }

    public var statusLabel: String {
        if !hasBattery { return "插电运行中" }
        if source == .acPower {
            if isFullyCharged { return "已充满 · 插电中" }
            if isCharging { return "正在充电 · \(percentage)%" }
            return "插电中 · \(percentage)%"
        }
        if let mins = timeRemainingMinutes, mins > 0 {
            let h = mins / 60
            let m = mins % 60
            let eta = h > 0 ? "约剩 \(h) 小时 \(m) 分" : "约剩 \(m) 分钟"
            return "用电池中 · \(percentage)%（\(eta)）"
        }
        return "用电池中 · \(percentage)%"
    }
}

@MainActor
public final class PowerGuardModule: ObservableObject, KeepRunModule {
    public let moduleID = "power_guard"
    public let displayName = "电源"
    public let symbolName = "battery.75percent"

    @Published public private(set) var snapshot: BatterySnapshot = .unknown
    @Published public private(set) var thermalLevel: ThermalLevel = .nominal
    @Published public private(set) var lastProtectionTriggeredAt: Date?

    public var onLowBatteryCutoff: ((Int, Int) -> Void)?
    public var onUnpluggedCutoff: (() -> Void)?
    public var onBatteryDisableClamshell: (() -> Void)?
    public var onThermalCutoff: ((ThermalLevel) -> Void)?

    public var isEnabled: Bool {
        settingsStore.settings.lowBatteryProtectionEnabled
            || settingsStore.settings.stopWhenUnplugged
            || settingsStore.settings.thermalProtectionEnabled
    }

    public var statusSummary: String {
        if thermalLevel >= .critical {
            return "过热 \(snapshot.percentage)%"
        }
        if !snapshot.hasBattery {
            return thermalLevel >= .serious ? "较热 AC" : "AC 供电"
        }
        return "\(snapshot.percentage)% \(snapshot.source == .acPower ? "插电" : "电池")"
    }

    public var statusLevel: ModuleStatusLevel {
        if thermalLevel == .critical {
            return .error
        }
        if thermalLevel == .serious {
            return .warning
        }
        if snapshot.isOnBattery && snapshot.percentage <= settingsStore.settings.lowBatteryThreshold {
            return .warning
        }
        return snapshot.source == .acPower ? .active : .idle
    }

    private let settingsStore: SettingsStore
    private let activityLog: ActivityLog
    private var pollTimer: Timer?
    private var thermalObserver: NSObjectProtocol?
    private var previousSource: PowerSourceKind = .unknown
    private var previousThermalLevel: ThermalLevel = .nominal
    private var lowBatteryAlreadyTriggered: Bool = false
    private var thermalCutoffAlreadyTriggered: Bool = false
    private var seriousThermalSince: Date?

    /// Sustained duration required before `.serious` thermal state triggers a cutoff (avoids false positives on short spikes).
    public static let seriousThermalGraceSeconds: TimeInterval = 30.0

    public init(settingsStore: SettingsStore, activityLog: ActivityLog) {
        self.settingsStore = settingsStore
        self.activityLog = activityLog
    }

    public func startMonitoring() {
        refreshNow()
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNow()
            }
        }

        if let existing = thermalObserver {
            NotificationCenter.default.removeObserver(existing)
        }
        thermalObserver = NotificationCenter.default.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshThermalNow()
            }
        }
    }

    public func shutdown() {
        pollTimer?.invalidate()
        pollTimer = nil
        if let obs = thermalObserver {
            NotificationCenter.default.removeObserver(obs)
            thermalObserver = nil
        }
    }

    public func refreshNow() {
        let next = Self.readCurrentBatterySnapshot()
        evaluateTransition(from: snapshot, to: next)
        snapshot = next
        refreshThermalNow()
    }

    public func refreshThermalNow() {
        let current = ThermalLevel(from: ProcessInfo.processInfo.thermalState)
        evaluateThermalState(current, now: Date())
        thermalLevel = current
    }

    /// Exposed for unit testing thermal cutoff transitions.
    public func evaluateThermalState(_ current: ThermalLevel, now: Date = Date()) {
        if current != previousThermalLevel {
            if current >= .serious {
                activityLog.record(
                    .power,
                    "检测到系统热压力升高：\(current.displayLabel)",
                    severity: current == .critical ? .error : .warning
                )
            } else if previousThermalLevel >= .serious && current <= .fair {
                activityLog.record(.power, "机身温度已回落至\(current.displayLabel)", severity: .info)
            }
            previousThermalLevel = current
        }

        // Cool-down resets latch and timer
        if current <= .fair {
            seriousThermalSince = nil
            thermalCutoffAlreadyTriggered = false
            return
        }

        let cfg = settingsStore.settings
        guard cfg.thermalProtectionEnabled else {
            seriousThermalSince = nil
            return
        }

        // `.critical` triggers immediately (e.g. closed laptop overheating in a bag)
        if current == .critical {
            if !thermalCutoffAlreadyTriggered {
                thermalCutoffAlreadyTriggered = true
                lastProtectionTriggeredAt = now
                activityLog.record(
                    .power,
                    "检测到机身严重发烫，立刻触发过热保护",
                    severity: .error
                )
                onThermalCutoff?(.critical)
            }
            return
        }

        // `.serious` triggers only when user selected conservative ("serious") mode AND it persists for >= 30s
        if current == .serious && cfg.thermalProtectionThreshold == "serious" {
            if seriousThermalSince == nil {
                seriousThermalSince = now
            }
            if let since = seriousThermalSince,
               now.timeIntervalSince(since) >= Self.seriousThermalGraceSeconds,
               !thermalCutoffAlreadyTriggered {
                thermalCutoffAlreadyTriggered = true
                lastProtectionTriggeredAt = now
                activityLog.record(
                    .power,
                    "机身持续较热超过半分钟，自动触发过热保护",
                    severity: .warning
                )
                onThermalCutoff?(.serious)
            }
        } else {
            seriousThermalSince = nil
        }
    }

    /// Exposed for unit testing battery cutoff transitions.
    public func evaluateTransition(from old: BatterySnapshot, to current: BatterySnapshot) {
        let cfg = settingsStore.settings

        // Log AC <-> Battery changes once we have an initial reading.
        if previousSource != .unknown && previousSource != current.source {
            if current.source == .battery {
                activityLog.record(.power, "已切换为电池供电（当前电量 \(current.percentage)%）", severity: .warning)
                if cfg.stopWhenUnplugged {
                    lastProtectionTriggeredAt = Date()
                    onUnpluggedCutoff?()
                }
                if cfg.disableClamshellOnBattery {
                    onBatteryDisableClamshell?()
                }
            } else if current.source == .acPower {
                activityLog.record(.power, "已接通外接电源（当前电量 \(current.percentage)%）", severity: .success)
                lowBatteryAlreadyTriggered = false
            }
        }
        previousSource = current.source

        // Low-battery protection
        if current.isOnBattery && cfg.lowBatteryProtectionEnabled {
            if current.percentage <= cfg.lowBatteryThreshold {
                if !lowBatteryAlreadyTriggered {
                    lowBatteryAlreadyTriggered = true
                    lastProtectionTriggeredAt = Date()
                    activityLog.record(
                        .power,
                        "电量低至 \(current.percentage)%（阈值 \(cfg.lowBatteryThreshold)%），触发低电量保护",
                        severity: .warning
                    )
                    onLowBatteryCutoff?(current.percentage, cfg.lowBatteryThreshold)
                }
            } else if current.percentage >= cfg.lowBatteryThreshold + 3 {
                lowBatteryAlreadyTriggered = false
            }
        } else {
            lowBatteryAlreadyTriggered = false
        }
    }

    public static func readCurrentBatterySnapshot() -> BatterySnapshot {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef],
              !sources.isEmpty else {
            return .unknown
        }

        for source in sources {
            guard let desc = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let isPresent = (desc[kIOPSIsPresentKey as String] as? Bool) ?? true
            guard isPresent else { continue }

            let currentCap = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 100
            let maxCap = max(1, desc[kIOPSMaxCapacityKey as String] as? Int ?? 100)
            let pct = min(100, max(0, Int((Double(currentCap) / Double(maxCap) * 100.0).rounded())))

            let stateStr = desc[kIOPSPowerSourceStateKey as String] as? String ?? ""
            let powerSource: PowerSourceKind
            if stateStr == (kIOPSACPowerValue as String) {
                powerSource = .acPower
            } else if stateStr == (kIOPSBatteryPowerValue as String) {
                powerSource = .battery
            } else {
                powerSource = .unknown
            }

            let isCharging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false
            let isCharged = (desc[kIOPSIsChargedKey as String] as? Bool) ?? false

            var eta: Int?
            if powerSource == .battery,
               let timeToEmpty = desc[kIOPSTimeToEmptyKey as String] as? Int,
               timeToEmpty > 0 {
                eta = timeToEmpty
            } else if isCharging,
                      let timeToFull = desc[kIOPSTimeToFullChargeKey as String] as? Int,
                      timeToFull > 0 {
                eta = timeToFull
            }

            return BatterySnapshot(
                hasBattery: true,
                percentage: pct,
                source: powerSource,
                isCharging: isCharging,
                isFullyCharged: isCharged,
                timeRemainingMinutes: eta
            )
        }

        return .unknown
    }
}
