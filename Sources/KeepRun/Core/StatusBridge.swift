import Foundation

/// Live status snapshot written atomically to `~/Library/Application Support/KeepRun/status.json`
/// so Touch Bar widgets (MTMR / BTT), CLI tools, and future embodied agent UIs can read real-time state.
public struct KeepRunStatusSnapshot: Codable, Equatable, Sendable {
    public let running: Bool
    public let updatedAt: Double
    public let sleepActive: Bool
    public let clamshellActive: Bool
    public let remainingText: String?
    public let elapsedText: String?
    public let networkState: String
    public let latencyMs: Int?
    public let batteryPercent: Int
    public let isAC: Bool
    public let boundProcessCount: Int
    public let touchBarLabel: String
    public let agentMood: String // "idle", "working", "clamshell", "alert", "low_battery"

    public init(
        running: Bool,
        updatedAt: Double,
        sleepActive: Bool,
        clamshellActive: Bool,
        remainingText: String?,
        elapsedText: String?,
        networkState: String,
        latencyMs: Int?,
        batteryPercent: Int,
        isAC: Bool,
        boundProcessCount: Int,
        touchBarLabel: String,
        agentMood: String
    ) {
        self.running = running
        self.updatedAt = updatedAt
        self.sleepActive = sleepActive
        self.clamshellActive = clamshellActive
        self.remainingText = remainingText
        self.elapsedText = elapsedText
        self.networkState = networkState
        self.latencyMs = latencyMs
        self.batteryPercent = batteryPercent
        self.isAC = isAC
        self.boundProcessCount = boundProcessCount
        self.touchBarLabel = touchBarLabel
        self.agentMood = agentMood
    }
}

@MainActor
public final class StatusBridge {
    public static var supportDirectoryURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("KeepRun", isDirectory: true)
    }

    public static var statusFileURL: URL {
        supportDirectoryURL.appendingPathComponent("status.json")
    }

    public static var mtmrStatusScriptURL: URL {
        supportDirectoryURL.appendingPathComponent("mtmr_status.sh")
    }

    private let encoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return enc
    }()

    public init() {
        ensureHelperScriptsInstalled()
    }

    public func write(snapshot: KeepRunStatusSnapshot) {
        let dir = Self.supportDirectoryURL
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try encoder.encode(snapshot)
            try data.write(to: Self.statusFileURL, options: .atomic)
        } catch {
            // Non-fatal: status bridge is best-effort telemetry.
        }
    }

    public func writeStoppedSnapshot() {
        let stopped = KeepRunStatusSnapshot(
            running: false,
            updatedAt: Date().timeIntervalSince1970,
            sleepActive: false,
            clamshellActive: false,
            remainingText: nil,
            elapsedText: nil,
            networkState: "unknown",
            latencyMs: nil,
            batteryPercent: 0,
            isAC: true,
            boundProcessCount: 0,
            touchBarLabel: "🌙 KeepRun",
            agentMood: "idle"
        )
        write(snapshot: stopped)
    }

    /// Installs a fast, zero-dependency shell helper used by MTMR `shellScriptTitledButton`.
    public func ensureHelperScriptsInstalled() {
        let dir = Self.supportDirectoryURL
        let script = """
        #!/bin/sh
        STATUS_FILE="$HOME/Library/Application Support/KeepRun/status.json"
        if ! /usr/bin/pgrep -xq "KeepRun" 2>/dev/null; then
          echo "🌙 KeepRun"
          exit 0
        fi
        if [ ! -f "$STATUS_FILE" ]; then
          echo "🌙 待机"
          exit 0
        fi
        /usr/bin/python3 -c '
        import json, sys, time
        try:
            with open(sys.argv[1], "r", encoding="utf-8") as f:
                d = json.load(f)
            if not d.get("running", False):
                print("🌙 KeepRun")
            else:
                print(d.get("touchBarLabel", "🌙 待机"))
        except Exception:
            print("🌙 待机")
        ' "$STATUS_FILE"
        """
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try script.write(to: Self.mtmrStatusScriptURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: Self.mtmrStatusScriptURL.path)
        } catch {
            // Best-effort
        }
    }
}
