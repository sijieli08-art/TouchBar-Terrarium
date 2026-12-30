import Foundation
import Darwin

public enum MemoryPressureLevel: Int, Comparable, Sendable {
    case normal = 1
    case warning = 2
    case critical = 4

    public static func < (lhs: MemoryPressureLevel, rhs: MemoryPressureLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var label: String {
        switch self {
        case .normal: return "空间充裕"
        case .warning: return "有点紧"
        case .critical: return "快满了"
        }
    }
}

public enum BusynessLevel: Int, Comparable, Sendable {
    case idle = 0       // 很闲
    case light = 1      // 轻度运转
    case busy = 2       // 正在干活
    case heavy = 3      // 很忙 / 快拉满
    case overloaded = 4 // 过载 / 告急

    public static func < (lhs: BusynessLevel, rhs: BusynessLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var chipLabel: String {
        switch self {
        case .idle: return "空闲中"
        case .light: return "轻度忙"
        case .busy: return "干活中"
        case .heavy: return "很忙"
        case .overloaded: return "快拉满"
        }
    }

    public var symbolName: String {
        switch self {
        case .idle: return "leaf.fill"
        case .light: return "gauge.with.dots.needle.33percent"
        case .busy: return "flame"
        case .heavy: return "flame.fill"
        case .overloaded: return "exclamationmark.triangle.fill"
        }
    }

    public var statusLevel: ModuleStatusLevel {
        switch self {
        case .idle: return .active
        case .light: return .active
        case .busy: return .active
        case .heavy: return .warning
        case .overloaded: return .error
        }
    }
}

public struct TopActivityItem: Identifiable, Equatable, Sendable {
    public let pid: Int32
    public let processName: String
    public let friendlyName: String
    public let roleHint: String
    public let commandLine: String
    /// Normalized percentage of total Mac CPU capacity (0...100).
    public let normalizedCPUPercent: Double
    /// Raw `ps %cpu` (sum across cores, e.g. 240% on multi-core).
    public let rawCPUPercent: Double
    public let memoryMB: Double
    public let isSystemProcess: Bool

    public init(
        pid: Int32,
        processName: String,
        friendlyName: String,
        roleHint: String,
        commandLine: String,
        normalizedCPUPercent: Double,
        rawCPUPercent: Double,
        memoryMB: Double,
        isSystemProcess: Bool
    ) {
        self.pid = pid
        self.processName = processName
        self.friendlyName = friendlyName
        self.roleHint = roleHint
        self.commandLine = commandLine
        self.normalizedCPUPercent = normalizedCPUPercent
        self.rawCPUPercent = rawCPUPercent
        self.memoryMB = memoryMB
        self.isSystemProcess = isSystemProcess
    }

    public var id: Int32 { pid }
}

public struct PerformanceSample: Identifiable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let cpuPercent: Double

    public init(id: UUID = UUID(), timestamp: Date = Date(), cpuPercent: Double) {
        self.id = id
        self.timestamp = timestamp
        self.cpuPercent = cpuPercent
    }
}

public struct PerformanceSnapshot: Equatable, Sendable {
    public let cpuTotalPercent: Double
    public let cpuUserPercent: Double
    public let cpuSystemPercent: Double
    public let memoryUsedGB: Double
    public let memoryTotalGB: Double
    public let memoryPressure: MemoryPressureLevel
    public let downloadBytesPerSec: Double
    public let uploadBytesPerSec: Double
    public let loadAverage1m: Double
    public let coreCount: Int
    public let thermalLevel: ThermalLevel
    public let topActivities: [TopActivityItem]
    public let busyness: BusynessLevel
    public let headline: String
    public let plainExplanation: String
    public let updatedAt: Date

    public var memoryUsedRatio: Double {
        guard memoryTotalGB > 0 else { return 0 }
        return min(1.0, max(0.0, memoryUsedGB / memoryTotalGB))
    }

