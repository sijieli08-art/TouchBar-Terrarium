import Foundation
import Network
import AppKit

public enum NetworkConnectionState: String, Sendable {
    case online = "网络通畅"
    case degraded = "有点卡 / 连不上外网"
    case offline = "已经断网"
    case checking = "正在检测"
}

public struct LatencySample: Identifiable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let latencyMs: Int? // nil means probe failed

    public init(id: UUID = UUID(), timestamp: Date = Date(), latencyMs: Int?) {
        self.id = id
        self.timestamp = timestamp
        self.latencyMs = latencyMs
    }
}

public struct NetworkProbePreset: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let url: String

    public static let presets: [NetworkProbePreset] = [
        NetworkProbePreset(id: "apple", name: "苹果官方（推荐）", url: "https://captive.apple.com/hotspot-detect.html"),
        NetworkProbePreset(id: "baidu", name: "百度", url: "https://www.baidu.com"),
        NetworkProbePreset(id: "cloudflare", name: "Cloudflare", url: "https://cp.cloudflare.com/generate_204")
    ]
}

public enum ExternalSiteState: Equatable, Sendable {
    case checking
    case reachable(latencyMs: Int)
    case unreachable

    public var isReachable: Bool {
        if case .reachable = self { return true }
        return false
    }

    public var plainLabel: String {
        switch self {
        case .checking:
            return "检测中"
        case .reachable(let ms):
            if ms < 500 { return "很顺畅" }
            if ms < 1400 { return "已连通" }
            return "通但偏慢"
        case .unreachable:
            return "连不上"
        }
    }
}

public struct ExternalSiteCheck: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let url: String
    public let httpMethod: String
    public var state: ExternalSiteState

    public init(id: String, name: String, url: String, httpMethod: String = "HEAD", state: ExternalSiteState = .checking) {
        self.id = id
        self.name = name
        self.url = url
        self.httpMethod = httpMethod
        self.state = state
    }

    public static let defaultSites: [ExternalSiteCheck] = [
        ExternalSiteCheck(id: "github", name: "GitHub", url: "https://github.com", httpMethod: "HEAD"),
        ExternalSiteCheck(id: "youtube", name: "YouTube", url: "https://www.youtube.com/generate_204", httpMethod: "GET")
    ]
}

public enum GlobalReachabilitySummary: Equatable, Sendable {
    case checking
    case allReachable
    case partialReachable
    case allUnreachable

    public var pillLabel: String {
        switch self {
        case .checking: return "检测中"
        case .allReachable: return "外网通畅"
        case .partialReachable: return "部分不通"
        case .allUnreachable: return "外网连不上"
        }
    }

    public static func evaluate(sites: [ExternalSiteCheck]) -> GlobalReachabilitySummary {
        guard !sites.isEmpty else { return .checking }
        if sites.allSatisfy({ $0.state == .checking }) {
            return .checking
        }
        let reachableCount = sites.filter { $0.state.isReachable }.count
        if reachableCount == sites.count {
            return .allReachable
        }
        if reachableCount == 0 {
            return .allUnreachable
        }
        return .partialReachable
    }
}

@MainActor
public final class NetworkGuardModule: ObservableObject, KeepRunModule {
    public let moduleID = "network_guard"
    public let displayName = "网络"
    public let symbolName = "wifi"

    @Published public private(set) var connectionState: NetworkConnectionState = .checking
    @Published public private(set) var interfaceDescription: String = "检测中…"
    @Published public private(set) var isPathSatisfied: Bool = true
    @Published public private(set) var lastLatencyMs: Int?
    @Published public private(set) var lastProbeAt: Date?
    @Published public private(set) var latencyHistory: [LatencySample] = []
    @Published public private(set) var dropCount: Int = 0
    @Published public private(set) var isProbing: Bool = false
    @Published public private(set) var lastError: String?

    @Published public private(set) var externalSites: [ExternalSiteCheck] = ExternalSiteCheck.defaultSites
    @Published public private(set) var isCheckingExternal: Bool = false

