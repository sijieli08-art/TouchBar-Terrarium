//
//  PixelWorldStudio.swift
//  TouchBar-Terrarium — Big-Screen Native macOS Control Studio for the Touch Bar Pixel World
//

import Cocoa
import Combine
import SwiftUI

// MARK: - Persistent World Settings (shared live between Studio UI & Touch Bar)

struct PixelWorldSettings: Codable, Equatable {
    var themeMode: String = "auto"                  // "auto" or PWTheme rawValue
    var manualThemeSetAt: Double = 0                // epoch seconds when manual theme was chosen
    var manualThemeRevertMode: String = "nextDay"   // "nextDay", "fourHours", "never"
    var overlayWeatherOnHolidays: Bool = true       // show real rain/snow alongside festival effects
    var weatherCity: String = "Guangzhou"
    var gaugeStyle: String = "tachometer"           // "tachometer" or "valve"
    var gaugeSensitivity: String = "balanced"       // "sensitive", "balanced", "strict"
    var musicModeEnabled: Bool = true
    var musicAppsOnly: Bool = true                  // exclude video/browser apps; dedicated music players only
    var fingerWindEnabled: Bool = true
    var doubleTapFireworksEnabled: Bool = true
    var doubleTapEffect: String = "random"          // "random", "firework", "bubbles", "meteor", "flower"
    var guestCameoEnabled: Bool = true
    var guestIntervalMinutes: Int = 30              // 15, 30, or 60

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        themeMode = try c.decodeIfPresent(String.self, forKey: .themeMode) ?? "auto"
        manualThemeSetAt = try c.decodeIfPresent(Double.self, forKey: .manualThemeSetAt) ?? 0
        manualThemeRevertMode = try c.decodeIfPresent(String.self, forKey: .manualThemeRevertMode) ?? "nextDay"
        overlayWeatherOnHolidays = try c.decodeIfPresent(Bool.self, forKey: .overlayWeatherOnHolidays) ?? true
        weatherCity = try c.decodeIfPresent(String.self, forKey: .weatherCity) ?? "Guangzhou"
        gaugeStyle = try c.decodeIfPresent(String.self, forKey: .gaugeStyle) ?? "tachometer"
        gaugeSensitivity = try c.decodeIfPresent(String.self, forKey: .gaugeSensitivity) ?? "balanced"
        musicModeEnabled = try c.decodeIfPresent(Bool.self, forKey: .musicModeEnabled) ?? true
        musicAppsOnly = try c.decodeIfPresent(Bool.self, forKey: .musicAppsOnly) ?? true
        fingerWindEnabled = try c.decodeIfPresent(Bool.self, forKey: .fingerWindEnabled) ?? true
        doubleTapFireworksEnabled = try c.decodeIfPresent(Bool.self, forKey: .doubleTapFireworksEnabled) ?? true
        doubleTapEffect = try c.decodeIfPresent(String.self, forKey: .doubleTapEffect) ?? "random"
        guestCameoEnabled = try c.decodeIfPresent(Bool.self, forKey: .guestCameoEnabled) ?? true
        let rawInterval = try c.decodeIfPresent(Int.self, forKey: .guestIntervalMinutes) ?? 30
        guestIntervalMinutes = (rawInterval < 15) ? 30 : rawInterval
    }
}

// MARK: - Theme Catalog Metadata for Studio UI

struct PWThemeCatalogItem: Identifiable {
    let id: String
    let icon: String
    let title: String
    let subtitle: String
    let accentHex: UInt32
}