    public static let initial = PerformanceSnapshot(
        cpuTotalPercent: 0,
        cpuUserPercent: 0,
        cpuSystemPercent: 0,
        memoryUsedGB: 0,
        memoryTotalGB: Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0,
        memoryPressure: .normal,
        downloadBytesPerSec: 0,
        uploadBytesPerSec: 0,
        loadAverage1m: 0,
        coreCount: max(1, ProcessInfo.processInfo.activeProcessorCount),
        thermalLevel: .nominal,
        topActivities: [],
        busyness: .idle,
        headline: "正在检测电脑状态…",
        plainExplanation: "稍等 1 秒，正在采样 CPU、内存、网速和活跃程序。",
        updatedAt: Date()
    )
}

/// Pure plain-language diagnosis engine (easily unit-testable).
public enum PerformanceVerdictEngine {
    public struct Diagnosis: Equatable, Sendable {
        public let level: BusynessLevel
        public let headline: String
        public let explanation: String
    }

    public static func diagnose(
        cpuPercent: Double,
        memoryUsedGB: Double,
        memoryTotalGB: Double,
        memoryPressure: MemoryPressureLevel,
        downloadMBps: Double,
        uploadMBps: Double,
        thermalLevel: ThermalLevel,
        topActivities: [TopActivityItem]
    ) -> Diagnosis {
        let topBusy = topActivities.filter { $0.normalizedCPUPercent >= 5.0 }
        let topNames = Array(topBusy.prefix(2)).map(\.friendlyName)
        let primaryActor = topBusy.first
        let maxNetMBps = max(downloadMBps, uploadMBps)
        let netDirection = downloadMBps >= uploadMBps ? "下载" : "上传"

        // 1. Overloaded (Red): critical thermal, critical memory pressure, or sustained extreme CPU
        if thermalLevel == .critical || memoryPressure == .critical || cpuPercent >= 92.0 {
            var reasons: [String] = []
            if thermalLevel == .critical { reasons.append("机身非常烫") }
            if memoryPressure == .critical { reasons.append("内存快爆了") }
            if cpuPercent >= 92.0 { reasons.append("处理器已经跑满") }

            let actorText = primaryActor.map { "主要是「\($0.friendlyName)」在重负载运行（\($0.roleHint)）。" } ?? ""
            return Diagnosis(
                level: .overloaded,
                headline: "电脑快撑不住了，建议看一眼",
                explanation: "\(reasons.joined(separator: "、"))。\(actorText)注意散热，或者先关掉不需要的程序。"
            )
        }

        // 2. Heavy (Amber): CPU >= 68%, warning memory pressure, or serious thermal
        if cpuPercent >= 68.0 || memoryPressure == .warning || thermalLevel == .serious {
            let headline: String
            if memoryPressure == .warning && cpuPercent < 68.0 {
                headline = "内存有点紧，切软件可能略卡"
            } else if thermalLevel == .serious && cpuPercent < 68.0 {
                headline = "机身有点烫，一直在高负荷跑"
            } else {
                headline = "电脑很忙，正在全力干活"
            }

            let detail: String
            if let actor = primaryActor {
                detail = "「\(actor.friendlyName)」正在全力运行（\(actor.roleHint)），建议插着电，等它干完活再合盖休息。"
            } else {
                detail = "当前整体负荷很高，电脑正在卖力干活，建议插电运行并留意散热。"
            }
            return Diagnosis(level: .heavy, headline: headline, explanation: detail)
        }

        // 3. Busy (Blue): CPU >= 35% OR active fast download/upload (>= 5 MB/s)
        if cpuPercent >= 35.0 || maxNetMBps >= 5.0 {
            if maxNetMBps >= 5.0 && cpuPercent < 35.0 {
                return Diagnosis(
                    level: .busy,
                    headline: "后台正在高速\(netDirection)中",
                    explanation: String(format: "处理器不忙，但网络正在以 %.1f MB/s %@东西，有下载或同步任务还没完，别急着休眠。", maxNetMBps, netDirection)
                )
            }

            let who = topNames.isEmpty ? "后台任务" : topNames.map { "「\($0)」" }.joined(separator: "、")
            let netNote = maxNetMBps >= 2.0 ? "，同时还在传数据" : ""
            return Diagnosis(
                level: .busy,
                headline: "实时干活中",
                explanation: "\(who)正在运行\(netNote)，运行还挺顺畅，建议等它跑完再让电脑休眠。"
            )
        }

        // 4. Light (Teal/Green): CPU >= 12% OR moderate network transfer (>= 1 MB/s)
        if cpuPercent >= 12.0 || maxNetMBps >= 1.0 {
            if maxNetMBps >= 1.0 && cpuPercent < 12.0 {
                return Diagnosis(
                    level: .light,
                    headline: "后台正在传点小数据",
                    explanation: "电脑整体很轻松，只是网络在持续同步或加载内容。"
                )
            }
            let who = topNames.isEmpty ? "几个常用软件" : topNames.map { "「\($0)」" }.joined(separator: "、")
            return Diagnosis(
                level: .light,
                headline: "稍微有点事干，很轻松",
                explanation: "主要是\(who)在活动，整体很流畅，毫无压力。"
            )
        }

        // 5. Idle (Green): CPU < 12%, normal memory, low network, cool
        return Diagnosis(
            level: .idle,
            headline: "空闲中，电脑现在很闲",
            explanation: "基本没在干重活，内存也够用，也没在大流量传东西，随时可以放心休息。"
        )
    }

