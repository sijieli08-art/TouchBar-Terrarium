import SwiftUI

public struct PerformanceGuardCard: View {
    @ObservedObject public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var perf: PerformanceGuardModule { appState.performanceGuard }
    private var snap: PerformanceSnapshot { perf.snapshot }

    private var busyColor: Color {
        switch snap.busyness {
        case .idle: return Theme.accentGreen
        case .light: return Color.teal
        case .busy: return Theme.accentBlue
        case .heavy: return Theme.accentAmber
        case .overloaded: return Theme.accentRed
        }
    }

    private var cpuBarColor: Color {
        if snap.cpuTotalPercent >= 85 { return Theme.accentRed }
        if snap.cpuTotalPercent >= 60 { return Theme.accentAmber }
        if snap.cpuTotalPercent >= 30 { return Theme.accentBlue }
        return Theme.accentGreen
    }

    private var memBarColor: Color {
        switch snap.memoryPressure {
        case .critical: return Theme.accentRed
        case .warning: return Theme.accentAmber
        case .normal: return snap.memoryUsedRatio > 0.85 ? Theme.accentBlue : Theme.accentGreen
        }
    }

    private var thermalColor: Color {
        switch snap.thermalLevel {
        case .nominal: return Theme.accentGreen
        case .fair: return Theme.accentBlue
        case .serious: return Theme.accentAmber
        case .critical: return Theme.accentRed
        }
    }

    private var cpuPlainTag: String {
        if snap.cpuTotalPercent >= 85 { return "快拉满了" }
        if snap.cpuTotalPercent >= 60 { return "非常忙" }
        if snap.cpuTotalPercent >= 30 { return "干活中" }
        if snap.cpuTotalPercent >= 12 { return "轻度运转" }
        return "空闲中"
    }

    private var isNetworkActive: Bool {
        max(snap.downloadBytesPerSec, snap.uploadBytesPerSec) >= 256 * 1024 // >= 256 KB/s
    }

    private var netPlainTag: String {
        let maxMB = max(snap.downloadBytesPerSec, snap.uploadBytesPerSec) / 1_048_576.0
        if maxMB >= 5 { return "高速传输中" }
        if maxMB >= 1 { return "正在传数据" }
        if isNetworkActive { return "少量流量" }
        return "当前安静"
    }

    private func plainActivityNote(for item: TopActivityItem) -> String {
        let cpuWord: String
        if item.normalizedCPUPercent >= 35 {
            cpuWord = "正在全力干活"
        } else if item.normalizedCPUPercent >= 12 {
            cpuWord = "正在干活"
        } else if item.normalizedCPUPercent >= 3 {
            cpuWord = "轻度活动中"
        } else {
            cpuWord = "后台开着"
        }

        if item.memoryMB >= 1024 {
            return String(format: "%@ · 占 %.1f GB 内存", cpuWord, item.memoryMB / 1024.0)
        }
        if item.memoryMB >= 400 {
            return String(format: "%@ · 占 %.0f MB 内存", cpuWord, item.memoryMB)
        }
        return cpuWord
    }

