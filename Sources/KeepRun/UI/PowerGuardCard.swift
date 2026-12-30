import SwiftUI

public struct PowerGuardCard: View {
    @ObservedObject public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var power: PowerGuardModule { appState.powerGuard }
    private var snap: BatterySnapshot { power.snapshot }

    private var batteryBarColor: Color {
        if snap.source == .acPower { return Theme.accentGreen }
        if snap.percentage <= appState.settingsStore.settings.lowBatteryThreshold { return Theme.accentRed }
        if snap.percentage <= 35 { return Theme.accentAmber }
        return Theme.accentGreen
    }

    private var thermalColor: Color {
        switch power.thermalLevel {
        case .nominal: return Theme.accentGreen
        case .fair: return Theme.accentBlue
        case .serious: return Theme.accentAmber
        case .critical: return Theme.accentRed
        }
    }

    public var body: some View {
        VStack(spacing: 10) {
            SectionCard(
                title: "电量与温度",
                symbol: snap.source == .acPower ? "bolt.fill" : "battery.75percent",
                trailing: {
                    HStack(spacing: 6) {
                        StatusPill(
                            text: power.thermalLevel.displayLabel,
                            color: thermalColor
                        )
                        Button {
                            power.refreshNow()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(snap.hasBattery ? "\(snap.percentage)%" : "插电")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(batteryBarColor)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(snap.statusLabel)
                                .font(.system(size: 12.5, weight: .medium))
                            Text(snap.source == .acPower ? "插着电，适合长时间合盖跑任务" : "现在用着电池，留意下电量")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    if snap.hasBattery {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.primary.opacity(0.08))
                                Capsule()
                                    .fill(batteryBarColor)
                                    .frame(width: max(8, geo.size.width * CGFloat(snap.percentage) / 100.0))

                                // Threshold marker
                                if appState.settingsStore.settings.lowBatteryProtectionEnabled {
                                    let xPos = geo.size.width * CGFloat(appState.settingsStore.settings.lowBatteryThreshold) / 100.0
                                    Rectangle()
                                        .fill(Color.primary.opacity(0.6))
                                        .frame(width: 2, height: 12)
                                        .offset(x: xPos)
                                }
                            }
                        }
                        .frame(height: 8)
                    }
                }
            }

            SectionCard(title: "自动安全保护", symbol: "shield.lefthalf.filled") {
                VStack(spacing: 10) {
                    SettingToggleRow(
                        title: "电量太低时自动关防休眠",
                        subtitle: "没插电且电量掉到设定值时，自动恢复正常休眠护电池",
                        symbol: "battery.25percent",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.lowBatteryProtectionEnabled },
                            set: { appState.settingsStore.settings.lowBatteryProtectionEnabled = $0 }
                        )
                    )

                    if appState.settingsStore.settings.lowBatteryProtectionEnabled {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("低于这个电量就停")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("\(appState.settingsStore.settings.lowBatteryThreshold)%")
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(Theme.accentAmber)
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(appState.settingsStore.settings.lowBatteryThreshold) },
                                    set: { appState.settingsStore.settings.lowBatteryThreshold = Int($0.rounded()) }
                                ),
                                in: 10...50,
                                step: 5
                            )
                            .controlSize(.small)
                        }
                        .padding(.leading, 30)
                    }

                    Divider()

                    SettingToggleRow(
                        title: "机身太烫时自动关防休眠",
                        subtitle: "合盖装包或跑太猛导致异常发烫时，自动停掉防休眠降温",
                        symbol: "thermometer.high",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.thermalProtectionEnabled },
                            set: { appState.settingsStore.settings.thermalProtectionEnabled = $0 }
                        )
                    )

                    if appState.settingsStore.settings.thermalProtectionEnabled {
                        VStack(alignment: .leading, spacing: 5) {
                            Picker("什么时候停", selection: Binding(
                                get: { appState.settingsStore.settings.thermalProtectionThreshold },
                                set: { appState.settingsStore.settings.thermalProtectionThreshold = $0 }
                            )) {
                                Text("非常烫才停（推荐）").tag("critical")
                                Text("一较热就停（更保守）").tag("serious")
                            }
                            .pickerStyle(.segmented)
                            .controlSize(.small)

                            Text(appState.settingsStore.settings.thermalProtectionThreshold == "critical"
                                 ? "只有机身异常发烫时才立刻停，平时正常干活不会误打断。"
                                 : "机身持续较热半分钟以上就会自动停掉防休眠，更护机。")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.leading, 30)
                    }

                    Divider()

                    SettingToggleRow(
                        title: "拔掉充电线就自动关防休眠",
                        subtitle: "只插电时保持不休眠，拔线立刻恢复休眠，不怕忘关塞包里",
                        symbol: "powerplug",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.stopWhenUnplugged },
                            set: { appState.settingsStore.settings.stopWhenUnplugged = $0 }
                        )
                    )
                }
            }
        }
    }
}
