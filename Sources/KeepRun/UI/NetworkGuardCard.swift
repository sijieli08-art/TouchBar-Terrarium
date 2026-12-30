import SwiftUI

public struct NetworkGuardCard: View {
    @ObservedObject public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var net: NetworkGuardModule { appState.networkGuard }

    private var globalColor: Color {
        guard appState.settingsStore.settings.checkExternalSitesEnabled else { return .secondary }
        switch net.globalReachability {
        case .checking: return .secondary
        case .allReachable: return Theme.accentGreen
        case .partialReachable: return Theme.accentAmber
        case .allUnreachable: return Theme.accentRed
        }
    }

    private func siteColor(for state: ExternalSiteState) -> Color {
        switch state {
        case .checking: return .secondary
        case .reachable(let ms): return ms < 1400 ? Theme.accentGreen : Theme.accentAmber
        case .unreachable: return Theme.accentRed
        }
    }

    private func siteSymbol(for state: ExternalSiteState) -> String {
        switch state {
        case .checking: return "ellipsis.circle"
        case .reachable: return "checkmark.circle.fill"
        case .unreachable: return "xmark.circle.fill"
        }
    }

    public var body: some View {
        VStack(spacing: 10) {
            // Live Network Status + Sparkline
            SectionCard(
                title: "当前网络情况",
                symbol: "wifi",
                trailing: {
                    StatusPill(
                        text: net.connectionState.rawValue,
                        color: Theme.color(for: net.statusLevel)
                    )
                }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(net.interfaceDescription)
                                .font(.system(size: 13, weight: .semibold))
                            HStack(spacing: 10) {
                                Label(net.speedPlainDescription, systemImage: "speedometer")
                                Label(net.dropCount == 0 ? "一直很稳" : "断线过 \(net.dropCount) 次", systemImage: "exclamationmark.circle")
                            }
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button {
                            Task { await net.probeNow(manual: true) }
                        } label: {
                            HStack(spacing: 4) {
                                if net.isProbing {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Image(systemName: "arrow.clockwise")
                                }
                                Text("测一下")
                            }
                            .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(net.isProbing)
                    }

                    // Mini Latency Sparkline
                    LatencySparklineView(samples: net.latencyHistory)
                        .frame(height: 34)

                    if let err = net.lastError {
                        Text("最近异常：\(err)")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Theme.accentRed)
                            .lineLimit(2)
                    }
                }
            }