    public static func describeProcess(name: String, commandLine: String) -> (friendlyName: String, roleHint: String, isSystem: Bool) {
        let lowerName = name.lowercased()
        let lowerCmd = commandLine.lowercased()
        let isSystem = commandLine.hasPrefix("/System/")
            || commandLine.hasPrefix("/usr/libexec/")
            || commandLine.hasPrefix("/sbin/")

        // Recognizable friendly mappings
        if lowerName.contains("python") || lowerName == "uv" || lowerName == "pytest" || lowerName == "jupyter" {
            let hint = lowerCmd.contains("train") ? "AI 训练脚本" : "Python 脚本运行"
            return ("Python (\(name))", hint, false)
        }
        if lowerName == "swift-frontend" || lowerName == "swiftc" || lowerName == "clang" || lowerName == "xcodebuild" || lowerName == "ld" {
            return ("Xcode / Swift 编译", "代码编译构建", false)
        }
        if lowerName == "cargo" || lowerName == "rustc" || lowerName == "go" || lowerName == "gcc" || lowerName == "make" || lowerName == "cmake" || lowerName == "ninja" {
            return (name, "代码编译构建", false)
        }
        if lowerName == "node" || lowerName == "bun" || lowerName == "deno" || lowerName == "npm" || lowerName == "pnpm" || lowerName == "yarn" {
            return ("Node.js", "前端 / 服务运行", false)
        }
        if lowerName.contains("ollama") || lowerName.contains("llama") || lowerName.contains("mlx") || lowerName.contains("vllm") {
            return (name, "本地 AI 模型推理", false)
        }
        if lowerName == "ffmpeg" || lowerName.contains("handbrake") {
            return (name, "视频转码 / 渲染", false)
        }
        if lowerName.contains("docker") || lowerName.contains("orbstack") || lowerName.contains("colima") || lowerName.contains("virtualization") {
            return (name, "容器 / 虚拟机", false)
        }
        if lowerName.contains("chrome") {
            return ("Google Chrome", "网页标签 / 渲染", false)
        }
        if lowerName.contains("safari") || lowerName.contains("webkit") {
            return ("Safari", "网页浏览", false)
        }
        if lowerName.contains("antigravity") {
            return ("Antigravity", "AI 编程助手", false)
        }
        if lowerName.contains("cursor") || lowerName.contains("code helper") || lowerName == "electron" {
            return (name, "编辑器 / 应用", false)
        }
        if lowerName == "curl" || lowerName == "wget" || lowerName == "aria2c" || lowerName == "rsync" || lowerName == "rclone" || lowerName == "yt-dlp" {
            return (name, "文件下载 / 同步", false)
        }
        if lowerName == "mds_stores" || lowerName == "mds" || lowerName.hasPrefix("mdworker") {
            return ("Spotlight", "系统文件建索引", true)
        }
        if lowerName == "backupd" || lowerName == "bird" || lowerName == "cloudd" {
            return ("系统云同步", "iCloud / 备份同步", true)
        }
        if lowerName == "windowserver" {
            return ("WindowServer", "桌面画面渲染", true)
        }
        if lowerName == "kernel_task" {
            return ("系统内核", "系统调度 / 散热保护", true)
        }
        if lowerName == "coreaudiod" {
            return ("系统音频", "音频播放处理", true)
        }

        return (name, isSystem ? "系统后台服务" : "用户应用", isSystem)
    }

