import Foundation

public struct KeepRunSettings: Codable, Equatable, Sendable {
    // Sleep Guard
    public var preventSystemSleep: Bool = true
    public var preventDisplaySleep: Bool = false
    public var preventDiskSleep: Bool = true
    public var keepTouchBarAwake: Bool = true
    public var defaultDurationMinutes: Int = 0 // 0 = indefinite
    public var customDurationMinutes: Int = 90

    // Network Guard
    public var networkMonitorEnabled: Bool = true
    public var networkHeartbeatEnabled: Bool = true
    public var checkExternalSitesEnabled: Bool = true
    public var networkHeartbeatIntervalSeconds: Int = 30
    public var networkProbeURL: String = "https://captive.apple.com/hotspot-detect.html"
    public var notifyOnNetworkDrop: Bool = true
    public var notifyOnNetworkRecover: Bool = true
    public var playSoundOnNetworkDrop: Bool = true

    // Power & Thermal Guard
    public var lowBatteryProtectionEnabled: Bool = true
    public var lowBatteryThreshold: Int = 20
    public var stopWhenUnplugged: Bool = false
    public var disableClamshellOnBattery: Bool = false
    public var thermalProtectionEnabled: Bool = true
    public var thermalProtectionThreshold: String = "critical" // "critical" or "serious"

    // Process Guard
    public var autoStartSleepGuardOnBind: Bool = true
    public var autoStopSleepGuardOnProcessesFinish: Bool = true
    public var notifyOnProcessFinish: Bool = true
    public var playSoundOnProcessFinish: Bool = true

    // UI & Behavior
    public var performanceMonitorEnabled: Bool = true
    public var showStatusTextInMenuBar: Bool = true
    public var enableSounds: Bool = true

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = KeepRunSettings()
        preventSystemSleep = try c.decodeIfPresent(Bool.self, forKey: .preventSystemSleep) ?? d.preventSystemSleep
        preventDisplaySleep = try c.decodeIfPresent(Bool.self, forKey: .preventDisplaySleep) ?? d.preventDisplaySleep
        preventDiskSleep = try c.decodeIfPresent(Bool.self, forKey: .preventDiskSleep) ?? d.preventDiskSleep
        keepTouchBarAwake = try c.decodeIfPresent(Bool.self, forKey: .keepTouchBarAwake) ?? d.keepTouchBarAwake
        defaultDurationMinutes = try c.decodeIfPresent(Int.self, forKey: .defaultDurationMinutes) ?? d.defaultDurationMinutes
        customDurationMinutes = try c.decodeIfPresent(Int.self, forKey: .customDurationMinutes) ?? d.customDurationMinutes
        networkMonitorEnabled = try c.decodeIfPresent(Bool.self, forKey: .networkMonitorEnabled) ?? d.networkMonitorEnabled
        networkHeartbeatEnabled = try c.decodeIfPresent(Bool.self, forKey: .networkHeartbeatEnabled) ?? d.networkHeartbeatEnabled
        checkExternalSitesEnabled = try c.decodeIfPresent(Bool.self, forKey: .checkExternalSitesEnabled) ?? d.checkExternalSitesEnabled
        networkHeartbeatIntervalSeconds = try c.decodeIfPresent(Int.self, forKey: .networkHeartbeatIntervalSeconds) ?? d.networkHeartbeatIntervalSeconds
        networkProbeURL = try c.decodeIfPresent(String.self, forKey: .networkProbeURL) ?? d.networkProbeURL
        notifyOnNetworkDrop = try c.decodeIfPresent(Bool.self, forKey: .notifyOnNetworkDrop) ?? d.notifyOnNetworkDrop
        notifyOnNetworkRecover = try c.decodeIfPresent(Bool.self, forKey: .notifyOnNetworkRecover) ?? d.notifyOnNetworkRecover
        playSoundOnNetworkDrop = try c.decodeIfPresent(Bool.self, forKey: .playSoundOnNetworkDrop) ?? d.playSoundOnNetworkDrop
        lowBatteryProtectionEnabled = try c.decodeIfPresent(Bool.self, forKey: .lowBatteryProtectionEnabled) ?? d.lowBatteryProtectionEnabled
        lowBatteryThreshold = try c.decodeIfPresent(Int.self, forKey: .lowBatteryThreshold) ?? d.lowBatteryThreshold
        stopWhenUnplugged = try c.decodeIfPresent(Bool.self, forKey: .stopWhenUnplugged) ?? d.stopWhenUnplugged
        disableClamshellOnBattery = try c.decodeIfPresent(Bool.self, forKey: .disableClamshellOnBattery) ?? d.disableClamshellOnBattery
        thermalProtectionEnabled = try c.decodeIfPresent(Bool.self, forKey: .thermalProtectionEnabled) ?? d.thermalProtectionEnabled
        thermalProtectionThreshold = try c.decodeIfPresent(String.self, forKey: .thermalProtectionThreshold) ?? d.thermalProtectionThreshold
        autoStartSleepGuardOnBind = try c.decodeIfPresent(Bool.self, forKey: .autoStartSleepGuardOnBind) ?? d.autoStartSleepGuardOnBind
        autoStopSleepGuardOnProcessesFinish = try c.decodeIfPresent(Bool.self, forKey: .autoStopSleepGuardOnProcessesFinish) ?? d.autoStopSleepGuardOnProcessesFinish
        notifyOnProcessFinish = try c.decodeIfPresent(Bool.self, forKey: .notifyOnProcessFinish) ?? d.notifyOnProcessFinish
        playSoundOnProcessFinish = try c.decodeIfPresent(Bool.self, forKey: .playSoundOnProcessFinish) ?? d.playSoundOnProcessFinish
        performanceMonitorEnabled = try c.decodeIfPresent(Bool.self, forKey: .performanceMonitorEnabled) ?? d.performanceMonitorEnabled
        showStatusTextInMenuBar = try c.decodeIfPresent(Bool.self, forKey: .showStatusTextInMenuBar) ?? d.showStatusTextInMenuBar
        enableSounds = try c.decodeIfPresent(Bool.self, forKey: .enableSounds) ?? d.enableSounds
    }
}

@MainActor
public final class SettingsStore: ObservableObject {
    @Published public var settings: KeepRunSettings {
        didSet { save() }
    }

    private let defaults: UserDefaults
    private let key = "com.keeprun.settings.v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(KeepRunSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = KeepRunSettings()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: key)
        }
    }
}
