import SwiftUI

public struct ActivityLogView: View {
    @ObservedObject public var appState: AppState

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    public init(appState: AppState) {
        self.appState = appState
    }

    private var filteredEntries: [ActivityEntry] {
        guard let selectedFilter = appState.activityLogFilter else { return appState.activityLog.entries }
        return appState.activityLog.entries.filter { $0.category == selectedFilter }
    }

    public var body: some View {
        VStack(spacing: 10) {
            // General App Preferences
            SectionCard(title: "基础设置", symbol: "gearshape") {
                VStack(spacing: 9) {
                    SettingToggleRow(
                        title: "开机自动启动",
                        subtitle: "开机后自动待在顶部菜单栏，不占程序坞",
                        symbol: "sunrise",
                        isOn: Binding(
                            get: { appState.launchAtLoginEnabled },
                            set: { appState.setLaunchAtLogin($0) }
                        )
                    )

                    if let err = appState.launchAtLoginError {
                        Text(err)
                            .font(.system(size: 10.5))
                            .foregroundStyle(Theme.accentAmber)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Divider()

                    SettingToggleRow(
                        title: "菜单栏图标旁显示文字",
                        subtitle: "在顶部图标旁显示倒计时、防休眠或任务数",
                        symbol: "menubar.rectangle",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.showStatusTextInMenuBar },
                            set: { appState.settingsStore.settings.showStatusTextInMenuBar = $0 }
                        )
                    )

                    Divider()

                    SettingToggleRow(
                        title: "开启提示音",
                        subtitle: "断网或任务跑完时响一声提醒",
                        symbol: "speaker.wave.2",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.enableSounds },
                            set: { appState.settingsStore.settings.enableSounds = $0 }
                        )
                    )
                }
            }

            // Activity Timeline
            SectionCard(
                title: "动态记录",
                symbol: "clock.arrow.circlepath",
                trailing: {
                    Button("清空") {
                        appState.activityLog.clear()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(appState.activityLog.entries.isEmpty)
                }
            ) {
                VStack(alignment: .leading, spacing: 8) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            filterChip(title: "全部", category: nil)
                            ForEach(ActivityCategory.allCases, id: \.self) { cat in
                                filterChip(title: cat.rawValue, category: cat)
                            }
                        }
                    }

                    if filteredEntries.isEmpty {
                        Text("暂时还没有动态记录")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                    } else {
                        VStack(spacing: 6) {
                            ForEach(filteredEntries.prefix(40)) { entry in
                                HStack(alignment: .top, spacing: 7) {
                                    Circle()
                                        .fill(severityColor(entry.severity))
                                        .frame(width: 6, height: 6)
                                        .padding(.top, 4.5)

                                    VStack(alignment: .leading, spacing: 1.5) {
                                        Text(entry.message)
                                            .font(.system(size: 11))
                                            .fixedSize(horizontal: false, vertical: true)
                                        HStack(spacing: 6) {
                                            Text(entry.category.rawValue)
                                                .font(.system(size: 9.5, weight: .medium))
                                                .foregroundStyle(.secondary)
                                            Text(Self.timeFormatter.string(from: entry.timestamp))
                                                .font(.system(size: 9.5, design: .monospaced))
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, 3)
                            }
                        }
                    }
                }
            }
        }
    }

    private func filterChip(title: String, category: ActivityCategory?) -> some View {
        let selected = (appState.activityLogFilter == category)
        return Button {
            appState.activityLogFilter = category
        } label: {
            Text(title)
                .font(.system(size: 10.5, weight: selected ? .semibold : .regular))
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(
                    Capsule()
                        .fill(selected ? Theme.accentBlue.opacity(0.18) : Color.primary.opacity(0.055))
                )
                .foregroundStyle(selected ? Theme.accentBlue : .secondary)
                .contentShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func severityColor(_ severity: ActivitySeverity) -> Color {
        switch severity {
        case .info: return .secondary
        case .success: return Theme.accentGreen
        case .warning: return Theme.accentAmber
        case .error: return Theme.accentRed
        }
    }
}
