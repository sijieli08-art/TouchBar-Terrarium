import Foundation
import AppKit
import ApplicationServices
import CoreGraphics
import IOKit.pwr_mgt

public enum SleepDurationPreset: Equatable, Identifiable, Sendable {
    case indefinite
    case minutes(Int)

    public var id: String {
        switch self {
        case .indefinite: return "indefinite"
        case .minutes(let m): return "min_\(m)"
        }
    }

    public var label: String {
        switch self {
        case .indefinite: return "永久"
        case .minutes(let m):
            if m >= 60 && m % 60 == 0 {
                return "\(m / 60)h"
            }
            return "\(m)m"
        }
    }

    public var totalSeconds: TimeInterval? {
        switch self {
        case .indefinite: return nil
        case .minutes(let m): return TimeInterval(m * 60)
        }
    }

    public static let standardPresets: [SleepDurationPreset] = [
        .indefinite,
        .minutes(30),
        .minutes(60),
        .minutes(120),
        .minutes(240),
        .minutes(480)
    ]
}

/// Parses `pmset -g` output to detect whether system-wide `SleepDisabled` is currently `1`.
public enum PMSetParser {
    public static func isSleepDisabled(from output: String) -> Bool {
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("SleepDisabled") {
                let parts = trimmed.split(whereSeparator: \.isWhitespace)
                if parts.count >= 2, let value = Int(parts[1]) {
                    return value != 0
                }
            }
        }
        return false
    }
}

/// Abstracts `pmset` & one-time `/etc/sudoers.d/keeprun-pmset` authorization for clean testing.
public protocol PMSetExecutor: Sendable {
    var sudoersRulePath: String { get }
    var spawnsCrashWatchdog: Bool { get }
    func readSleepDisabled() async -> Bool?
    func checkPasswordlessAuthorized(currentlyDisabled: Bool) async -> Bool
    func installPasswordlessAuthorization(username: String) async -> CommandResult
    func revokePasswordlessAuthorization() async -> CommandResult
    func setSleepDisabledPasswordless(_ disabled: Bool) async -> CommandResult
    func setSleepDisabledSyncPasswordless(_ disabled: Bool) -> CommandResult
    func forceRestoreWithAdminPrompt() async -> CommandResult
}

public struct SystemPMSetExecutor: PMSetExecutor {
    public let sudoersRulePath = "/private/etc/sudoers.d/keeprun-pmset"
    public let spawnsCrashWatchdog = true

    public init() {}

    public func readSleepDisabled() async -> Bool? {
        let result = await ShellRunner.run(executable: "/usr/bin/pmset", arguments: ["-g"])
        guard result.succeeded else { return nil }
        return PMSetParser.isSleepDisabled(from: result.stdout)
    }

    public func checkPasswordlessAuthorized(currentlyDisabled: Bool) async -> Bool {
        guard FileManager.default.fileExists(atPath: sudoersRulePath) else {
            return false
        }
        // Non-mutating verification: re-apply the current value via `sudo -n` to confirm the rule works.
        let result = await setSleepDisabledPasswordless(currentlyDisabled)
        return result.succeeded
    }

    public func installPasswordlessAuthorization(username: String) async -> CommandResult {
        guard Self.isValidUsername(username) else {
            return CommandResult(exitCode: -1, stdout: "", stderr: "当前用户名包含非法字符，无法写入 sudoers 规则")
        }

        let ruleLine = "\(username) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 1, /usr/bin/pmset -a disablesleep 0"
        let shellCommand = """
        set -e
        TMP=$(/usr/bin/mktemp /tmp/keeprun-pmset.XXXXXX)
        trap '/bin/rm -f "$TMP"' EXIT
        /usr/bin/printf '%s\\n' \(Self.shellSingleQuote(ruleLine)) > "$TMP"
        /usr/sbin/visudo -cf "$TMP" >/dev/null
        /bin/mkdir -p /private/etc/sudoers.d
        /usr/bin/install -o root -g wheel -m 0440 "$TMP" \(Self.shellSingleQuote(sudoersRulePath))
        """

        let appleScript = "do shell script \(Self.appleScriptStringLiteral(shellCommand)) with administrator privileges"
        return await ShellRunner.run(executable: "/usr/bin/osascript", arguments: ["-e", appleScript])
    }

