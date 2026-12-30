import Foundation
import KeepRunCore

/// In-memory mock executor for verifying one-time passwordless auth install + subsequent passwordless toggles.
final class MockPMSetExecutor: PMSetExecutor, @unchecked Sendable {
    let sudoersRulePath = "/tmp/mock-keeprun-pmset"
    let spawnsCrashWatchdog = false

    private let lock = NSLock()
    private var _authorized: Bool
    private var _sleepDisabled: Bool = false
    private var _installCallCount: Int = 0
    private var _passwordlessSetCount: Int = 0

    init(authorized: Bool = false) {
        self._authorized = authorized
    }

    var installCallCount: Int { lock.withLock { _installCallCount } }
    var passwordlessSetCount: Int { lock.withLock { _passwordlessSetCount } }
    var sleepDisabledState: Bool { lock.withLock { _sleepDisabled } }

    func readSleepDisabled() async -> Bool? {
        lock.withLock { _sleepDisabled }
    }

    func checkPasswordlessAuthorized(currentlyDisabled: Bool) async -> Bool {
        lock.withLock { _authorized }
    }

    func installPasswordlessAuthorization(username: String) async -> CommandResult {
        lock.withLock {
            _installCallCount += 1
            _authorized = true
        }
        return CommandResult(exitCode: 0, stdout: "", stderr: "")
    }

    func revokePasswordlessAuthorization() async -> CommandResult {
        lock.withLock {
            _authorized = false
        }
        return CommandResult(exitCode: 0, stdout: "", stderr: "")
    }

    func setSleepDisabledPasswordless(_ disabled: Bool) async -> CommandResult {
        setSleepDisabledSyncPasswordless(disabled)
    }

    func setSleepDisabledSyncPasswordless(_ disabled: Bool) -> CommandResult {
        lock.withLock {
            guard _authorized else {
                return CommandResult(exitCode: 1, stdout: "", stderr: "sudo: a password is required")
            }
            _passwordlessSetCount += 1
            _sleepDisabled = disabled
            return CommandResult(exitCode: 0, stdout: "", stderr: "")
        }
    }

    func forceRestoreWithAdminPrompt() async -> CommandResult {
        lock.withLock {
            _sleepDisabled = false
        }
        return CommandResult(exitCode: 0, stdout: "", stderr: "")
    }
}

@main
@MainActor
struct KeepRunSelfTest {
    static var passed = 0
    static var failed = 0