enum PWThemeCatalog {
    static let all: [PWThemeCatalogItem] = [
        PWThemeCatalogItem(id: "auto",       icon: "✨", title: "自动现实", subtitle: "节日 + 实时天气", accentHex: 0xDC7856),
        PWThemeCatalogItem(id: "default",    icon: "🌙", title: "极简默认", subtitle: "纯粹米白像素",   accentHex: 0xF5F2EB),
        PWThemeCatalogItem(id: "snow",       icon: "❄️", title: "冬日飘雪", subtitle: "针织帽 + 积雪",  accentHex: 0xCFE8FF),
        PWThemeCatalogItem(id: "sakura",     icon: "🌸", title: "樱花飞舞", subtitle: "樱花头饰 + 花瓣", accentHex: 0xFF8FA8),
        PWThemeCatalogItem(id: "rain",       icon: "🌧️", title: "阴雨滴落", subtitle: "雨丝 + 溅落水花", accentHex: 0x66B8FF),
        PWThemeCatalogItem(id: "new_year",   icon: "🎆", title: "跨年烟花", subtitle: "正圆精细烟花",   accentHex: 0xFFBA42),
        PWThemeCatalogItem(id: "cny",        icon: "🏮", title: "春节红金", subtitle: "瓜皮帽 + 飘雪烟花", accentHex: 0xE83E46),
        PWThemeCatalogItem(id: "christmas",  icon: "🎄", title: "圣诞雪夜", subtitle: "圣诞帽 + 飘雪",  accentHex: 0x52D681),
        PWThemeCatalogItem(id: "halloween",  icon: "🎃", title: "万圣之夜", subtitle: "女巫帽 + 鬼火",  accentHex: 0xFF8C24),
        PWThemeCatalogItem(id: "mid_autumn", icon: "🌕", title: "中秋满月", subtitle: "金黄满月 + 星空", accentHex: 0xFFBA42),
    ]

    static func displayName(for raw: String) -> String {
        all.first(where: { $0.id == raw })?.title ?? raw
    }
}

// MARK: - Live Shared Bridge (0ms in-process sync between Studio & PixelWorldView)

final class PixelWorldSharedBridge: ObservableObject {
    static let shared = PixelWorldSharedBridge()

    let avatarDir: URL
    let customGuestDir: URL
    private let configURL: URL

    @Published var settings: PixelWorldSettings

    // Live telemetry pushed by PixelWorldView (~1-2Hz)
    @Published var activeThemeRaw: String = "default"
    @Published var weatherOverlayRaw: String = ""
    @Published var weatherCondition: String = "读取中..."
    @Published var weatherTemp: String = "--"
    @Published var weatherLocation: String = "Guangzhou"
    @Published var cpuPct: Int = 0
    @Published var memPct: Int = 0
    @Published var thermalLabel: String = "正常"
    @Published var compositeLoadPct: Int = 20
    @Published var robotStatusText: String = "自由漫游中"
    @Published var isMusicPlaying: Bool = false
    @Published var isGuestVisiting: Bool = false
    @Published var guestStatusText: String = "等待下次串门"
    @Published var usingCustomGuestSprites: Bool = false
    @Published var keepRunRunning: Bool = false
    @Published var keepRunGuardActive: Bool = false
    @Published var keepRunClamshell: Bool = false
    @Published var keepRunRemaining: String = ""

    // Instant action hooks wired by PixelWorldView
    var onSettingsChanged: (() -> Void)?
    var onSummonGuest: (() -> Void)?
    var onDismissGuest: (() -> Void)?
    var onReloadCustomGuest: (() -> Void)?
    var onTriggerFirework: (() -> Void)?
    var onTossSnack: (() -> Void)?
    var onPetRobot: (() -> Void)?
    var onTestGaugeSteam: (() -> Void)?
    var onRefreshWeather: (() -> Void)?

    private init() {
        let base = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/KeepRun/avatar", isDirectory: true)
        self.avatarDir = base
        self.customGuestDir = base.appendingPathComponent("guest", isDirectory: true)
        self.configURL = base.appendingPathComponent("world_config.json")
        self.settings = Self.loadInitialSettings(avatarDir: base, configURL: base.appendingPathComponent("world_config.json"))
    }

