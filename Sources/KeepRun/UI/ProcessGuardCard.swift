import SwiftUI

public struct ProcessGuardCard: View {
    @ObservedObject public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var proc: ProcessGuardModule { appState.processGuard }

    private var filteredProcesses: [RunningProcessInfo] {
        let boundPIDs = Set(proc.boundProcesses.map(\.pid))
        let query = appState.processSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return proc.availableProcesses.filter { item in
            if boundPIDs.contains(item.pid) { return false }
            if appState.processOnlyCommonTasks && query.isEmpty && !item.isLikelyTask {
                return false
            }
            if query.isEmpty { return true }
            return item.name.lowercased().contains(query)
                || item.commandLine.lowercased().contains(query)
                || String(item.pid).contains(query)
        }
    }

    private func plainActivityLabel(rawCPU: Double) -> String {
        if rawCPU >= 80 { return "全力跑着" }
        if rawCPU >= 15 { return "干活中" }
        if rawCPU >= 2 { return "运行中" }
        return "待命中"
    }

    public var body: some View {
        VStack(spacing: 10) {
            // Active Bound Tasks
            SectionCard(
                title: "正在盯着的后台任务",
                symbol: "pin.fill",
                trailing: {
                    StatusPill(
                        text: proc.boundProcesses.isEmpty ? "没盯任务" : "盯着 \(proc.boundProcesses.count) 个",
                        color: proc.boundProcesses.isEmpty ? .secondary : Theme.accentGreen
                    )
                }
            ) {
                if proc.boundProcesses.isEmpty {
                    Text("从下面选一个正在跑的程序（比如脚本、下载、转码或编译）。它跑着的时候电脑不休眠，跑完后自动关防休眠并提醒你。")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: 7) {
                        ForEach(proc.boundProcesses) { item in
                            let desc = PerformanceVerdictEngine.describeProcess(name: item.name, commandLine: item.commandLine)
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Theme.accentGreen)
                                    .frame(width: 7, height: 7)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Text(desc.friendlyName)
                                            .font(.system(size: 12, weight: .semibold))
                                        Text(plainActivityLabel(rawCPU: item.cpuPercent))
                                            .font(.system(size: 9.5, weight: .medium))
                                            .padding(.horizontal, 4.5)
                                            .padding(.vertical, 1)
                                            .background(Theme.accentGreen.opacity(0.15))
                                            .foregroundStyle(Theme.accentGreen)
                                            .clipShape(RoundedRectangle(cornerRadius: 3.5))
                                    }
                                    Text(item.commandLine)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }

                                Spacer()

                                Button {
                                    proc.unbind(pid: item.pid)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                        .padding(4)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(PressableButtonStyle())
                                .help("不盯了")
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Theme.accentGreen.opacity(0.08))
                            )
                        }
                    }
                }

                if !proc.recentlyFinished.isEmpty {
                    Divider()
                    HStack {
                        Text("刚跑完的")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("清空") { proc.clearRecentlyFinished() }
                            .buttonStyle(.plain)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(proc.recentlyFinished.prefix(3)) { done in
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.accentGreen)
                            Text(done.name)
                                .font(.system(size: 11))
                            Spacer()
                            Text("跑了 \(SleepGuardModule.formatCompactDuration(done.watchedSeconds))")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            // Automation Rules
            SectionCard(title: "自动联动", symbol: "bolt.horizontal") {
                VStack(spacing: 9) {
                    SettingToggleRow(
                        title: "选好任务后自动开防休眠",
                        subtitle: nil,
                        symbol: "play.circle",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.autoStartSleepGuardOnBind },
                            set: { appState.settingsStore.settings.autoStartSleepGuardOnBind = $0 }
                        )
                    )
                    Divider()
                    SettingToggleRow(
                        title: "任务全跑完后自动关防休眠",
                        subtitle: "干完活自动恢复正常休眠，省电又省心",
                        symbol: "stop.circle",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.autoStopSleepGuardOnProcessesFinish },
                            set: { appState.settingsStore.settings.autoStopSleepGuardOnProcessesFinish = $0 }
                        )
                    )
                    Divider()
                    SettingToggleRow(
                        title: "跑完后弹窗和响铃提醒我",
                        subtitle: nil,
                        symbol: "bell.badge",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.notifyOnProcessFinish },
                            set: { appState.settingsStore.settings.notifyOnProcessFinish = $0 }
                        )
                    )
                }
            }

            // Running Tasks Picker
            SectionCard(
                title: "选一个正在跑的程序",
                symbol: "list.bullet.indent",
                trailing: {
                    Button {
                        Task { await proc.refreshProcessList() }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.clockwise")
                            Text("刷新")
                        }
                        .font(.system(size: 11))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(proc.isRefreshingList)
                }
            ) {
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        TextField("搜程序名或关键字…", text: $appState.processSearchQuery)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11.5))

                        Toggle("只看常见任务", isOn: $appState.processOnlyCommonTasks)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 11))
                    }

                    if filteredProcesses.isEmpty {
                        VStack(spacing: 4) {
                            Text(appState.processOnlyCommonTasks && appState.processSearchQuery.isEmpty ? "目前没看到常见后台任务在跑" : "没找到匹配的程序")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            if appState.processOnlyCommonTasks && appState.processSearchQuery.isEmpty {
                                Button("查看全部正在跑的程序") { appState.processOnlyCommonTasks = false }
                                    .buttonStyle(.link)
                                    .font(.system(size: 11))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    } else {
                        VStack(spacing: 5) {
                            ForEach(filteredProcesses.prefix(25)) { item in
                                let desc = PerformanceVerdictEngine.describeProcess(name: item.name, commandLine: item.displayCommand)
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 1.5) {
                                        HStack(spacing: 5) {
                                            Text(desc.friendlyName)
                                                .font(.system(size: 11.5, weight: .medium))
                                                .lineLimit(1)
                                            Text(desc.roleHint)
                                                .font(.system(size: 9.5, weight: .medium))
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(item.isLikelyTask ? Theme.accentBlue.opacity(0.14) : Color.primary.opacity(0.06))
                                                .foregroundStyle(item.isLikelyTask ? Theme.accentBlue : .secondary)
                                                .clipShape(RoundedRectangle(cornerRadius: 3))
                                        }
                                        Text(item.displayCommand)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }

                                    Spacer()

                                    Text(plainActivityLabel(rawCPU: item.cpuPercent))
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)

                                    Button("盯着它") {
                                        proc.bind(process: item)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                }
                                .padding(.vertical, 4)
                                .padding(.horizontal, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(Color.primary.opacity(0.03))
                                )
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            Task { await proc.refreshProcessList() }
        }
    }
}