            // Global / External Sites Reachability (GitHub / YouTube)
            SectionCard(
                title: "外网连通情况",
                symbol: "globe",
                trailing: {
                    HStack(spacing: 6) {
                        StatusPill(
                            text: appState.settingsStore.settings.checkExternalSitesEnabled ? net.globalReachability.pillLabel : "未开启",
                            color: globalColor
                        )
                        Button {
                            Task { await net.probeExternalSites(manual: true) }
                        } label: {
                            if net.isCheckingExternal {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11))
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .disabled(net.isCheckingExternal || !appState.settingsStore.settings.checkExternalSitesEnabled)
                        .help("重新测一下 GitHub 和 YouTube")
                    }
                }
            ) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(net.globalPlainDescription)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if appState.settingsStore.settings.checkExternalSitesEnabled {
                        HStack(spacing: 8) {
                            ForEach(net.externalSites) { site in
                                let col = siteColor(for: site.state)
                                HStack(spacing: 7) {
                                    Image(systemName: siteSymbol(for: site.state))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(col)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(site.name)
                                            .font(.system(size: 12, weight: .semibold))
                                        Text(site.state.plainLabel)
                                            .font(.system(size: 10.5, weight: .medium))
                                            .foregroundStyle(col)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, 8)
                                .padding(.horizontal, 10)
                                .frame(maxWidth: .infinity)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(col.opacity(0.08))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(col.opacity(0.22), lineWidth: 1)
                                )
                            }
                        }
                    }

                    Divider()

                    SettingToggleRow(
                        title: "同时监测外网（GitHub / YouTube）",
                        subtitle: "自动跟着系统代理或 VPN 测一下能不能上海外网站",
                        symbol: "globe.asia.australia",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.checkExternalSitesEnabled },
                            set: { appState.settingsStore.settings.checkExternalSitesEnabled = $0 }
                        ),
                        onChange: { enabled in
                            if enabled {
                                Task { await net.probeExternalSites(manual: true) }
                            }
                        }
                    )
                }
            }

            // Heartbeat Keep-Alive Settings
            SectionCard(title: "防断网保活", symbol: "waveform.path.ecg") {
                VStack(spacing: 10) {
                    SettingToggleRow(
                        title: "盯着网络状态",
                        subtitle: "Wi-Fi 或网线一断开就能马上发现",
                        symbol: "antenna.radiowaves.left.and.right",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.networkMonitorEnabled },
                            set: { appState.settingsStore.settings.networkMonitorEnabled = $0 }
                        ),
                        onChange: { _ in net.rescheduleHeartbeat() }
                    )

                    Divider()

                    SettingToggleRow(
                        title: "定时测一下通不通外网",
                        subtitle: "顺便让连接保持活跃，减少放着不动就断网",
                        symbol: "heart.text.square",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.networkHeartbeatEnabled },
                            set: { appState.settingsStore.settings.networkHeartbeatEnabled = $0 }
                        ),
                        onChange: { _ in net.rescheduleHeartbeat() }
                    )

                    if appState.settingsStore.settings.networkHeartbeatEnabled {
                        HStack {
                            Text("检查频率")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker("", selection: Binding(
                                get: { appState.settingsStore.settings.networkHeartbeatIntervalSeconds },
                                set: {
                                    appState.settingsStore.settings.networkHeartbeatIntervalSeconds = $0
                                    net.rescheduleHeartbeat()
                                }
                            )) {
                                Text("15秒").tag(15)
                                Text("30秒").tag(30)
                                Text("1分钟").tag(60)
                                Text("2分钟").tag(120)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 210)
                            .controlSize(.small)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("测试网站")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)

                            HStack(spacing: 6) {
                                ForEach(NetworkProbePreset.presets) { preset in
                                    let isSelected = appState.settingsStore.settings.networkProbeURL == preset.url
                                    Button(preset.name.replacingOccurrences(of: "（推荐）", with: "")) {
                                        appState.settingsStore.settings.networkProbeURL = preset.url
                                        appState.customProbeURLDraft = preset.url
                                        Task { await net.probeNow(manual: true) }
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(isSelected ? Theme.accentBlue : .secondary)
                                    .controlSize(.mini)
                                }
                            }

                            HStack(spacing: 6) {
                                TextField("自定义测试网址", text: $appState.customProbeURLDraft)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 11))
                                Button("保存") {
                                    let cleaned = appState.customProbeURLDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if !cleaned.isEmpty {
                                        appState.settingsStore.settings.networkProbeURL = cleaned
                                        Task { await net.probeNow(manual: true) }
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                }
            }

            // Disconnect Alerts
            SectionCard(title: "断网提醒", symbol: "bell.badge") {
                VStack(spacing: 9) {
                    SettingToggleRow(
                        title: "断网时弹窗提醒我",
                        subtitle: nil,
                        symbol: "bell.fill",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.notifyOnNetworkDrop },
                            set: { appState.settingsStore.settings.notifyOnNetworkDrop = $0 }
                        )
                    )
                    Divider()
                    SettingToggleRow(
                        title: "断网时响提示音",
                        subtitle: nil,
                        symbol: "speaker.wave.2.fill",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.playSoundOnNetworkDrop },
                            set: { appState.settingsStore.settings.playSoundOnNetworkDrop = $0 }
                        )
                    )
                    Divider()
                    SettingToggleRow(
                        title: "网络恢复后通知我",
                        subtitle: nil,
                        symbol: "checkmark.circle",
                        isOn: Binding(
                            get: { appState.settingsStore.settings.notifyOnNetworkRecover },
                            set: { appState.settingsStore.settings.notifyOnNetworkRecover = $0 }
                        )
                    )
                }
            }
        }
    }
}

private struct LatencySparklineView: View {
    let samples: [LatencySample]

    var body: some View {
        GeometryReader { geo in
            let maxLatency = max(120, samples.compactMap(\.latencyMs).max() ?? 120)
            let slotCount = 24
            let spacing: CGFloat = 3
            let barWidth = max(4, (geo.size.width - spacing * CGFloat(slotCount - 1)) / CGFloat(slotCount))

            HStack(alignment: .bottom, spacing: spacing) {
                let paddedCount = max(0, slotCount - samples.count)
                ForEach(0..<paddedCount, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: barWidth, height: 6)
                }
                ForEach(samples) { sample in
                    if let ms = sample.latencyMs {
                        let ratio = min(1.0, max(0.18, Double(ms) / Double(maxLatency)))
                        let color: Color = ms < 150 ? Theme.accentGreen : (ms < 400 ? Theme.accentAmber : Theme.accentRed)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(color.opacity(0.85))
                            .frame(width: barWidth, height: geo.size.height * ratio)
                    } else {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Theme.accentRed.opacity(0.9))
                            .frame(width: barWidth, height: geo.size.height * 0.9)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
    }
}