    public func revokePasswordlessAuthorization() async -> CommandResult {
        let shellCommand = "/bin/rm -f \(Self.shellSingleQuote(sudoersRulePath))"
        let appleScript = "do shell script \(Self.appleScriptStringLiteral(shellCommand)) with administrator privileges"
        return await ShellRunner.run(executable: "/usr/bin/osascript", arguments: ["-e", appleScript])
    }

    public func setSleepDisabledPasswordless(_ disabled: Bool) async -> CommandResult {
        await ShellRunner.run(
            executable: "/usr/bin/sudo",
            arguments: ["-n", "/usr/bin/pmset", "-a", "disablesleep", disabled ? "1" : "0"]
        )
    }

    public func setSleepDisabledSyncPasswordless(_ disabled: Bool) -> CommandResult {
        ShellRunner.runSync(
            executable: "/usr/bin/sudo",
            arguments: ["-n", "/usr/bin/pmset", "-a", "disablesleep", disabled ? "1" : "0"]
        )
    }

    public func forceRestoreWithAdminPrompt() async -> CommandResult {
        let fast = await setSleepDisabledPasswordless(false)
        if fast.succeeded {
            return fast
        }
        let appleScript = "do shell script \"/usr/bin/pmset -a disablesleep 0\" with administrator privileges"
        return await ShellRunner.run(executable: "/usr/bin/osascript", arguments: ["-e", appleScript])
    }

    public static func isValidUsername(_ username: String) -> Bool {
        guard !username.isEmpty, username.count <= 64 else { return false }
        return username.unicodeScalars.allSatisfy { scalar in
            (scalar >= "a" && scalar <= "z")
                || (scalar >= "A" && scalar <= "Z")
                || (scalar >= "0" && scalar <= "9")
                || scalar == "_" || scalar == "-" || scalar == "."
        }
    }

    static func shellSingleQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    static func appleScriptStringLiteral(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}

@MainActor
public final class SleepGuardModule: ObservableObject, KeepRunModule {
    public let moduleID = "sleep_guard"
    public let displayName = "防休眠"
    public let symbolName = "laptopcomputer.and.arrow.down"

    /// Unified active state: system-wide `pmset -a disablesleep 1` (lid-closed awake) + IOKit assertions.
    @Published public private(set) var isActive: Bool = false
    /// Whether an enable/disable/authorization transition is currently running.
    @Published public private(set) var isTransitioning: Bool = false
    /// Whether one-time passwordless `sudoers.d` authorization is installed and verified.
    @Published public private(set) var isPasswordlessAuthorized: Bool = false
    /// Real system state reported by `pmset -g` (`SleepDisabled == 1`).
    @Published public private(set) var systemSleepDisabledFlag: Bool = false
    @Published public private(set) var lastError: String?
    /// Whether KeepRun has macOS Accessibility permission (for Scheme A silent HID Touch Bar keep-awake).
    @Published public private(set) var hasAccessibilityPermission: Bool = AXIsProcessTrusted()

    @Published public private(set) var startedAt: Date?
    @Published public private(set) var expiresAt: Date?
    @Published public private(set) var elapsedSeconds: TimeInterval = 0
    @Published public private(set) var remainingSeconds: TimeInterval?

    @Published public var selectedDuration: SleepDurationPreset = .indefinite

    /// Compatibility alias: unified sleep guard always includes lid-closed protection.
    public var isClamshellActive: Bool { isActive }
    public var isEnabled: Bool { isActive }

    public var statusSummary: String {
        if isActive {
            if let rem = remainingSeconds {
                return "防休眠 \(Self.formatCompactDuration(rem))"
            }
            return "合盖防休眠中"
        }
        if systemSleepDisabledFlag {
            return "休眠被外部锁定"
        }
        return "未开启"
    }

