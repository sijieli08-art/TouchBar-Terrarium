import SwiftUI

public struct MenuBarPopoverView: View {
    @ObservedObject public var appState: AppState
    public let onQuit: () -> Void

    public init(appState: AppState, onQuit: @escaping () -> Void) {
        self.appState = appState
        self.onQuit = onQuit
    }

    private var sleep: SleepGuardModule { appState.sleepGuard }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 10)

            if sleep.hasOrphanedSystemSleepDisable {
                orphanedSleepBanner
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
            }

            heroMasterCard
                .padding(.horizontal, 14)
                .padding(.bottom, 10)

            telemetryStrip
                .padding(.horizontal, 14)
                .padding(.bottom, 10)

            tabBar
                .padding(.horizontal, 14)
                .padding(.bottom, 8)

            Divider()

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 10) {
                    switch appState.selectedTab {
                    case .sleep:
                        SleepControlCard(appState: appState)
                    case .performance:
                        PerformanceGuardCard(appState: appState)
                    case .network:
                        NetworkGuardCard(appState: appState)
                    case .process:
                        ProcessGuardCard(appState: appState)
                    case .power:
                        PowerGuardCard(appState: appState)
                    case .log:
                        ActivityLogView(appState: appState)
                    }
                }
                .padding(14)
            }

            Divider()

            footerBar
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
        }
        .frame(width: 418, height: 610)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: sleep.isActive
                                ? [Theme.accentAmber, Color.orange]
                                : [Color.secondary.opacity(0.28), Color.secondary.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 28, height: 28)

                Image(systemName: appState.menuBarSymbolName)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(sleep.isActive ? .white : .primary)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("KeepRun")
                    .font(.system(size: 14, weight: .bold))
                Text(sleep.isActive ? "合盖也能继续跑任务" : "合盖防休眠 · 状态看板")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            StatusPill(
                text: sleep.isActive ? "防休眠中" : "未开启",
                color: sleep.isActive ? Theme.accentAmber : .secondary
            )
        }
    }

    // MARK: - Orphaned pmset Warning Banner

    private var orphanedSleepBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.accentAmber)
            Text("检测到系统休眠仍被锁定")
                .font(.system(size: 11, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("一键恢复") {
                Task { await sleep.forceRestoreSystemSleep() }
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accentAmber)
            .controlSize(.mini)
            .disabled(sleep.isTransitioning)
        }
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.accentAmber.opacity(0.14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Theme.accentAmber.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - Hero Master Control

    private var heroMasterCard: some View {
        VStack(spacing: 10) {
            Button {
                Task { await sleep.toggle() }
            } label: {
                HStack(spacing: 8) {
                    if sleep.isTransitioning {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: sleep.isActive ? "lock.open.fill" : "laptopcomputer.and.arrow.down")
                            .font(.system(size: 13, weight: .bold))
                    }
                    Text(sleep.isActive ? "关闭防休眠" : "开启防休眠（合盖不休眠）")
                        .font(.system(size: 13, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(sleep.isActive ? Theme.accentAmber : Theme.accentBlue)
            .disabled(sleep.isTransitioning)

            // Live Timer Info
            if sleep.isActive {
                HStack(spacing: 8) {
                    if let rem = sleep.remainingSeconds {
                        Label("剩余 \(SleepGuardModule.formatCompactDuration(rem))", systemImage: "timer")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.accentAmber)

                        Spacer()

                        Button("+30m") {
                            sleep.extendCountdown(byMinutes: 30)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    } else {
                        Label("已开启 \(SleepGuardModule.formatCompactDuration(sleep.elapsedSeconds))", systemImage: "clock")
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("一直开着 · 合盖不睡")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Quick Duration Pills
            HStack(spacing: 5) {
                ForEach(SleepDurationPreset.standardPresets) { preset in
                    let isSelected = (sleep.selectedDuration == preset)
                    Button {
                        sleep.applyDuration(preset)
                        if !sleep.isActive {
                            Task { await sleep.start(duration: preset, reason: "快捷定时") }
                        }
                    } label: {
                        Text(preset.label)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(isSelected ? Theme.accentBlue.opacity(0.18) : Color.primary.opacity(0.055))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(isSelected ? Theme.accentBlue.opacity(0.5) : Color.clear, lineWidth: 1)
                            )
                            .foregroundStyle(isSelected ? Theme.accentBlue : .primary)
                            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .disabled(sleep.isTransitioning)
                }
            }

            if let err = sleep.lastError {
                HStack(spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5))
                    Text(err)
                        .font(.system(size: 10.5))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .foregroundStyle(Theme.accentAmber)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    sleep.isActive ? Theme.accentAmber.opacity(0.45) : Theme.subtleBorder,
                    lineWidth: 1
                )
        )
    }

    // MARK: - Live Telemetry Strip

    private var telemetryStrip: some View {
        HStack(spacing: 5) {
            telemetryChip(
                tab: .sleep,
                symbol: sleep.isActive ? "laptopcomputer.and.arrow.down" : "moon.zzz",
                title: sleep.isActive ? "防休眠" : "已关闭",
                color: sleep.isActive ? Theme.accentAmber : Theme.color(for: sleep.statusLevel)
            )
            telemetryChip(
                tab: .performance,
                symbol: appState.performanceGuard.snapshot.busyness.symbolName,
                title: appState.performanceGuard.statusSummary,
                color: Theme.color(for: appState.performanceGuard.statusLevel)
            )
            telemetryChip(
                tab: .network,
                symbol: appState.networkGuard.connectionState == .offline ? "wifi.slash" : "wifi",
                title: appState.networkGuard.statusSummary,
                color: Theme.color(for: appState.networkGuard.statusLevel)
            )
            telemetryChip(
                tab: .process,
                symbol: "terminal.fill",
                title: appState.processGuard.statusSummary,
                color: Theme.color(for: appState.processGuard.statusLevel)
            )
            telemetryChip(
                tab: .power,
                symbol: appState.powerGuard.snapshot.source == .acPower ? "bolt.batteryblock.fill" : "battery.75percent",
                title: appState.powerGuard.statusSummary,
                color: Theme.color(for: appState.powerGuard.statusLevel)
            )
        }
    }

    private func telemetryChip(tab: ControlTab, symbol: String, title: String, color: Color) -> some View {
        Button {
            appState.selectedTab = tab
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
    }

    // MARK: - Segmented Tab Bar

    private var tabBar: some View {
        HStack(spacing: 3) {
            ForEach(ControlTab.allCases) { tab in
                let isSelected = (appState.selectedTab == tab)
                Button {
                    appState.selectedTab = tab
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.001))
                    )
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.96))
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(0.055))
        )
    }

    // MARK: - Footer

    private var footerBar: some View {
        HStack {
            Text("右键菜单栏图标可快速开关")
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
            Spacer()
            Button(role: .destructive) {
                onQuit()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "power")
                        .font(.system(size: 10.5))
                    Text("退出 KeepRun")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
        }
    }
}