    private static func loadInitialSettings(avatarDir: URL, configURL: URL) -> PixelWorldSettings {
        if let data = try? Data(contentsOf: configURL),
           let decoded = try? JSONDecoder().decode(PixelWorldSettings.self, from: data) {
            return decoded
        }
        var s = PixelWorldSettings()
        if let legacyTheme = try? String(contentsOf: avatarDir.appendingPathComponent("theme_mode.txt"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !legacyTheme.isEmpty {
            s.themeMode = legacyTheme
            if legacyTheme != "auto" {
                s.manualThemeSetAt = Date().timeIntervalSince1970
            }
        }
        if let legacyGauge = try? String(contentsOf: avatarDir.appendingPathComponent("gauge_style.txt"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !legacyGauge.isEmpty {
            s.gaugeStyle = legacyGauge
        }
        if let legacyCity = try? String(contentsOf: avatarDir.appendingPathComponent("weather_city.txt"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !legacyCity.isEmpty {
            s.weatherCity = legacyCity
        }
        return s
    }

    func updateSettings(_ mutate: (inout PixelWorldSettings) -> Void, notifyWorld: Bool = true) {
        var next = settings
        mutate(&next)
        if next != settings {
            settings = next
            persistSettings(next)
            if notifyWorld {
                onSettingsChanged?()
            }
        }
    }

    func selectTheme(_ mode: String, notifyWorld: Bool = true) {
        updateSettings({ s in
            s.themeMode = mode
            s.manualThemeSetAt = (mode == "auto") ? 0 : Date().timeIntervalSince1970
        }, notifyWorld: notifyWorld)
    }

    func saveWeatherCity(_ city: String) {
        let trimmed = city.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateSettings { $0.weatherCity = trimmed }
        onRefreshWeather?()
    }

    func persistSettings(_ s: PixelWorldSettings) {
        try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(s) {
            try? data.write(to: configURL, options: .atomic)
        }
        try? s.themeMode.write(to: avatarDir.appendingPathComponent("theme_mode.txt"), atomically: true, encoding: .utf8)
        try? s.gaugeStyle.write(to: avatarDir.appendingPathComponent("gauge_style.txt"), atomically: true, encoding: .utf8)
        try? s.weatherCity.write(to: avatarDir.appendingPathComponent("weather_city.txt"), atomically: true, encoding: .utf8)
    }

    func openKeepRunURL(_ urlString: String, background: Bool = true) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = background ? ["-g", urlString] : [urlString]
        try? task.run()
    }

    func openCustomGuestFolder() {
        try? FileManager.default.createDirectory(at: customGuestDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(customGuestDir)
    }

    func guestPreviewImage() -> NSImage? {
        let happy = customGuestDir.appendingPathComponent("happy_0.png")
        if FileManager.default.fileExists(atPath: happy.path), let img = NSImage(contentsOf: happy) {
            return img
        }
        let idle = customGuestDir.appendingPathComponent("idle_0.png")
        if FileManager.default.fileExists(atPath: idle.path), let img = NSImage(contentsOf: idle) {
            return img
        }
        return Self.makePixelCatPreviewImage()
    }

    /// Procedural crisp preview of the built-in Pixel Black Cat guest for the Studio card
    private static func makePixelCatPreviewImage() -> NSImage? {
        let w = 80, h = 80, s = 3
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let ox = 10, oy = 14
        func px(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ hex: UInt32) {
            let r = UInt8((hex >> 16) & 0xFF), g = UInt8((hex >> 8) & 0xFF), b = UInt8(hex & 0xFF)
            for yy in max(0, oy + y0 * s)..<min(h, oy + (y1 + 1) * s) {
                for xx in max(0, ox + x0 * s)..<min(w, ox + (x1 + 1) * s) {
                    let o = (yy * w + xx) * 4
                    bytes[o] = r; bytes[o + 1] = g; bytes[o + 2] = b; bytes[o + 3] = 255
                }
            }
        }
        px(1, 9, 2, 13, 0x474957); px(0, 6, 1, 9, 0x636678); px(1, 5, 2, 6, 0x474957); px(2, 12, 4, 14, 0x2B2C34)
        px(4, 9, 14, 15, 0x2B2C34); px(5, 8, 13, 9, 0x474957); px(4, 14, 14, 15, 0x1D1E24)
        px(5, 16, 7, 17, 0x474957); px(11, 16, 12, 17, 0xF5F2EB); px(14, 16, 15, 17, 0xF5F2EB)
        px(9, 10, 15, 10, 0xDC7856); px(13, 11, 14, 11, 0xFFBA42)
        px(8, 3, 18, 9, 0x2B2C34); px(9, 2, 17, 3, 0x474957); px(8, 2, 18, 2, 0x636678)
        px(8, 0, 10, 2, 0x474957); px(9, 1, 9, 2, 0xFF9CAD)
        px(16, 0, 18, 2, 0x474957); px(17, 1, 17, 2, 0xFF9CAD)
        px(10, 4, 11, 6, 0xFFCA4A); px(11, 5, 11, 6, 0x141214)
        px(15, 4, 16, 6, 0xFFCA4A); px(16, 5, 16, 6, 0x141214)
        px(13, 6, 14, 6, 0xFF9CAD); px(18, 6, 19, 6, 0x636678); px(18, 8, 19, 8, 0x636678)

        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData),
              let cg = CGImage(
                  width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
                  bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              ) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: w, height: h))
    }
}

// MARK: - Native macOS Window Controller

final class PixelWorldStudioWindowController: NSWindowController {
    static let shared = PixelWorldStudioWindowController()

    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 840, height: 690),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init(window: window)

        window.title = "TouchBar Terrarium — Pixel World Studio"
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(calibratedRed: 0.08, green: 0.08, blue: 0.09, alpha: 1.0)
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentMinSize = NSSize(width: 720, height: 560)
        window.setContentSize(NSSize(width: 840, height: 700))
        window.center()
        window.setFrameAutosaveName("PixelWorldStudioWindow")
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: PixelWorldStudioView(bridge: .shared))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) is not supported") }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}

// MARK: - SwiftUI Big-Screen Control Studio View

private extension Color {
    init(pwHex: UInt32, opacity: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((pwHex >> 16) & 0xFF) / 255.0,
            green: Double((pwHex >> 8) & 0xFF) / 255.0,
            blue: Double(pwHex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

private struct PixelWorldStudioView: View {
    @ObservedObject var bridge: PixelWorldSharedBridge
    @State private var cityDraft: String = ""

    private let bgColor = Color(pwHex: 0x121214)
    private let cardColor = Color(pwHex: 0x1B1A1D)
    private let borderColor = Color(pwHex: 0x2D2B30)
    private let cream = Color(pwHex: 0xF5F2EB)
    private let muted = Color(pwHex: 0x9B968E)
    private let accent = Color(pwHex: 0xDC7856)
    private let gold = Color(pwHex: 0xFFBA42)
    private let green = Color(pwHex: 0x52D681)
    private let danger = Color(pwHex: 0xFF5A5A)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerCard
                quickActionsCard
                themeAndWeatherCard
                guestCameoCard
                HStack(alignment: .top, spacing: 16) {
                    gaugeCard
                    interactionCard
                }
                keepRunFooterCard
            }
            .padding(20)
        }
        .background(bgColor)
        .foregroundColor(cream)
        .onAppear {
            cityDraft = bridge.settings.weatherCity
        }
    }