    public var statusLevel: ModuleStatusLevel {
        if systemSleepDisabledFlag && !isActive && !isTransitioning {
            return .warning
        }
        if isActive {
            return .active
        }
        return .idle
    }

    /// True if `pmset -g` reports `SleepDisabled 1` even though KeepRun is not actively guarding.
    public var hasOrphanedSystemSleepDisable: Bool {
        systemSleepDisabledFlag && !isActive && !isTransitioning
    }

    private let settingsStore: SettingsStore
    private let activityLog: ActivityLog
    private let notifications: NotificationService
    private let pmsetExecutor: any PMSetExecutor

    private var assertionIDs: [IOPMAssertionID] = []
    private var userActivityAssertionID: IOPMAssertionID = 0
    private var touchBarKeepAwakeTimer: Timer?
    private var isScreenLockedOrAsleep: Bool = false
    private var tickTimer: Timer?
    private var pmsetCheckTimer: Timer?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []

    // Unprivileged crash-recovery watchdog state
    private let sessionFileURL: URL
    private var activeSessionToken: String?
    private var watchdogProcess: Process?

    public init(
        settingsStore: SettingsStore,
        activityLog: ActivityLog,
        notifications: NotificationService,
        pmsetExecutor: any PMSetExecutor = SystemPMSetExecutor()
    ) {
        self.settingsStore = settingsStore
        self.activityLog = activityLog
        self.notifications = notifications
        self.pmsetExecutor = pmsetExecutor

        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        let dir = appSupport.appendingPathComponent("KeepRun", isDirectory: true)
        self.sessionFileURL = dir.appendingPathComponent("clamshell.session")

        if settingsStore.settings.defaultDurationMinutes > 0 {
            self.selectedDuration = .minutes(settingsStore.settings.defaultDurationMinutes)
        }
    }

    public func startMonitoring() {
        removeSessionFile()

        Task {
            await refreshSystemState()
        }

        pmsetCheckTimer?.invalidate()
        pmsetCheckTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshSystemSleepDisabledFlag()
            }
        }