    public static func formatThroughput(_ bytesPerSec: Double) -> String {
        if bytesPerSec < 1024 {
            return "0 KB/s"
        }
        let kb = bytesPerSec / 1024.0
        if kb < 1024 {
            return String(format: "%.0f KB/s", kb)
        }
        let mb = kb / 1024.0
        if mb < 100 {
            return String(format: "%.1f MB/s", mb)
        }
        return String(format: "%.0f MB/s", mb)
    }
}

@MainActor
public final class PerformanceGuardModule: ObservableObject, KeepRunModule {
    public let moduleID = "performance_guard"
    public let displayName = "性能"
    public let symbolName = "gauge.with.dots.needle.67percent"

    @Published public private(set) var snapshot: PerformanceSnapshot = .initial
    @Published public private(set) var cpuHistory: [PerformanceSample] = []
    @Published public private(set) var isSampling: Bool = false

    public var isEnabled: Bool {
        settingsStore.settings.performanceMonitorEnabled
    }

    public var statusSummary: String {
        guard isEnabled else { return "已暂停" }
        return snapshot.busyness.chipLabel
    }

    public var statusLevel: ModuleStatusLevel {
        guard isEnabled else { return .idle }
        return snapshot.busyness.statusLevel
    }

    private let settingsStore: SettingsStore
    private var pollTimer: Timer?

    // Previous tick snapshots for accurate deltas
    private var prevCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
    private var prevNetBytes: (inBytes: UInt64, outBytes: UInt64, timestamp: Date)?

    public init(settingsStore: SettingsStore) {
        self.settingsStore = settingsStore
    }

    public func startMonitoring() {
        // Seed initial counters so the first visible delta is accurate.
        prevCPUTicks = Self.readRawCPUTicks()
        if let net = Self.readRawNetworkBytes() {
            prevNetBytes = (net.inBytes, net.outBytes, Date())
        }
        rescheduleTimer()
        if isEnabled {
            Task {
                // Short delay so the very first CPU & network delta has real signal.
                try? await Task.sleep(nanoseconds: 450_000_000)
                await sampleNow()
            }
        }
    }

