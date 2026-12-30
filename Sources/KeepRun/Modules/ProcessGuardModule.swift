import Foundation
import Darwin
import AppKit

public struct RunningProcessInfo: Identifiable, Hashable, Sendable {
    public let pid: Int32
    public let name: String
    public let commandLine: String
    public let cpuPercent: Double
    public let memoryMB: Double
    public let isLikelyTask: Bool

    public var id: Int32 { pid }

    public var displayCommand: String {
        let trimmed = commandLine.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? name : trimmed
    }
}

public struct BoundProcessRecord: Identifiable, Equatable, Sendable {
    public let pid: Int32
    public let name: String
    public let commandLine: String
    public let boundAt: Date
    public var cpuPercent: Double
    public var memoryMB: Double

    public var id: Int32 { pid }
}

public struct FinishedProcessRecord: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let pid: Int32
    public let name: String
    public let finishedAt: Date
    public let watchedSeconds: TimeInterval

    public init(id: UUID = UUID(), pid: Int32, name: String, finishedAt: Date = Date(), watchedSeconds: TimeInterval) {
        self.id = id
        self.pid = pid
        self.name = name
        self.finishedAt = finishedAt
        self.watchedSeconds = watchedSeconds
    }
}

public enum ProcessListParser {
    /// Common CLI / compute / training / build / download executables highlighted for quick binding.
    public static let commonTaskExecutables: Set<String> = [
        "python", "python3", "python3.9", "python3.10", "python3.11", "python3.12", "python3.13",
        "uv", "conda", "pip", "pip3", "pytest", "jupyter", "ray", "torchrun", "deepspeed", "vllm",
        "node", "npm", "npx", "pnpm", "yarn", "bun", "deno", "vite", "next", "webpack",
        "cargo", "rustc", "go", "swift", "swiftc", "xcodebuild", "clang", "make", "cmake", "ninja",
        "java", "javac", "gradle", "mvn", "dotnet",
        "docker", "colima", "orbstack", "podman", "kubectl",
        "ffmpeg", "ffprobe", "handbrakecli", "yt-dlp", "aria2c", "curl", "wget", "rsync", "rclone", "scp", "sftp", "ssh",
        "git", "brew", "tar", "zip", "unzip", "gzip", "7z",
        "claude", "codex", "ollama", "llama-server", "llama-cli", "mlx_lm"
    ]

    public static func parse(psOutput: String, currentPID: Int32 = ProcessInfo.processInfo.processIdentifier) -> [RunningProcessInfo] {
        var results: [RunningProcessInfo] = []

        for rawLine in psOutput.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            // Format from: ps -axo pid=,pcpu=,rss=,comm= (or pid=,pcpu=,rss=,args=)
            // We parse: <pid> <cpu> <rss_kb> <args...>
            let scanner = Scanner(string: line)
            scanner.charactersToBeSkipped = CharacterSet.whitespaces

            guard let pidInt = scanner.scanInt(),
                  let cpuVal = scanner.scanDouble(),
                  let rssKB = scanner.scanInt() else {
                continue
            }

            let pid = Int32(pidInt)
            guard pid > 1, pid != currentPID else { continue }

            let remaining = String(line[scanner.currentIndex...]).trimmingCharacters(in: .whitespaces)
            guard !remaining.isEmpty else { continue }

            // Skip kernel/system daemons from /System/ or /usr/libexec/ unless user explicitly looks for tasks
            if remaining.hasPrefix("/System/") || remaining.hasPrefix("/usr/libexec/") || remaining.hasPrefix("/sbin/") {
                continue
            }

            let executableToken = remaining.split(separator: " ", maxSplits: 1).first.map(String.init) ?? remaining
            let baseName = URL(fileURLWithPath: executableToken).lastPathComponent
            let lowerName = baseName.lowercased()

            let isLikely = commonTaskExecutables.contains(lowerName)
                || commonTaskExecutables.contains(where: { lowerName.hasPrefix($0 + "3.") || lowerName == $0 })
                || remaining.lowercased().contains("train")
                || remaining.lowercased().contains("build")

            let memMB = Double(rssKB) / 1024.0

            results.append(
                RunningProcessInfo(
                    pid: pid,
                    name: baseName,
                    commandLine: remaining,
                    cpuPercent: cpuVal,
                    memoryMB: memMB,
                    isLikelyTask: isLikely
                )
            )
        }

        // Sort: likely task processes first, then highest CPU%, then highest memory.
        return results.sorted { lhs, rhs in
            if lhs.isLikelyTask != rhs.isLikelyTask {
                return lhs.isLikelyTask && !rhs.isLikelyTask
            }
            if abs(lhs.cpuPercent - rhs.cpuPercent) > 0.5 {
                return lhs.cpuPercent > rhs.cpuPercent
            }
            return lhs.memoryMB > rhs.memoryMB
        }
    }
}

@MainActor
public final class ProcessGuardModule: ObservableObject, KeepRunModule {
    public let moduleID = "process_guard"
    public let displayName = "进程"
    public let symbolName = "terminal.fill"

    @Published public private(set) var availableProcesses: [RunningProcessInfo] = []
    @Published public private(set) var boundProcesses: [BoundProcessRecord] = []
    @Published public private(set) var recentlyFinished: [FinishedProcessRecord] = []
    @Published public private(set) var isRefreshingList: Bool = false