    public var globalReachability: GlobalReachabilitySummary {
        GlobalReachabilitySummary.evaluate(sites: externalSites)
    }

    public var globalPlainDescription: String {
        guard settingsStore.settings.checkExternalSitesEnabled else {
            return "外网检测已关闭，打开下方开关就能看 GitHub、YouTube 通不通。"
        }
        switch globalReachability {
        case .checking:
            return "正在测 GitHub 和 YouTube 能不能连上…"
        case .allReachable:
            return "GitHub 和 YouTube 都能正常访问，外网通畅。"
        case .partialReachable:
            let okNames = externalSites.filter { $0.state.isReachable }.map(\.name).joined(separator: "、")
            let badNames = externalSites.filter { !$0.state.isReachable && $0.state != .checking }.map(\.name).joined(separator: "、")
            if !okNames.isEmpty && !badNames.isEmpty {
                return "\(okNames) 能连上，但 \(badNames) 连不上，可能是节点线路波动。"
            }
            return "部分海外网站暂时连不上，可以点右上角再测一下。"
        case .allUnreachable:
            return "GitHub 和 YouTube 都连不上，可能代理没开或节点断开了。"
        }
    }

    public var isEnabled: Bool { settingsStore.settings.networkMonitorEnabled }

    public var statusSummary: String {
        switch connectionState {
        case .online:
            if settingsStore.settings.checkExternalSitesEnabled {
                switch globalReachability {
                case .allReachable:
                    return "外网通"
                case .partialReachable:
                    return "外网不稳"
                case .allUnreachable:
                    return "仅国内"
                case .checking:
                    break
                }
            }
            if let ms = lastLatencyMs, ms >= 350 {
                return "网较慢"
            }
            return "网正常"
        case .degraded:
            return "连不上网"
        case .offline:
            return "已断网"
        case .checking:
            return "测网中"
        }
    }

    public var speedPlainDescription: String {
        guard connectionState == .online else { return connectionState.rawValue }
        guard let ms = lastLatencyMs else { return "网络通畅" }
        if ms < 120 { return "反应很快" }
        if ms < 350 { return "反应正常" }
        return "稍微有点慢"
    }

    public var statusLevel: ModuleStatusLevel {
        switch connectionState {
        case .online:
            if settingsStore.settings.checkExternalSitesEnabled && globalReachability == .partialReachable {
                return .warning
            }
            return .active
        case .degraded: return .warning
        case .offline: return .error
        case .checking: return .idle
        }
    }

    private let settingsStore: SettingsStore
    private let activityLog: ActivityLog
    private let notifications: NotificationService

    private var pathMonitor: NWPathMonitor?
    private let monitorQueue = DispatchQueue(label: "com.keeprun.network.monitor", qos: .utility)
    private var heartbeatTimer: Timer?
    private var wasOfflineNotified: Bool = false
    private var consecutiveFailures: Int = 0
    private var previousGlobalReachability: GlobalReachabilitySummary = .checking
    private let probeSession: URLSession

    public init(
        settingsStore: SettingsStore,
        activityLog: ActivityLog,
        notifications: NotificationService
    ) {
        self.settingsStore = settingsStore
        self.activityLog = activityLog
        self.notifications = notifications

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5.0
        config.timeoutIntervalForResource = 6.0
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.waitsForConnectivity = false
        self.probeSession = URLSession(configuration: config)
    }

    public func startMonitoring() {
        startPathMonitor()
        rescheduleHeartbeat()
        Task {
            await probeNow(manual: false)
        }
    }