    // MARK: 1. Header & Live Telemetry

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(accent.opacity(0.22))
                        .frame(width: 44, height: 44)
                    Text("🤖")
                        .font(.system(size: 24))
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("TouchBar Terrarium")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundColor(cream)
                        statusPill("在线同步", color: green)
                    }
                    Text("大屏掌控你的 Touch Bar 像素微缩生态缸 · 所有设置 0 延迟实时生效")
                        .font(.system(size: 12))
                        .foregroundColor(muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(bridge.weatherLocation) · \(bridge.weatherTemp)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(cream)
                    Text(bridge.weatherCondition)
                        .font(.system(size: 11))
                        .foregroundColor(muted)
                }
            }

            Divider().background(borderColor)

            HStack(spacing: 12) {
                metricBadge(title: "当前主题", value: activeThemeDisplay, highlight: accent)
                metricBadge(title: "小机器人", value: bridge.robotStatusText, highlight: bridge.isMusicPlaying ? gold : cream)
                metricBadge(title: "音乐耳麦", value: bridge.isMusicPlaying ? "听歌摇头中" : "未在听歌", highlight: bridge.isMusicPlaying ? gold : muted)
                metricBadge(title: "串门伙伴", value: bridge.guestStatusText, highlight: bridge.isGuestVisiting ? gold : muted)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("右侧蒸汽表实时负载")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(muted)
                    Spacer()
                    Text("CPU \(bridge.cpuPct)%  ·  内存 \(bridge.memPct)%  ·  温度 \(bridge.thermalLabel)  ·  综合 \(bridge.compositeLoadPct)%")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(loadColor(bridge.compositeLoadPct))
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.white.opacity(0.08))
                        RoundedRectangle(cornerRadius: 4)
                            .fill(loadColor(bridge.compositeLoadPct))
                            .frame(width: max(6, geo.size.width * CGFloat(min(100, max(0, bridge.compositeLoadPct))) / 100.0))
                    }
                }
                .frame(height: 8)
            }
        }
        .padding(16)
        .background(cardColor)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        .cornerRadius(14)
    }

    private var activeThemeDisplay: String {
        let base = PWThemeCatalog.displayName(for: bridge.activeThemeRaw)
        if !bridge.weatherOverlayRaw.isEmpty {
            let over = bridge.weatherOverlayRaw == "rain" ? "+真雨" : "+真雪"
            return "\(base) \(over)"
        }
        return bridge.settings.themeMode == "auto" ? "\(base) (AUTO)" : base
    }

    private func loadColor(_ pct: Int) -> Color {
        let redT: Int
        switch bridge.settings.gaugeSensitivity {
        case "sensitive": redT = 62
        case "strict":    redT = 82
        default:          redT = 72
        }
        if pct >= redT { return danger }
        if pct >= redT - 20 { return gold }
        return cream
    }

    // MARK: 2. Instant Live Controls

    private var quickActionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("⚡ 实时遥控 Touch Bar", subtitle: "点击立刻在 Touch Bar 上触发互动")
            HStack(spacing: 10) {
                actionButton(
                    icon: bridge.isGuestVisiting ? "👋" : "🐈‍⬛",
                    title: bridge.isGuestVisiting ? "送小伙伴回去" : "请小黑猫串门",
                    tint: gold
                ) {
                    if bridge.isGuestVisiting {
                        bridge.onDismissGuest?()
                    } else {
                        bridge.onSummonGuest?()
                    }
                }
                actionButton(icon: "🎇", title: "触发舞台彩蛋", tint: Color(pwHex: 0xFF8FA8)) {
                    bridge.onTriggerFirework?()
                }
                actionButton(icon: "🍬", title: "抛随机零食", tint: green) {
                    bridge.onTossSnack?()
                }
                actionButton(icon: "💨", title: "表盘冒蒸汽", tint: danger) {
                    bridge.onTestGaugeSteam?()
                }
                actionButton(icon: "🧡", title: "摸摸机器人", tint: accent) {
                    bridge.onPetRobot?()
                }
            }
        }
        .padding(16)
        .background(cardColor)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        .cornerRadius(14)
    }

    // MARK: 3. Themes & Real-World Weather Rules

    private var themeAndWeatherCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("🎨 主题、季节与实时天气联动", subtitle: "大屏直观切换，支持节日叠加真天气")

            let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 5)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(PWThemeCatalog.all) { item in
                    let isSelected = bridge.settings.themeMode == item.id
                    let isResolvedActive = (bridge.settings.themeMode == "auto" && bridge.activeThemeRaw == item.id)
                    Button(action: {
                        bridge.selectTheme(item.id)
                    }) {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item.icon)
                                    .font(.system(size: 18))
                                Spacer()
                                if isSelected {
                                    Circle()
                                        .fill(accent)
                                        .frame(width: 8, height: 8)
                                } else if isResolvedActive {
                                    Text("生效")
                                        .font(.system(size: 9, weight: .bold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Color(pwHex: item.accentHex, opacity: 0.25))
                                        .foregroundColor(Color(pwHex: item.accentHex))
                                        .cornerRadius(4)
                                }
                            }
                            Text(item.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(cream)
                                .lineLimit(1)
                            Text(item.subtitle)
                                .font(.system(size: 10))
                                .foregroundColor(muted)
                                .lineLimit(1)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(isSelected ? accent.opacity(0.18) : Color.white.opacity(0.04))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(isSelected ? accent : borderColor, lineWidth: isSelected ? 1.5 : 1)
                        )
                        .cornerRadius(10)
                        .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider().background(borderColor)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Text("手动选主题后自动回正：")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(cream)
                    Picker("", selection: Binding(
                        get: { bridge.settings.manualThemeRevertMode },
                        set: { val in bridge.updateSettings { $0.manualThemeRevertMode = val } }
                    )) {
                        Text("次日凌晨自动回 AUTO（推荐）").tag("nextDay")
                        Text("4 小时后自动回 AUTO").tag("fourHours")
                        Text("永久锁定直到手动切换").tag("never")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Toggle(isOn: Binding(
                    get: { bridge.settings.overlayWeatherOnHolidays },
                    set: { val in bridge.updateSettings { $0.overlayWeatherOnHolidays = val } }
                )) {
                    Text("AUTO 节日叠加真实天气（例如跨年外面真下雨时，同时保留雨丝 + 跨年烟花）")
                        .font(.system(size: 12))
                        .foregroundColor(cream)
                }
                .toggleStyle(.switch)

                HStack(spacing: 10) {
                    Text("实时天气城市：")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(cream)
                    TextField("Guangzhou", text: $cityDraft)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 170)
                        .onSubmit { bridge.saveWeatherCity(cityDraft) }
                    Button("保存并立即刷新天气") {
                        bridge.saveWeatherCity(cityDraft)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                    Spacer()
                    Text("当前：\(bridge.weatherCondition) \(bridge.weatherTemp)")
                        .font(.system(size: 11))
                        .foregroundColor(muted)
                }
            }
        }
        .padding(16)
        .background(cardColor)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        .cornerRadius(14)
    }

    // MARK: 4. Guest Cameo Card (Built-in Pixel Black Cat + Custom PNG Support!)

    private var guestCameoCard: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black)
                    .frame(width: 72, height: 72)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(gold.opacity(0.42), lineWidth: 1))
                if let img = bridge.guestPreviewImage() {
                    Image(nsImage: img)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 62, height: 62)
                } else {
                    Text("🐈‍⬛")
                        .font(.system(size: 32))
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(bridge.usingCustomGuestSprites ? "✨ 串门小伙伴（自定义 PNG 精灵）" : "🐈‍⬛ 串门小伙伴：像素小黑猫（内置原创）")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(cream)
                    statusPill(bridge.guestStatusText, color: bridge.isGuestVisiting ? gold : muted)
                    Spacer()
                }
                Text("定时从 Touch Bar 边缘走来陪小机器人玩耍（轻点会开心冒爱心）；也可往自定义目录放入 idle_0..3.png / happy_0..1.png 换成任意自定义角色。")
                    .font(.system(size: 11.5))
                    .foregroundColor(muted)
                HStack(spacing: 12) {
                    Toggle("定时自动串门", isOn: Binding(
                        get: { bridge.settings.guestCameoEnabled },
                        set: { val in bridge.updateSettings { $0.guestCameoEnabled = val } }
                    ))
                    .toggleStyle(.switch)
                    .font(.system(size: 12))

                    Picker("频率", selection: Binding(
                        get: { bridge.settings.guestIntervalMinutes },
                        set: { val in bridge.updateSettings { $0.guestIntervalMinutes = val } }
                    )) {
                        Text("每 15 分钟").tag(15)
                        Text("每 30 分钟").tag(30)
                        Text("每 60 分钟").tag(60)
                    }
                    .frame(width: 130)
                    .disabled(!bridge.settings.guestCameoEnabled)

                    Button("自定义目录") {
                        bridge.openCustomGuestFolder()
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    Button(bridge.isGuestVisiting ? "送它先回去" : "🐈‍⬛ 立刻请它来串门") {
                        if bridge.isGuestVisiting {
                            bridge.onDismissGuest?()
                        } else {
                            bridge.onSummonGuest?()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                }
            }
        }
        .padding(16)
        .background(cardColor)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        .cornerRadius(14)
    }

    // MARK: 5. Gauge & Interaction Cards

    private var gaugeCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            sectionHeader("⚙️ 右侧综合负载蒸汽表", subtitle: "满载红针跳动 + 冒白蒸汽")
            Picker("造型", selection: Binding(
                get: { bridge.settings.gaugeStyle },
                set: { val in bridge.updateSettings { $0.gaugeStyle = val } }
            )) {
                Text("半圈加速仪表盘").tag("tachometer")
                Text("复古圆形气压阀").tag("valve")
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(spacing: 8) {
                Text("飙红灵敏度：")
                    .font(.system(size: 11.5))
                    .foregroundColor(muted)
                Picker("灵敏度", selection: Binding(
                    get: { bridge.settings.gaugeSensitivity },
                    set: { val in bridge.updateSettings { $0.gaugeSensitivity = val } }
                )) {
                    Text("灵敏").tag("sensitive")
                    Text("标准").tag("balanced")
                    Text("严格").tag("strict")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            HStack {
                Text("Touch Bar 单击看数 · 双击试蒸汽 · 长按切造型")
                    .font(.system(size: 10.5))
                    .foregroundColor(muted)
                Spacer()
                Button("💨 试满载") {
                    bridge.onTestGaugeSteam?()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardColor)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        .cornerRadius(14)
    }

    private var interactionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("🎧 音律舞台与指尖交互", subtitle: "精细开关每项体验")

            Toggle("听歌自动戴耳机左右晃头 + 音律条", isOn: Binding(
                get: { bridge.settings.musicModeEnabled },
                set: { val in bridge.updateSettings { $0.musicModeEnabled = val } }
            ))
            .toggleStyle(.switch)
            .font(.system(size: 12))

            if bridge.settings.musicModeEnabled {
                Picker("音源范围", selection: Binding(
                    get: { bridge.settings.musicAppsOnly },
                    set: { val in bridge.updateSettings { $0.musicAppsOnly = val } }
                )) {
                    Text("仅纯音乐软件（屏蔽 B 站/YouTube）").tag(true)
                    Text("全部系统音频").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            HStack(spacing: 16) {
                Toggle("指尖局部刮风", isOn: Binding(
                    get: { bridge.settings.fingerWindEnabled },
                    set: { val in bridge.updateSettings { $0.fingerWindEnabled = val } }
                ))
                .toggleStyle(.switch)
                .font(.system(size: 12))

                Toggle("双击舞台彩蛋", isOn: Binding(
                    get: { bridge.settings.doubleTapFireworksEnabled },
                    set: { val in bridge.updateSettings { $0.doubleTapFireworksEnabled = val } }
                ))
                .toggleStyle(.switch)
                .font(.system(size: 12))
            }

            if bridge.settings.doubleTapFireworksEnabled {
                Picker("双击彩蛋", selection: Binding(
                    get: { bridge.settings.doubleTapEffect },
                    set: { val in bridge.updateSettings { $0.doubleTapEffect = val } }
                )) {
                    Text("🎲 随机").tag("random")
                    Text("🎆 烟花").tag("firework")
                    Text("🫧 泡泡").tag("bubbles")
                    Text("🌠 流星").tag("meteor")
                    Text("🌷 小花").tag("flower")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardColor)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        .cornerRadius(14)
    }

    // MARK: 6. KeepRun Integration Footer

    private var keepRunFooterCard: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Circle()
                    .fill(bridge.keepRunGuardActive ? gold : (bridge.keepRunRunning ? green : muted))
                    .frame(width: 9, height: 9)
                Text("KeepRun 防休眠")
                    .font(.system(size: 13, weight: .semibold))
                Text(keepRunStatusSummary)
                    .font(.system(size: 12))
                    .foregroundColor(muted)
            }
            Spacer()
            Button(bridge.keepRunGuardActive ? "停止守护" : "开启防休眠") {
                bridge.openKeepRunURL("keeprun://toggle")
            }
            .buttonStyle(.borderedProminent)
            .tint(bridge.keepRunGuardActive ? gold : accent)

            Button("1H") { bridge.openKeepRunURL("keeprun://timer/60") }.buttonStyle(.bordered)
            Button("2H") { bridge.openKeepRunURL("keeprun://timer/120") }.buttonStyle(.bordered)
            Button("4H") { bridge.openKeepRunURL("keeprun://timer/240") }.buttonStyle(.bordered)
            Button(bridge.keepRunClamshell ? "合盖已开" : "合盖保护") {
                bridge.openKeepRunURL("keeprun://clamshell/toggle", background: false)
            }
            .buttonStyle(.bordered)
            Button("KeepRun 主面板") {
                bridge.openKeepRunURL("keeprun://panel", background: false)
            }
            .buttonStyle(.bordered)
        }
        .padding(14)
        .background(cardColor)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        .cornerRadius(14)
    }

    private var keepRunStatusSummary: String {
        if !bridge.keepRunRunning { return "未启动" }
        if bridge.keepRunClamshell {
            return bridge.keepRunRemaining.isEmpty ? "合盖防休眠中" : "合盖守护 · \(bridge.keepRunRemaining)"
        }
        if bridge.keepRunGuardActive {
            return bridge.keepRunRemaining.isEmpty ? "常驻守护中" : "守护剩余 \(bridge.keepRunRemaining)"
        }
        return "待机就绪"
    }

    // MARK: Small UI Helpers

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(cream)
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundColor(muted)
            Spacer()
        }
    }

    private func statusPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.18))
            .foregroundColor(color)
            .cornerRadius(6)
    }

    private func metricBadge(title: String, value: String, highlight: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10))
                .foregroundColor(muted)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(highlight)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.04))
        .cornerRadius(8)
    }

    private func actionButton(icon: String, title: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(icon)
                    .font(.system(size: 14))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(cream)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(tint.opacity(0.16))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(tint.opacity(0.42), lineWidth: 1))
            .cornerRadius(9)
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
    }
}