    static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        if condition() {
            passed += 1
            print("  [PASS] \(message)")
        } else {
            failed += 1
            fputs("  [FAIL] \(message)\n", stderr)
        }
    }

    static func main() async {
        print("Running KeepRun Self-Tests...")

        // 1. PMSetParser & username validation
        let disabledOut = "System-wide power settings:\n SleepDisabled\t\t1\nCurrently in use:\n standby 1\n"
        let normalOut = "System-wide power settings:\n SleepDisabled\t\t0\nCurrently in use:\n sleep 0\n"
        expect(PMSetParser.isSleepDisabled(from: disabledOut) == true, "PMSetParser detects SleepDisabled=1")
        expect(PMSetParser.isSleepDisabled(from: normalOut) == false, "PMSetParser detects SleepDisabled=0")
        expect(SystemPMSetExecutor.isValidUsername("alice") == true, "isValidUsername accepts normal macOS usernames")
        expect(SystemPMSetExecutor.isValidUsername("bad user; rm -rf /") == false, "isValidUsername rejects shell metacharacters")

        // 2. ProcessListParser
        let psSample = """
          1  0.0  1024 /sbin/launchd
        102  0.5 20480 /System/Library/CoreServices/Finder.app/Contents/MacOS/Finder
        451 82.4 512000 /opt/homebrew/bin/python3 train.py --epochs 100
        452  1.2 102400 /Applications/Safari.app/Contents/MacOS/Safari
        453 15.0  64000 /usr/local/bin/node server.js
        """
        let parsed = ProcessListParser.parse(psOutput: psSample, currentPID: 9999)
        expect(parsed.count == 3, "ProcessListParser filters system daemons and keeps user processes")
        expect(parsed.first?.name == "python3" && parsed.first?.isLikelyTask == true, "ProcessListParser prioritizes high-CPU likely task (python3)")
        expect(parsed.last?.name == "Safari" && parsed.last?.isLikelyTask == false, "ProcessListParser places non-task apps after task processes")

        // 3. Duration formatting
        expect(SleepGuardModule.formatCompactDuration(65) == "01:05", "formatCompactDuration formats mm:ss")
        expect(SleepGuardModule.formatCompactDuration(3661) == "1:01:01", "formatCompactDuration formats h:mm:ss")
        expect(SleepGuardModule.formatCompactDuration(0) == "00:00", "formatCompactDuration handles zero")

        // 4. PowerGuard cutoff transitions
        let suiteName = "com.keeprun.selftest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        store.settings.lowBatteryProtectionEnabled = true
        store.settings.lowBatteryThreshold = 20
        store.settings.stopWhenUnplugged = true

        let log = ActivityLog(maxEntries: 5)
        let power = PowerGuardModule(settingsStore: store, activityLog: log)

        var lowBatteryFired = false
        var unplugFired = false
        power.onLowBatteryCutoff = { pct, threshold in
            lowBatteryFired = (pct == 18 && threshold == 20)
        }
        power.onUnpluggedCutoff = { unplugFired = true }

        let acSnap = BatterySnapshot(hasBattery: true, percentage: 80, source: .acPower, isCharging: true, isFullyCharged: false, timeRemainingMinutes: nil)
        let lowBattSnap = BatterySnapshot(hasBattery: true, percentage: 18, source: .battery, isCharging: false, isFullyCharged: false, timeRemainingMinutes: 40)

        power.evaluateTransition(from: .unknown, to: acSnap)
        expect(!unplugFired && !lowBatteryFired, "PowerGuard does not trigger on AC power")
        power.evaluateTransition(from: acSnap, to: lowBattSnap)
        expect(unplugFired && lowBatteryFired, "PowerGuard triggers both unplug and low-battery cutoffs")

        // 4b. PowerGuard thermal protection transitions
        var thermalFiredLevel: ThermalLevel?
        power.onThermalCutoff = { level in thermalFiredLevel = level }
        store.settings.thermalProtectionEnabled = true
        store.settings.thermalProtectionThreshold = "critical"

        let t0 = Date()
        power.evaluateThermalState(.fair, now: t0)
        power.evaluateThermalState(.serious, now: t0.addingTimeInterval(60))
        expect(thermalFiredLevel == nil, "Thermal protection (critical mode) ignores fair/serious states")
        power.evaluateThermalState(.critical, now: t0.addingTimeInterval(61))
        expect(thermalFiredLevel == .critical, "Thermal protection triggers immediately on critical state")

        // Cool down resets latch; conservative ("serious") mode requires 30s sustained
        thermalFiredLevel = nil
        store.settings.thermalProtectionThreshold = "serious"
        power.evaluateThermalState(.nominal, now: t0.addingTimeInterval(100))
        power.evaluateThermalState(.serious, now: t0.addingTimeInterval(105))
        expect(thermalFiredLevel == nil, "Thermal protection (serious mode) does not trigger immediately on spike")
        power.evaluateThermalState(.serious, now: t0.addingTimeInterval(136))
        expect(thermalFiredLevel == .serious, "Thermal protection (serious mode) triggers after 30s sustained overheating")

        // 5. ActivityLog ring buffer
        let ringLog = ActivityLog(maxEntries: 5)
        for i in 1...8 { ringLog.record(.system, "event \(i)") }
        expect(ringLog.entries.count == 5 && ringLog.entries.first?.message == "event 8" && ringLog.entries.last?.message == "event 4", "ActivityLog enforces maxEntries ring buffer")

        // 6. SleepGuard unified passwordless flow (1st start auto-installs once, subsequent stop/start need 0 prompts)
        let notif = NotificationService()
        let mockPMSet = MockPMSetExecutor(authorized: false)
        let sleep = SleepGuardModule(settingsStore: store, activityLog: ringLog, notifications: notif, pmsetExecutor: mockPMSet)

        await sleep.start(duration: .minutes(30), reason: "self-test")
        expect(sleep.isActive && sleep.isClamshellActive && sleep.isPasswordlessAuthorized, "First start installs passwordless auth and enables unified sleep guard")
        expect(mockPMSet.installCallCount == 1 && mockPMSet.sleepDisabledState == true, "Admin auth was only prompted once and SleepDisabled is now 1")
        sleep.extendCountdown(byMinutes: 30)
        expect((sleep.remainingSeconds ?? 0) > 3500, "SleepGuard extends countdown by +30m")

        await sleep.stop(reason: "self-test complete")
        expect(!sleep.isActive && sleep.expiresAt == nil && mockPMSet.sleepDisabledState == false, "Stop disables SleepDisabled cleanly")
        expect(mockPMSet.installCallCount == 1, "Stop requires zero admin prompts")

        await sleep.toggle(reason: "second toggle on")
        await sleep.toggle(reason: "second toggle off")
        expect(!sleep.isActive && mockPMSet.installCallCount == 1 && mockPMSet.sleepDisabledState == false, "Subsequent on/off toggles require zero admin prompts")

        // 7. Live system checks (read-only pmset -g + battery read)
        let liveSleep = SleepGuardModule(settingsStore: store, activityLog: ringLog, notifications: notif)
        await liveSleep.refreshSystemSleepDisabledFlag()
        let liveBattery = PowerGuardModule.readCurrentBatterySnapshot()
        expect(liveBattery.percentage >= 0 && liveBattery.percentage <= 100, "Live IOKit battery read returns valid percentage (\(liveBattery.percentage)%, \(liveBattery.source.rawValue))")

        // 8. PerformanceVerdictEngine & live Mach/BSD readers
        let idleDiag = PerformanceVerdictEngine.diagnose(
            cpuPercent: 6, memoryUsedGB: 8, memoryTotalGB: 16, memoryPressure: .normal,
            downloadMBps: 0.1, uploadMBps: 0.02, thermalLevel: .nominal, topActivities: []
        )
        expect(idleDiag.level == .idle && idleDiag.headline.contains("很闲"), "PerformanceVerdictEngine diagnoses idle Mac in plain Chinese")

        let dlDiag = PerformanceVerdictEngine.diagnose(
            cpuPercent: 8, memoryUsedGB: 9, memoryTotalGB: 16, memoryPressure: .normal,
            downloadMBps: 24.5, uploadMBps: 0.2, thermalLevel: .nominal, topActivities: []
        )
        expect(dlDiag.level == .busy && dlDiag.headline.contains("下载"), "PerformanceVerdictEngine detects high-speed download even at low CPU")

        let pyItem = TopActivityItem(
            pid: 123, processName: "python3", friendlyName: "Python (python3)", roleHint: "AI 训练脚本",
            commandLine: "python3 train.py", normalizedCPUPercent: 72, rawCPUPercent: 576, memoryMB: 2048, isSystemProcess: false
        )
        let heavyDiag = PerformanceVerdictEngine.diagnose(
            cpuPercent: 82, memoryUsedGB: 13, memoryTotalGB: 16, memoryPressure: .normal,
            downloadMBps: 0, uploadMBps: 0, thermalLevel: .fair, topActivities: [pyItem]
        )
        expect(heavyDiag.level == .heavy && heavyDiag.explanation.contains("Python"), "PerformanceVerdictEngine names busy process in heavy state")

        let liveTicks = PerformanceGuardModule.readRawCPUTicks()
        let liveMem = PerformanceGuardModule.readMemoryUsage()
        expect(liveTicks != nil && liveMem.totalGB > 1.0 && liveMem.usedGB > 0.1, String(format: "Live Mach CPU & Memory readers succeed (%.1f/%.0f GB, pressure=%@)", liveMem.usedGB, liveMem.totalGB, liveMem.pressure.label))

        // 8b. External site reachability (GitHub / YouTube) summary
        let allOK = [
            ExternalSiteCheck(id: "github", name: "GitHub", url: "https://github.com", state: .reachable(latencyMs: 220)),
            ExternalSiteCheck(id: "youtube", name: "YouTube", url: "https://www.youtube.com/generate_204", state: .reachable(latencyMs: 310))
        ]
        let partialOK = [
            ExternalSiteCheck(id: "github", name: "GitHub", url: "https://github.com", state: .reachable(latencyMs: 220)),
            ExternalSiteCheck(id: "youtube", name: "YouTube", url: "https://www.youtube.com/generate_204", state: .unreachable)
        ]
        let allBad = [
            ExternalSiteCheck(id: "github", name: "GitHub", url: "https://github.com", state: .unreachable),
            ExternalSiteCheck(id: "youtube", name: "YouTube", url: "https://www.youtube.com/generate_204", state: .unreachable)
        ]
        expect(GlobalReachabilitySummary.evaluate(sites: allOK) == .allReachable, "GlobalReachabilitySummary reports allReachable when GitHub & YouTube respond")
        expect(GlobalReachabilitySummary.evaluate(sites: partialOK) == .partialReachable, "GlobalReachabilitySummary reports partialReachable when only one responds")
        expect(GlobalReachabilitySummary.evaluate(sites: allBad) == .allUnreachable, "GlobalReachabilitySummary reports allUnreachable when both fail")
        expect(ExternalSiteState.reachable(latencyMs: 180).plainLabel == "很顺畅" && ExternalSiteState.unreachable.plainLabel == "连不上", "ExternalSiteState produces plain-Chinese labels")

        // 9. URL Scheme & StatusBridge snapshot (using mock executor)
        let appState = AppState(pmsetExecutor: MockPMSetExecutor(authorized: true))
        let handledTimer = appState.handleURL(URL(string: "keeprun://timer/60")!)
        try? await Task.sleep(nanoseconds: 100_000_000)
        expect(handledTimer && appState.sleepGuard.isActive, "URL keeprun://timer/60 activates unified SleepGuard with countdown")
        let activeSnap = appState.makeStatusSnapshot()
        expect(activeSnap.sleepActive && activeSnap.clamshellActive && activeSnap.agentMood == "clamshell" && activeSnap.touchBarLabel.hasPrefix("🔒"), "StatusSnapshot reports unified clamshell mood and Touch Bar label")
        let handledStop = appState.handleURL(URL(string: "keeprun://stop")!)
        try? await Task.sleep(nanoseconds: 100_000_000)
        expect(handledStop && !appState.sleepGuard.isActive, "URL keeprun://stop deactivates SleepGuard")
        appState.shutdown()

        print("\nSelf-Test Summary: \(passed) passed, \(failed) failed.")
        if failed > 0 {
            exit(1)
        }
    }
}
