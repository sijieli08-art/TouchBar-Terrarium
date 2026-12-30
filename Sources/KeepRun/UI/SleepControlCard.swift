import SwiftUI

public struct SleepControlCard: View {
    @ObservedObject public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var sleep: SleepGuardModule { appState.sleepGuard }

    public var body: some View {
        VStack(spacing: 10) {
            // One-Time Passwordless Authorization Card
            SectionCard(
                title: "免密开关 · 授权一次以后不用输密码",
                symbol: sleep.isPasswordlessAuthorized ? "checkmark.shield.fill" : "key.fill",
                trailing: {
                    StatusPill(
                        text: sleep.isPasswordlessAuthorized ? "已免密" : "未授权",
                        color: sleep.isPasswordlessAuthorized ? Theme.accentGreen : Theme.accentAmber
                    )
                }
            ) {
                VStack(alignment: .leading, spacing: 9) {
                    if sleep.isPasswordlessAuthorized {
                        Text("已完成免密授权。以后开启、关闭、定时结束、低电量保护或退出软件，都不用再输密码或按指纹。")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 8) {
                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Theme.accentGreen)
                                    .font(.system(size: 11.5))
                                Text(sleep.systemSleepDisabledFlag ? "当前系统：已锁定不休眠" : "当前系统：正常（合盖会休眠）")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Button {
                                Task { await sleep.refreshSystemState() }
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11))
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .help("刷新当前状态")

                            Button("撤销免密") {
                                Task { await sleep.revokePasswordlessAuthorization() }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(sleep.isTransitioning)
                        }
                    } else {
                        Text("首次授权一次后，系统会记住只允许本软件开关休眠。配置好之后，以后开和关都直接一键生效，不再弹密码框。")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 8) {
                            Button {
                                Task { await sleep.setupPasswordlessAuthorization() }
                            } label: {
                                HStack(spacing: 6) {
                                    if sleep.isTransitioning {
                                        ProgressView()
                                            .controlSize(.small)
                                    } else {
                                        Image(systemName: "key.fill")
                                            .font(.system(size: 11.5, weight: .semibold))
                                    }
                                    Text("一键配置免密")
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accentBlue)
                            .disabled(sleep.isTransitioning)

                            Button {
                                Task { await sleep.refreshSystemState() }
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11.5))
                                    .padding(.vertical, 5)
                            }
                            .buttonStyle(.bordered)
                            .help("刷新当前状态")
                        }
                    }

                    HStack(spacing: 5) {
                        Image(systemName: "flame")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Text("提示：合盖跑重活时建议插着电，别闷在电脑包里。")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Auxiliary Options
            SectionCard(title: "附加小开关", symbol: "slider.horizontal.3") {
                VStack(spacing: 10) {
                    SettingToggleRow(
                        title: "防休眠时保持亮屏",
                        subtitle: "默认关闭更省电，黑屏或合盖后任务照样跑",
                        symbol: "display",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.preventDisplaySleep },
                            set: { appState.settingsStore.settings.preventDisplaySleep = $0 }
                        ),
                        onChange: { _ in sleep.refreshAssertionsIfActive() }
                    )

                    Divider()

                    SettingToggleRow(
                        title: "保持 Touch Bar 常亮",
                        subtitle: "防止触控栏放一会儿就自动变暗黑屏（锁屏后自动暂停）",
                        symbol: "rectangle.and.hand.point.up.left.filled",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.keepTouchBarAwake },
                            set: { appState.settingsStore.settings.keepTouchBarAwake = $0 }
                        ),
                        onChange: { _ in sleep.updateTouchBarKeepAwake() }
                    )
                }
            }

            // Custom Duration Card
            SectionCard(title: "自定义定时", symbol: "timer") {
                HStack(spacing: 8) {
                    TextField("分钟数", text: $appState.customMinutesDraft)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                        .frame(width: 80)

                    Text("分钟后自动恢复休眠")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Button("开始") {
                        if let mins = Int(appState.customMinutesDraft.trimmingCharacters(in: .whitespaces)), mins > 0 {
                            appState.settingsStore.settings.customDurationMinutes = mins
                            sleep.applyDuration(.minutes(mins))
                            if !sleep.isActive {
                                Task { await sleep.start(duration: .minutes(mins), reason: "自定义定时") }
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(sleep.isTransitioning)
                }
            }
        }
    }
}