        let nc = NSWorkspace.shared.notificationCenter
        let wakeObs = nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isScreenLockedOrAsleep = false
                self?.activityLog.record(.system, "检测到系统从休眠中唤醒", severity: .info)
                await self?.refreshSystemSleepDisabledFlag()
            }
        }
        let screenSleepObs = nc.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isScreenLockedOrAsleep = true
            }
        }
        let screenWakeObs = nc.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isScreenLockedOrAsleep = false
            }
        }
        workspaceObservers.append(contentsOf: [wakeObs, screenSleepObs, screenWakeObs])

        let dnc = DistributedNotificationCenter.default()
        let lockObs = dnc.addObserver(forName: NSNotification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isScreenLockedOrAsleep = true
            }
        }
        let unlockObs = dnc.addObserver(forName: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.isScreenLockedOrAsleep = false
            }
        }
        distributedObservers.append(contentsOf: [lockObs, unlockObs])

        updateTouchBarKeepAwake()
    }

    public func shutdown() {
        tickTimer?.invalidate()
        tickTimer = nil
        pmsetCheckTimer?.invalidate()
        pmsetCheckTimer = nil
        touchBarKeepAwakeTimer?.invalidate()
        touchBarKeepAwakeTimer = nil
        if userActivityAssertionID != 0 {
            IOPMAssertionRelease(userActivityAssertionID)
            userActivityAssertionID = 0
        }

        for obs in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
        }
        workspaceObservers.removeAll()

        for obs in distributedObservers {
            DistributedNotificationCenter.default().removeObserver(obs)
        }
        distributedObservers.removeAll()

        releaseAllAssertions()
        stopCrashWatchdog()

        if isActive {
            _ = pmsetExecutor.setSleepDisabledSyncPasswordless(false)
            isActive = false
            systemSleepDisabledFlag = false
        }
    }

    // MARK: - Unified Sleep Prevention Control (Passwordless Forced / Clamshell)

    /// Enables forced lid-closed sleep prevention (`pmset -a disablesleep 1`) + IOKit assertions.
    /// If one-time passwordless authorization is not yet installed, prompts once to install
    /// `/private/etc/sudoers.d/keeprun-pmset`, after which all starts/stops require zero passwords.
    public func start(duration: SleepDurationPreset? = nil, reason: String? = nil) async {
        if let duration {
            selectedDuration = duration
        }

        // If already active, just refresh the countdown if a duration was provided.
        if isActive {
            updateCountdownForSelectedDuration()
            return
        }

        guard !isTransitioning else { return }
        isTransitioning = true
        lastError = nil
        defer { isTransitioning = false }

        // 1. Try instant passwordless `sudo -n /usr/bin/pmset -a disablesleep 1`.
        var enableResult = await pmsetExecutor.setSleepDisabledPasswordless(true)

        // 2. If not authorized yet, perform one-time sudoers.d installation and retry immediately.
        if !enableResult.succeeded {
            let installResult = await pmsetExecutor.installPasswordlessAuthorization(username: NSUserName())
            if !installResult.succeeded {
                handleAuthError(installResult.stderr, actionName: "配置免密权限")
                return
            }

            activityLog.record(.sleep, "已完成免密授权，以后开关防休眠都不用再输密码", severity: .success)

            enableResult = await pmsetExecutor.setSleepDisabledPasswordless(true)
            if !enableResult.succeeded {
                let err = enableResult.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                lastError = err.isEmpty ? "授权写入成功，但免密开关没生效，请再试一次" : err
                activityLog.record(.sleep, "开启防休眠失败：\(lastError ?? "")", severity: .error)
                isPasswordlessAuthorized = false
                return
            }
        }

        isPasswordlessAuthorized = true

        let now = Date()
        startedAt = now
        elapsedSeconds = 0
        updateCountdownForSelectedDuration(referenceDate: now)

        isActive = true
        systemSleepDisabledFlag = true
        applyAssertions()
        startCrashWatchdog()
        startTickTimer()

        let durationDesc = selectedDuration == .indefinite ? "一直开着" : "定时 \(selectedDuration.label)"
        let extra = reason.map { "（\($0)）" } ?? ""
        activityLog.record(.sleep, "已开启防休眠：\(durationDesc)\(extra)", severity: .success)
    }

    public func stop(reason: String? = nil, notify: Bool = false) async {
        guard !isTransitioning else { return }
        let wasActive = isActive

        isTransitioning = true
        lastError = nil
        defer { isTransitioning = false }

        tickTimer?.invalidate()
        tickTimer = nil
        releaseAllAssertions()
        stopCrashWatchdog()

        isActive = false
        startedAt = nil
        expiresAt = nil
        elapsedSeconds = 0
        remainingSeconds = nil

        if wasActive || systemSleepDisabledFlag {
            let disableResult = await pmsetExecutor.setSleepDisabledPasswordless(false)
            await refreshSystemSleepDisabledFlag()

            if !disableResult.succeeded && systemSleepDisabledFlag {
                let msg = disableResult.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                lastError = msg.isEmpty ? "未能免密恢复正常休眠，请点顶部「一键恢复」" : msg
                isPasswordlessAuthorized = false
                activityLog.record(.sleep, "关闭防休眠时未能自动恢复：\(lastError ?? "")", severity: .warning)
                return
            }
        }

        if wasActive {
            let suffix = reason.map { "（\($0)）" } ?? ""
            activityLog.record(.sleep, "已关闭防休眠，电脑恢复正常休眠\(suffix)", severity: .info)
            if notify {
                notifications.notify(
                    title: "KeepRun 已关闭防休眠",
                    body: reason ?? "电脑已恢复正常休眠",
                    playSound: settingsStore.settings.enableSounds
                )
            }
        }
    }

    public func toggle(reason: String? = nil) async {
        if isActive {
            await stop(reason: reason ?? "手动关闭")
        } else {
            await start(reason: reason ?? "手动开启")
        }
    }

    public func applyDuration(_ preset: SleepDurationPreset) {
        selectedDuration = preset
        switch preset {
        case .indefinite:
            settingsStore.settings.defaultDurationMinutes = 0
        case .minutes(let m):
            settingsStore.settings.defaultDurationMinutes = m
        }

        if isActive {
            updateCountdownForSelectedDuration()
            if preset == .indefinite {
                activityLog.record(.sleep, "已切换为永久防休眠", severity: .info)
            } else {
                activityLog.record(.sleep, "已更新倒计时：\(preset.label)", severity: .info)
            }
        }
    }

    public func extendCountdown(byMinutes minutes: Int) {
        guard isActive else { return }
        let delta = TimeInterval(minutes * 60)
        if let current = expiresAt {
            expiresAt = current.addingTimeInterval(delta)
        } else {
            expiresAt = Date().addingTimeInterval(delta)
        }
        if let exp = expiresAt {
            remainingSeconds = max(0, exp.timeIntervalSinceNow)
        }
        activityLog.record(.sleep, "倒计时已延长 +\(minutes) 分钟", severity: .info)
    }

    /// Re-creates IOKit power assertions when the user toggles display-awake while active.
    public func refreshAssertionsIfActive() {
        guard isActive else { return }
        applyAssertions()
        let desc = settingsStore.settings.preventDisplaySleep ? "合盖防休眠 + 屏幕常亮" : "合盖防休眠（允许息屏）"
        activityLog.record(.sleep, "已更新策略：\(desc)", severity: .info)
    }

    // MARK: - One-Time Passwordless Authorization Management

    public func setupPasswordlessAuthorization() async {
        guard !isTransitioning else { return }
        isTransitioning = true
        lastError = nil
        defer { isTransitioning = false }

        let result = await pmsetExecutor.installPasswordlessAuthorization(username: NSUserName())
        if !result.succeeded {
            handleAuthError(result.stderr, actionName: "配置免密权限")
            return
        }

        await refreshSystemState()
        if isPasswordlessAuthorized {
            activityLog.record(.sleep, "免密权限配置成功，之后开启/关闭防休眠均无需密码", severity: .success)
        } else {
            lastError = "已写入授权文件，但免密验证未通过"
            activityLog.record(.sleep, "免密权限写入后验证未通过", severity: .warning)
        }
    }

    public func revokePasswordlessAuthorization() async {
        guard !isTransitioning else { return }

        // If currently active, restore normal sleep via passwordless `sudo -n` BEFORE revoking the rule.
        if isActive {
            await stop(reason: "撤销免密权限前自动关闭")
        }

        isTransitioning = true
        lastError = nil
        defer { isTransitioning = false }

        let result = await pmsetExecutor.revokePasswordlessAuthorization()
        if !result.succeeded {
            handleAuthError(result.stderr, actionName: "撤销免密权限")
            return
        }

        await refreshSystemState()
        activityLog.record(.sleep, "已撤销免密授权，下次开启防休眠时会重新询问密码", severity: .info)
    }

    /// Restores `pmset -a disablesleep 0` (uses passwordless `sudo -n` first, falls back to admin prompt only if needed).
    public func forceRestoreSystemSleep() async {
        guard !isTransitioning else { return }
        isTransitioning = true
        lastError = nil
        defer { isTransitioning = false }

        stopCrashWatchdog()
        releaseAllAssertions()
        tickTimer?.invalidate()
        tickTimer = nil
        isActive = false
        startedAt = nil
        expiresAt = nil
        elapsedSeconds = 0
        remainingSeconds = nil

        let result = await pmsetExecutor.forceRestoreWithAdminPrompt()
        await refreshSystemSleepDisabledFlag()

        if result.succeeded && !systemSleepDisabledFlag {
            activityLog.record(.sleep, "已恢复系统正常休眠", severity: .success)
        } else {
            handleAuthError(result.stderr, actionName: "恢复正常休眠")
        }
    }

    public func refreshSystemState() async {
        await refreshSystemSleepDisabledFlag()
        isPasswordlessAuthorized = await pmsetExecutor.checkPasswordlessAuthorized(
            currentlyDisabled: systemSleepDisabledFlag
        )
    }

    public func refreshSystemSleepDisabledFlag() async {
        if let disabled = await pmsetExecutor.readSleepDisabled() {
            systemSleepDisabledFlag = disabled
        }
    }

    // MARK: - Touch Bar Keep Awake

    /// Starts or stops periodic keep-awake ticks every 40 seconds so macOS does not auto-dim
    /// and shut off the Touch Bar after 60s of inactivity.
    /// Uses both IOKit `IOPMAssertionDeclareUserActivity` AND a silent 0-pixel-delta `CGEvent`
    /// (`mouseMoved` at the exact current cursor position) to reset `IOHIDSystem`'s `HIDIdleTime`.
    /// Automatically pauses when the screen is locked or asleep.
    public func updateTouchBarKeepAwake() {
        touchBarKeepAwakeTimer?.invalidate()
        touchBarKeepAwakeTimer = nil
        refreshAccessibilityPermission()

        guard settingsStore.settings.keepTouchBarAwake else {
            if userActivityAssertionID != 0 {
                IOPMAssertionRelease(userActivityAssertionID)
                userActivityAssertionID = 0
            }
            return
        }

        declareTouchBarUserActivity()
        touchBarKeepAwakeTimer = Timer.scheduledTimer(withTimeInterval: 40.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.declareTouchBarUserActivity()
            }
        }
    }

    public func refreshAccessibilityPermission() {
        hasAccessibilityPermission = AXIsProcessTrusted()
    }

    public func requestAccessibilityPermission() {
        let promptKey = "AXTrustedCheckOptionPrompt" as CFString
        let options = [promptKey: kCFBooleanTrue!] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.refreshAccessibilityPermission()
        }
    }

    private func declareTouchBarUserActivity() {
        guard settingsStore.settings.keepTouchBarAwake, !isScreenLockedOrAsleep else { return }
        refreshAccessibilityPermission()

        // 1. Official IOKit power-manager user activity assertion
        IOPMAssertionDeclareUserActivity(
            "KeepRun 保持 Touch Bar 常亮" as CFString,
            kIOPMUserActiveLocal,
            &userActivityAssertionID
        )

        // 2. Scheme A: Silent 0-pixel-delta HID mouseMoved event to reset IOHIDSystem's HIDIdleTime
        //    (does not move the cursor, click, or type anything; requires Accessibility permission)
        if hasAccessibilityPermission,
           let currentPos = CGEvent(source: nil)?.location,
           let moveEvent = CGEvent(
               mouseEventSource: nil,
               mouseType: .mouseMoved,
               mouseCursorPosition: currentPos,
               mouseButton: .left
           ) {
            moveEvent.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Private IOKit Assertions, Timers & Crash Watchdog

    private func updateCountdownForSelectedDuration(referenceDate: Date = Date()) {
        if let seconds = selectedDuration.totalSeconds {
            expiresAt = referenceDate.addingTimeInterval(seconds)
            remainingSeconds = seconds
        } else {
            expiresAt = nil
            remainingSeconds = nil
        }
    }

    private func applyAssertions() {
        releaseAllAssertions()

        let reason = "KeepRun 正在防休眠守护" as CFString
        // Always prevent idle system sleep, AC system sleep, and disk sleep while active.
        createAssertion(type: kIOPMAssertionTypePreventUserIdleSystemSleep as CFString, reason: reason)
        createAssertion(type: kIOPMAssertionTypePreventSystemSleep as CFString, reason: reason)
        createAssertion(type: "PreventDiskIdle" as CFString, reason: reason)

        if settingsStore.settings.preventDisplaySleep {
            createAssertion(type: kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, reason: reason)
        }
    }

    private func createAssertion(type: CFString, reason: CFString) {
        var assertionID: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            type,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &assertionID
        )
        if status == kIOReturnSuccess {
            assertionIDs.append(assertionID)
        }
    }

    private func releaseAllAssertions() {
        for id in assertionIDs {
            IOPMAssertionRelease(id)
        }
        assertionIDs.removeAll()
    }

    private func startTickTimer() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleTick()
            }
        }
    }

    private func handleTick() {
        guard isActive else { return }
        if let startedAt {
            elapsedSeconds = max(0, Date().timeIntervalSince(startedAt))
        }
        if let expiresAt {
            let rem = expiresAt.timeIntervalSinceNow
            if rem <= 0 {
                remainingSeconds = 0
                tickTimer?.invalidate()
                tickTimer = nil
                Task { [weak self] in
                    await self?.stop(reason: "倒计时结束", notify: true)
                }
            } else {
                remainingSeconds = rem
            }
        } else {
            remainingSeconds = nil
        }
    }

    /// Spawns a lightweight unprivileged `/bin/sh` watchdog that ONLY restores `pmset -a disablesleep 0`
    /// via passwordless `sudo -n` if KeepRun crashes or is force-killed (`kill -9`).
    /// Normal stops and clean quits terminate the watchdog cleanly without race conditions.
    private func startCrashWatchdog() {
        stopCrashWatchdog()
        guard pmsetExecutor.spawnsCrashWatchdog else { return }

        let token = UUID().uuidString
        guard writeSessionFile(token: token) else { return }
        activeSessionToken = token

        let pid = ProcessInfo.processInfo.processIdentifier
        let escapedPath = SystemPMSetExecutor.shellSingleQuote(sessionFileURL.path)
        let escapedToken = SystemPMSetExecutor.shellSingleQuote(token)

        let script = """
        PID=\(pid)
        SF=\(escapedPath)
        TK=\(escapedToken)
        trap 'exit 0' TERM INT HUP
        while [ -f "$SF" ] && [ "$(/bin/cat "$SF" 2>/dev/null)" = "$TK" ]; do
          if ! /bin/kill -0 "$PID" 2>/dev/null; then
            /usr/bin/sudo -n /usr/bin/pmset -a disablesleep 0 >/dev/null 2>&1
            /bin/rm -f "$SF" >/dev/null 2>&1
            exit 0
          fi
          /bin/sleep 1
        done
        exit 0
        """

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", script]
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice

        do {
            try proc.run()
            watchdogProcess = proc
        } catch {
            removeSessionFile()
            activeSessionToken = nil
        }
    }

    private func stopCrashWatchdog() {
        removeSessionFile()
        activeSessionToken = nil
        if let proc = watchdogProcess, proc.isRunning {
            proc.terminate()
        }
        watchdogProcess = nil
    }

    private func handleAuthError(_ rawStderr: String, actionName: String) {
        let stderr = rawStderr.trimmingCharacters(in: .whitespacesAndNewlines)
        if stderr.contains("-128") || stderr.localizedCaseInsensitiveContains("User canceled") {
            lastError = "已取消管理员授权"
            activityLog.record(.sleep, "已取消\(actionName)", severity: .info)
        } else {
            lastError = stderr.isEmpty ? "\(actionName)失败" : stderr
            activityLog.record(.sleep, "\(actionName)失败：\(lastError ?? "")", severity: .error)
        }
    }

    private func writeSessionFile(token: String) -> Bool {
        let dir = sessionFileURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(
                at: dir,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            try token.write(to: sessionFileURL, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: sessionFileURL.path)
            return true
        } catch {
            return false
        }
    }

    private func removeSessionFile() {
        try? FileManager.default.removeItem(at: sessionFileURL)
    }

    // MARK: - Formatting Helpers

    public static func formatCompactDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}