    public func shutdown() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
        pathMonitor?.cancel()
        pathMonitor = nil
        probeSession.invalidateAndCancel()
    }

    public func rescheduleHeartbeat() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil

        let cfg = settingsStore.settings
        guard cfg.networkMonitorEnabled && cfg.networkHeartbeatEnabled else { return }

        let interval = TimeInterval(max(10, cfg.networkHeartbeatIntervalSeconds))
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.probeNow(manual: false)
            }
        }
    }

    public func probeNow(manual: Bool = true) async {
        guard !isProbing else { return }
        guard settingsStore.settings.networkMonitorEnabled || manual else { return }

        isProbing = true
        defer { isProbing = false }

        let rawURL = settingsStore.settings.networkProbeURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let urlString = rawURL.isEmpty ? "https://captive.apple.com/hotspot-detect.html" : rawURL
        guard let url = URL(string: urlString) else {
            lastError = "测试网址格式不对"
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 5.0

        let start = CFAbsoluteTimeGetCurrent()
        do {
            let (_, response) = try await probeSession.data(for: request)
            let elapsedMs = max(1, Int(((CFAbsoluteTimeGetCurrent() - start) * 1000.0).rounded()))
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 200

            if (200..<500).contains(statusCode) {
                handleProbeSuccess(latencyMs: elapsedMs, manual: manual)
            } else {
                handleProbeFailure(errorMessage: "网站响应异常", manual: manual)
            }
        } catch {
            handleProbeFailure(errorMessage: error.localizedDescription, manual: manual)
        }

        if settingsStore.settings.checkExternalSitesEnabled {
            await probeExternalSites(manual: manual)
        }
    }

    /// Probes GitHub and YouTube in parallel using macOS system proxy/VPN routing.
    public func probeExternalSites(manual: Bool = true) async {
        guard !isCheckingExternal else { return }
        isCheckingExternal = true
        defer { isCheckingExternal = false }

        if !isPathSatisfied {
            externalSites = externalSites.map { site in
                var copy = site
                copy.state = .unreachable
                return copy
            }
            return
        }

        if manual {
            externalSites = externalSites.map { site in
                var copy = site
                copy.state = .checking
                return copy
            }
        }

        let session = probeSession
        let sitesToCheck = externalSites

        let updatedSites: [ExternalSiteCheck] = await withTaskGroup(of: (Int, ExternalSiteCheck).self) { group in
            for (idx, site) in sitesToCheck.enumerated() {
                group.addTask {
                    let resultState = await Self.probeSingleSite(site, session: session)
                    var updated = site
                    updated.state = resultState
                    return (idx, updated)
                }
            }

            var ordered = sitesToCheck
            for await (idx, site) in group {
                ordered[idx] = site
            }
            return ordered
        }

        externalSites = updatedSites

        let currentSummary = GlobalReachabilitySummary.evaluate(sites: updatedSites)
        if previousGlobalReachability != .checking && previousGlobalReachability != currentSummary {
            switch currentSummary {
            case .allReachable:
                activityLog.record(.network, "外网已恢复通畅（GitHub、YouTube 均可访问）", severity: .success)
            case .allUnreachable:
                activityLog.record(.network, "外网连不上了（GitHub、YouTube 均无法访问，可能代理已断开）", severity: .warning)
            case .partialReachable:
                activityLog.record(.network, "外网部分不通（GitHub / YouTube 线路有波动）", severity: .warning)
            case .checking:
                break
            }
        }
        if currentSummary != .checking {
            previousGlobalReachability = currentSummary
        }
    }

    private nonisolated static func probeSingleSite(_ site: ExternalSiteCheck, session: URLSession) async -> ExternalSiteState {
        guard let url = URL(string: site.url) else { return .unreachable }
        var req = URLRequest(url: url)
        req.httpMethod = site.httpMethod
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        req.timeoutInterval = 5.0

        let start = CFAbsoluteTimeGetCurrent()
        do {
            let (_, response) = try await session.data(for: req)
            let elapsedMs = max(1, Int(((CFAbsoluteTimeGetCurrent() - start) * 1000.0).rounded()))
            if let http = response as? HTTPURLResponse, (200..<400).contains(http.statusCode) {
                return .reachable(latencyMs: elapsedMs)
            }
            return .unreachable
        } catch {
            return .unreachable
        }
    }

    public func resetDropCounter() {
        dropCount = 0
    }

    // MARK: - Private Path & Probe Handling

    private func startPathMonitor() {
        pathMonitor?.cancel()
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let satisfied = (path.status == .satisfied)
            let desc = Self.describePath(path)
            Task { @MainActor [weak self] in
                self?.handlePathUpdate(satisfied: satisfied, description: desc)
            }
        }
        monitor.start(queue: monitorQueue)
        pathMonitor = monitor
    }

    private func handlePathUpdate(satisfied: Bool, description: String) {
        let previouslySatisfied = isPathSatisfied
        isPathSatisfied = satisfied
        interfaceDescription = description

        if !satisfied {
            connectionState = .offline
            lastLatencyMs = nil
            lastError = "网络已断开"
            externalSites = externalSites.map { site in
                var copy = site
                copy.state = .unreachable
                return copy
            }
            if previouslySatisfied {
                recordNetworkDrop(reason: "本地网络连接已断开")
            }
        } else if !previouslySatisfied {
            activityLog.record(.network, "网络接口已恢复：\(description)", severity: .info)
            Task {
                await probeNow(manual: false)
            }
        }
    }

    private func handleProbeSuccess(latencyMs: Int, manual: Bool) {
        let wasPreviouslyDown = (connectionState == .offline || connectionState == .degraded)
        lastLatencyMs = latencyMs
        lastProbeAt = Date()
        lastError = nil
        consecutiveFailures = 0
        connectionState = .online
        appendSample(LatencySample(latencyMs: latencyMs))

        if wasPreviouslyDown && wasOfflineNotified {
            wasOfflineNotified = false
            activityLog.record(.network, "外网连接已恢复（延迟 \(latencyMs) ms，\(interfaceDescription)）", severity: .success)
            if settingsStore.settings.notifyOnNetworkRecover {
                notifications.notify(
                    title: "KeepRun 网络已恢复",
                    body: "\(interfaceDescription) 已恢复外网连通（\(latencyMs) ms）",
                    playSound: false
                )
            }
        } else if manual {
            activityLog.record(.network, "手动网络检测正常：\(latencyMs) ms（\(interfaceDescription)）", severity: .info)
        }
    }

    private func handleProbeFailure(errorMessage: String, manual: Bool) {
        lastProbeAt = Date()
        lastLatencyMs = nil
        lastError = errorMessage
        consecutiveFailures += 1
        appendSample(LatencySample(latencyMs: nil))

        if !isPathSatisfied {
            connectionState = .offline
        } else {
            connectionState = .degraded
        }

        // Notify once after 2 consecutive probe failures (or immediately if interface is down / manual test).
        if !isPathSatisfied || consecutiveFailures >= 2 {
            if !wasOfflineNotified {
                recordNetworkDrop(reason: isPathSatisfied ? "外网心跳超时（\(errorMessage)）" : "网络接口已断开")
            }
        } else if manual {
            activityLog.record(.network, "手动网络检测失败：\(errorMessage)", severity: .warning)
        }
    }

    private func recordNetworkDrop(reason: String) {
        dropCount += 1
        wasOfflineNotified = true
        activityLog.record(.network, "网络异常：\(reason)", severity: .error)

        let cfg = settingsStore.settings
        if cfg.notifyOnNetworkDrop {
            notifications.notify(
                title: "KeepRun 断网提醒",
                body: "\(reason)，请检查正在运行的任务",
                playSound: cfg.enableSounds && cfg.playSoundOnNetworkDrop,
                soundName: NSSound.Name("Basso")
            )
        }
    }

    private func appendSample(_ sample: LatencySample) {
        latencyHistory.append(sample)
        if latencyHistory.count > 24 {
            latencyHistory.removeFirst(latencyHistory.count - 24)
        }
    }

    private nonisolated static func describePath(_ path: NWPath) -> String {
        guard path.status == .satisfied else {
            return "未连接网络"
        }
        if path.usesInterfaceType(.wiredEthernet) {
            return "有线网线连接"
        }
        if path.usesInterfaceType(.wifi) {
            return "Wi-Fi 连接中"
        }
        if path.usesInterfaceType(.cellular) {
            return "手机热点连接"
        }
        return "网络已连接"
    }
}