    public func shutdown() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    public func rescheduleTimer() {
        pollTimer?.invalidate()
        pollTimer = nil

        guard settingsStore.settings.performanceMonitorEnabled else { return }

        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.sampleNow()
            }
        }
    }

    public func sampleNow() async {
        guard !isSampling else { return }
        isSampling = true
        defer { isSampling = false }

        let now = Date()

        // 1. CPU delta via Mach host_statistics
        let (cpuTotal, cpuUser, cpuSystem) = computeCPUDelta()

        // 2. Memory via Mach host_statistics64 + sysctl pressure
        let (memUsedGB, memTotalGB, memPressure) = Self.readMemoryUsage()

        // 3. Network throughput via getifaddrs (en* interfaces)
        let (downBps, upBps) = computeNetworkDelta(now: now)

        // 4. Load average + cores + thermal
        let load1m = Self.readLoadAverage1m()
        let cores = max(1, ProcessInfo.processInfo.activeProcessorCount)
        let thermal = ThermalLevel(from: ProcessInfo.processInfo.thermalState)

        // 5. Top active processes (off main actor)
        let topList = await Self.fetchTopProcesses(coreCount: cores)

        let diagnosis = PerformanceVerdictEngine.diagnose(
            cpuPercent: cpuTotal,
            memoryUsedGB: memUsedGB,
            memoryTotalGB: memTotalGB,
            memoryPressure: memPressure,
            downloadMBps: downBps / 1_048_576.0,
            uploadMBps: upBps / 1_048_576.0,
            thermalLevel: thermal,
            topActivities: topList
        )

        snapshot = PerformanceSnapshot(
            cpuTotalPercent: cpuTotal,
            cpuUserPercent: cpuUser,
            cpuSystemPercent: cpuSystem,
            memoryUsedGB: memUsedGB,
            memoryTotalGB: memTotalGB,
            memoryPressure: memPressure,
            downloadBytesPerSec: downBps,
            uploadBytesPerSec: upBps,
            loadAverage1m: load1m,
            coreCount: cores,
            thermalLevel: thermal,
            topActivities: topList,
            busyness: diagnosis.level,
            headline: diagnosis.headline,
            plainExplanation: diagnosis.explanation,
            updatedAt: now
        )

        cpuHistory.append(PerformanceSample(timestamp: now, cpuPercent: cpuTotal))
        if cpuHistory.count > 24 {
            cpuHistory.removeFirst(cpuHistory.count - 24)
        }
    }

    // MARK: - Native System Metric Readers

    private func computeCPUDelta() -> (total: Double, user: Double, system: Double) {
        guard let current = Self.readRawCPUTicks() else {
            return (0, 0, 0)
        }
        defer { prevCPUTicks = current }

        guard let prev = prevCPUTicks else {
            return (0, 0, 0)
        }

        let dUser = current.user >= prev.user ? (current.user - prev.user) : 0
        let dSys = current.system >= prev.system ? (current.system - prev.system) : 0
        let dIdle = current.idle >= prev.idle ? (current.idle - prev.idle) : 0
        let dNice = current.nice >= prev.nice ? (current.nice - prev.nice) : 0
        let totalTicks = dUser + dSys + dIdle + dNice

        guard totalTicks > 0 else { return (0, 0, 0) }
        let userPct = (Double(dUser + dNice) / Double(totalTicks)) * 100.0
        let sysPct = (Double(dSys) / Double(totalTicks)) * 100.0
        let totalPct = min(100.0, max(0.0, userPct + sysPct))
        return (totalPct, userPct, sysPct)
    }

    private func computeNetworkDelta(now: Date) -> (downloadBps: Double, uploadBps: Double) {
        guard let current = Self.readRawNetworkBytes() else {
            return (0, 0)
        }
        defer { prevNetBytes = (current.inBytes, current.outBytes, now) }

        guard let prev = prevNetBytes else {
            return (0, 0)
        }

        let dt = now.timeIntervalSince(prev.timestamp)
        guard dt > 0.1 else { return (0, 0) }

        let dIn = current.inBytes >= prev.inBytes ? Double(current.inBytes - prev.inBytes) : 0
        let dOut = current.outBytes >= prev.outBytes ? Double(current.outBytes - prev.outBytes) : 0
        return (dIn / dt, dOut / dt)
    }

    public nonisolated static func readRawCPUTicks() -> (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)? {
        var size = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        var info = host_cpu_load_info_data_t()
        let kr = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { intPtr in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPtr, &size)
            }
        }
        guard kr == KERN_SUCCESS else { return nil }
        return (
            user: UInt64(info.cpu_ticks.0),
            system: UInt64(info.cpu_ticks.1),
            idle: UInt64(info.cpu_ticks.2),
            nice: UInt64(info.cpu_ticks.3)
        )
    }

    public nonisolated static func readMemoryUsage() -> (usedGB: Double, totalGB: Double, pressure: MemoryPressureLevel) {
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        let totalGB = Double(totalBytes) / 1_073_741_824.0

        var size = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        var vmStats = vm_statistics64_data_t()
        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &size)
            }
        }

        let pageSize = UInt64(max(4096, sysconf(_SC_PAGESIZE)))
        var usedGB: Double = 0
        if kr == KERN_SUCCESS {
            let internalPages = UInt64(vmStats.internal_page_count)
            let purgeablePages = UInt64(vmStats.purgeable_count)
            let appPages = internalPages > purgeablePages ? (internalPages - purgeablePages) : 0
            let wiredPages = UInt64(vmStats.wire_count)
            let compressedPages = UInt64(vmStats.compressor_page_count)
            let usedBytes = (appPages + wiredPages + compressedPages) * pageSize
            usedGB = min(totalGB, Double(usedBytes) / 1_073_741_824.0)
        }

        var pressureRaw: Int32 = 1
        var pSize = MemoryLayout<Int32>.size
        var pressure: MemoryPressureLevel = .normal
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &pressureRaw, &pSize, nil, 0) == 0 {
            if pressureRaw >= 4 {
                pressure = .critical
            } else if pressureRaw >= 2 {
                pressure = .warning
            } else {
                pressure = .normal
            }
        }

        return (usedGB, totalGB, pressure)
    }

    public nonisolated static func readRawNetworkBytes() -> (inBytes: UInt64, outBytes: UInt64)? {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else { return nil }
        defer { freeifaddrs(firstAddr) }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr

        while let ptr = cursor {
            let ifa = ptr.pointee
            if let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK) {
                let flags = Int32(ifa.ifa_flags)
                let isLoopback = (flags & IFF_LOOPBACK) != 0
                let isUp = (flags & IFF_UP) != 0
                if !isLoopback && isUp, let dataPtr = ifa.ifa_data {
                    let name = String(cString: ifa.ifa_name)
                    // Count only primary physical network interfaces (Wi-Fi / Ethernet / USB) to avoid VPN double-counting
                    if name.hasPrefix("en") {
                        let data = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                        totalIn += UInt64(data.ifi_ibytes)
                        totalOut += UInt64(data.ifi_obytes)
                    }
                }
            }
            cursor = ifa.ifa_next
        }

        return (totalIn, totalOut)
    }

    public nonisolated static func readLoadAverage1m() -> Double {
        var loads: [Double] = [0, 0, 0]
        let count = getloadavg(&loads, 3)
        return count > 0 ? loads[0] : 0
    }

    private static func fetchTopProcesses(coreCount: Int) async -> [TopActivityItem] {
        let result = await ShellRunner.run(
            executable: "/bin/ps",
            arguments: ["-axo", "pid=,pcpu=,rss=,args="]
        )
        guard result.succeeded else { return [] }

        let currentPID = ProcessInfo.processInfo.processIdentifier
        let cores = Double(max(1, coreCount))
        var items: [TopActivityItem] = []

        for rawLine in result.stdout.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            let scanner = Scanner(string: line)
            scanner.charactersToBeSkipped = CharacterSet.whitespaces

            guard let pidInt = scanner.scanInt(),
                  let rawCPU = scanner.scanDouble(),
                  let rssKB = scanner.scanInt() else {
                continue
            }

            let pid = Int32(pidInt)
            guard pid > 1, pid != currentPID else { continue }

            let cmd = String(line[scanner.currentIndex...]).trimmingCharacters(in: .whitespaces)
            guard !cmd.isEmpty else { continue }

            let execToken = cmd.split(separator: " ", maxSplits: 1).first.map(String.init) ?? cmd
            let baseName = URL(fileURLWithPath: execToken).lastPathComponent
            let normCPU = min(100.0, rawCPU / cores)
            let memMB = Double(rssKB) / 1024.0

            // Ignore completely dormant tiny background processes
            guard rawCPU >= 0.5 || memMB >= 180.0 else { continue }

            let desc = PerformanceVerdictEngine.describeProcess(name: baseName, commandLine: cmd)
            items.append(
                TopActivityItem(
                    pid: pid,
                    processName: baseName,
                    friendlyName: desc.friendlyName,
                    roleHint: desc.roleHint,
                    commandLine: cmd,
                    normalizedCPUPercent: normCPU,
                    rawCPUPercent: rawCPU,
                    memoryMB: memMB,
                    isSystemProcess: desc.isSystem
                )
            )
        }

        items.sort { lhs, rhs in
            if abs(lhs.normalizedCPUPercent - rhs.normalizedCPUPercent) > 0.3 {
                return lhs.normalizedCPUPercent > rhs.normalizedCPUPercent
            }
            return lhs.memoryMB > rhs.memoryMB
        }

        return Array(items.prefix(5))
    }
}