    public var onProcessBound: ((BoundProcessRecord) -> Void)?
    public var onAllBoundProcessesFinished: (() -> Void)?

    public var isEnabled: Bool { !boundProcesses.isEmpty }

    public var statusSummary: String {
        if boundProcesses.isEmpty {
            return "无任务"
        }
        return "盯 \(boundProcesses.count) 个"
    }

    public var statusLevel: ModuleStatusLevel {
        boundProcesses.isEmpty ? .idle : .active
    }

    private let settingsStore: SettingsStore
    private let activityLog: ActivityLog
    private let notifications: NotificationService
    private var watchTimer: Timer?

    public init(
        settingsStore: SettingsStore,
        activityLog: ActivityLog,
        notifications: NotificationService
    ) {
        self.settingsStore = settingsStore
        self.activityLog = activityLog
        self.notifications = notifications
    }

    public func startMonitoring() {
        watchTimer?.invalidate()
        watchTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.checkBoundProcesses()
            }
        }
        Task {
            await refreshProcessList()
        }
    }

    public func shutdown() {
        watchTimer?.invalidate()
        watchTimer = nil
    }

    public func refreshProcessList() async {
        guard !isRefreshingList else { return }
        isRefreshingList = true
        defer { isRefreshingList = false }

        let result = await ShellRunner.run(
            executable: "/bin/ps",
            arguments: ["-axo", "pid=,pcpu=,rss=,args="]
        )
        if result.succeeded {
            availableProcesses = ProcessListParser.parse(psOutput: result.stdout)
        }
    }

    public func bind(process: RunningProcessInfo) {
        guard !boundProcesses.contains(where: { $0.pid == process.pid }) else { return }
        let record = BoundProcessRecord(
            pid: process.pid,
            name: process.name,
            commandLine: process.displayCommand,
            boundAt: Date(),
            cpuPercent: process.cpuPercent,
            memoryMB: process.memoryMB
        )
        boundProcesses.append(record)
        activityLog.record(.process, "已绑定任务进程：\(process.name) (PID \(process.pid))", severity: .success)
        onProcessBound?(record)
    }

    public func unbind(pid: Int32) {
        guard let index = boundProcesses.firstIndex(where: { $0.pid == pid }) else { return }
        let removed = boundProcesses.remove(at: index)
        activityLog.record(.process, "已取消绑定：\(removed.name) (PID \(removed.pid))", severity: .info)
    }

    public func clearRecentlyFinished() {
        recentlyFinished.removeAll()
    }

    public func checkBoundProcesses() async {
        guard !boundProcesses.isEmpty else { return }

        let pids = boundProcesses.map { String($0.pid) }.joined(separator: ",")
        let result = await ShellRunner.run(
            executable: "/bin/ps",
            arguments: ["-p", pids, "-o", "pid=,pcpu=,rss="]
        )

        var liveStats: [Int32: (cpu: Double, memMB: Double)] = [:]
        if result.succeeded {
            for rawLine in result.stdout.split(whereSeparator: \.isNewline) {
                let parts = rawLine.split(whereSeparator: \.isWhitespace)
                if parts.count >= 3,
                   let pid = Int32(parts[0]),
                   let cpu = Double(parts[1]),
                   let rss = Double(parts[2]) {
                    liveStats[pid] = (cpu, rss / 1024.0)
                }
            }
        }

        var stillRunning: [BoundProcessRecord] = []
        var finishedNow: [BoundProcessRecord] = []

        for var record in boundProcesses {
            // Double-check liveness with both `ps` output and POSIX kill(pid, 0)
            let aliveBySignal = (Darwin.kill(record.pid, 0) == 0) || (errno == EPERM)
            if let stats = liveStats[record.pid] {
                record.cpuPercent = stats.cpu
                record.memoryMB = stats.memMB
                stillRunning.append(record)
            } else if aliveBySignal {
                stillRunning.append(record)
            } else {
                finishedNow.append(record)
            }
        }

        boundProcesses = stillRunning

        guard !finishedNow.isEmpty else { return }

        let now = Date()
        for item in finishedNow {
            let watched = now.timeIntervalSince(item.boundAt)
            recentlyFinished.insert(
                FinishedProcessRecord(pid: item.pid, name: item.name, finishedAt: now, watchedSeconds: watched),
                at: 0
            )
            if recentlyFinished.count > 10 {
                recentlyFinished.removeLast(recentlyFinished.count - 10)
            }

            let durationText = SleepGuardModule.formatCompactDuration(watched)
            activityLog.record(.process, "任务进程已结束：\(item.name) (PID \(item.pid)，已守护 \(durationText))", severity: .success)

            let cfg = settingsStore.settings
            if cfg.notifyOnProcessFinish {
                notifications.notify(
                    title: "KeepRun 任务已完成",
                    body: "\(item.name) (PID \(item.pid)) 已结束，共守护 \(durationText)",
                    playSound: cfg.enableSounds && cfg.playSoundOnProcessFinish
                )
            }
        }

        if boundProcesses.isEmpty {
            onAllBoundProcessesFinished?()
        }
    }
}