    public var body: some View {
        VStack(spacing: 10) {
            // 1. Plain-Language "Busy or Not" Verdict Card
            SectionCard(
                title: "电脑现在忙不忙",
                symbol: "waveform.path.ecg.rectangle",
                trailing: {
                    HStack(spacing: 6) {
                        StatusPill(
                            text: perf.isEnabled ? snap.busyness.chipLabel : "已暂停",
                            color: perf.isEnabled ? busyColor : .secondary
                        )
                        Button {
                            Task { await perf.sampleNow() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                        .disabled(perf.isSampling)
                        .help("刷新当前状态")
                    }
                }
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(busyColor.opacity(0.16))
                                .frame(width: 38, height: 38)
                            Image(systemName: snap.busyness.symbolName)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(busyColor)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(perf.isEnabled ? snap.headline : "实时监测已暂停")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(.primary)
                            Text(perf.isEnabled ? snap.plainExplanation : "打开下面的开关后，随时都能看清电脑现在忙不忙。")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    // 24-sample CPU Pulse Sparkline
                    CPUSparklineView(samples: perf.cpuHistory)
                        .frame(height: 30)
                }
            }

            // 2. Four Visual Resource Gauges (Plain Language First)
            SectionCard(title: "各项情况一览", symbol: "gauge.with.dots.needle.67percent") {
                VStack(spacing: 10) {
                    // Processor
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Label("处理器", systemImage: "cpu")
                                .font(.system(size: 11.5, weight: .medium))
                            Spacer()
                            Text(cpuPlainTag)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(cpuBarColor)
                        }
                        metricBar(ratio: snap.cpuTotalPercent / 100.0, color: cpuBarColor)
                    }

                    Divider()

                    // Memory
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Label("内存", systemImage: "memorychip")
                                .font(.system(size: 11.5, weight: .medium))
                            Spacer()
                            Text(snap.memoryPressure.label)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(memBarColor)
                            Text(String(format: "· %.1f/%.0f GB", snap.memoryUsedGB, snap.memoryTotalGB))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        metricBar(ratio: snap.memoryUsedRatio, color: memBarColor)
                    }

                    Divider()

                    // Network Activity & Thermal Row
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.up.arrow.down")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(isNetworkActive ? Theme.accentBlue : .secondary)
                                Text("网络传输")
                                    .font(.system(size: 11, weight: .medium))
                                Spacer()
                                Text(netPlainTag)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(isNetworkActive ? Theme.accentBlue : .secondary)
                            }
                            if isNetworkActive {
                                HStack(spacing: 8) {
                                    Text("下载 \(PerformanceVerdictEngine.formatThroughput(snap.downloadBytesPerSec))")
                                    Text("上传 \(PerformanceVerdictEngine.formatThroughput(snap.uploadBytesPerSec))")
                                }
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.primary)
                            } else {
                                Text("目前没有明显的下载或上传")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(0.035))
                        )

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Image(systemName: "thermometer.medium")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(thermalColor)
                                Text("机身温度")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            Text(snap.thermalLevel.displayLabel)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(thermalColor)
                        }
                        .padding(8)
                        .frame(width: 96, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(thermalColor.opacity(0.09))
                        )
                    }
                }
            }

            // 3. "Who is busy right now?" Top 5 Active Processes
            SectionCard(title: "现在是谁在忙？", symbol: "person.2.wave.2") {
                if snap.topActivities.isEmpty {
                    Text("当前没有明显在干活的程序，电脑很安静。")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    let allQuiet = (snap.topActivities.first?.normalizedCPUPercent ?? 0) < 3.0
                    VStack(alignment: .leading, spacing: 6) {
                        if allQuiet {
                            Text("现在没有卖力干活的程序，下面只是几个开在后台的应用：")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }

                        ForEach(snap.topActivities) { item in
                            let alreadyBound = appState.processGuard.boundProcesses.contains(where: { $0.pid == item.pid })
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(item.normalizedCPUPercent >= 20 ? Theme.accentAmber : (item.normalizedCPUPercent >= 5 ? Theme.accentBlue : Color.secondary.opacity(0.45)))
                                    .frame(width: 6.5, height: 6.5)

                                VStack(alignment: .leading, spacing: 1.5) {
                                    HStack(spacing: 5) {
                                        Text(item.friendlyName)
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .lineLimit(1)
                                        Text(item.roleHint)
                                            .font(.system(size: 9.5, weight: .medium))
                                            .padding(.horizontal, 4.5)
                                            .padding(.vertical, 1)
                                            .background(Color.primary.opacity(0.06))
                                            .foregroundStyle(.secondary)
                                            .clipShape(RoundedRectangle(cornerRadius: 3.5))
                                    }
                                    Text(plainActivityNote(for: item))
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if !item.isSystemProcess {
                                    if alreadyBound {
                                        Text("盯着中")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(Theme.accentGreen)
                                    } else if item.normalizedCPUPercent >= 3.0 {
                                        Button("盯着它") {
                                            let procInfo = RunningProcessInfo(
                                                pid: item.pid,
                                                name: item.processName,
                                                commandLine: item.commandLine,
                                                cpuPercent: item.rawCPUPercent,
                                                memoryMB: item.memoryMB,
                                                isLikelyTask: true
                                            )
                                            appState.processGuard.bind(process: procInfo)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .help("绑定这个任务：它跑完后自动关防休眠并提醒你")
                                    }
                                }
                            }
                            .padding(.vertical, 5)
                            .padding(.horizontal, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Color.primary.opacity(0.03))
                            )
                        }
                    }
                }
            }

            // 4. Monitor Toggle
            SectionCard(title: "监测开关", symbol: "slider.horizontal.3") {
                SettingToggleRow(
                    title: "实时监测电脑忙不忙",
                    subtitle: "持续关注电脑忙碌程度与活跃程序，随时看清是不是在干活",
                    symbol: "gauge.with.dots.needle.33percent",
                    isOn: Binding(
                        get: { appState.settingsStore.settings.performanceMonitorEnabled },
                        set: { appState.settingsStore.settings.performanceMonitorEnabled = $0 }
                    ),
                    onChange: { enabled in
                        perf.rescheduleTimer()
                        if enabled {
                            Task { await perf.sampleNow() }
                        }
                    }
                )
            }
        }
    }

    private func metricBar(ratio: Double, color: Color) -> some View {
        let clamped = min(1.0, max(0.0, ratio))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(color)
                    .frame(width: max(6, geo.size.width * CGFloat(clamped)))
            }
        }
        .frame(height: 7)
    }
}

private struct CPUSparklineView: View {
    let samples: [PerformanceSample]

    var body: some View {
        GeometryReader { geo in
            let slotCount = 24
            let spacing: CGFloat = 3
            let barWidth = max(4, (geo.size.width - spacing * CGFloat(slotCount - 1)) / CGFloat(slotCount))

            HStack(alignment: .bottom, spacing: spacing) {
                let paddedCount = max(0, slotCount - samples.count)
                ForEach(0..<paddedCount, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: barWidth, height: 5)
                }
                ForEach(samples) { sample in
                    let pct = min(100, max(0, sample.cpuPercent))
                    let ratio = max(0.14, pct / 100.0)
                    let color: Color = pct >= 80 ? Theme.accentRed : (pct >= 50 ? Theme.accentAmber : (pct >= 20 ? Theme.accentBlue : Theme.accentGreen))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color.opacity(0.85))
                        .frame(width: barWidth, height: geo.size.height * ratio)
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
