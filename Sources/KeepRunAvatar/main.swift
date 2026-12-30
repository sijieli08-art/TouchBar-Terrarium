import Foundation

/// Ultra-fast (<2ms) native CLI called by MTMR `shellScriptTitledButton`
/// to drive the unified Minimal Cream (Style A) pixel Touch Bar with:
/// - Antigravity lifecycle hooks + KeepRun guard status
/// - 8 modular pixel themes (Default, Snow, Sakura, Rain, CNY, Christmas, Halloween, Mid-Autumn)
/// - Automatic holiday calendar + non-blocking live weather (`wttr.in` cached 20 min) + seasonal fallback
/// - Random pixel snack basket with theme-exclusive seasonal/festival snacks!
///
/// Usage:
///   keeprun-avatar                  -> Center pixel robot JSON
///   keeprun-avatar --status         -> Left KeepRun pixel status JSON
///   keeprun-avatar --snack          -> Random pixel snack basket JSON
///   keeprun-avatar --feed           -> Feeds current snack & refreshes basket
///   keeprun-avatar --reroll         -> Rerolls snack basket without feeding
///   keeprun-avatar --pet            -> Triggers 5s happy "petted" reaction
///   keeprun-avatar --theme <name>   -> Sets theme: auto | default | snow | sakura | rain | cny | christmas | halloween | mid_autumn
///   keeprun-avatar --weather-fetch  -> Refreshes local weather cache (invoked lazily in background)
///   keeprun-avatar --info           -> Prints resolved theme, weather cache, and snack for debugging
struct KeepRunStatus: Decodable {
    let running: Bool?
    let sleepActive: Bool?
    let clamshellActive: Bool?
    let remainingText: String?
    let networkState: String?
    let batteryPercent: Int?
    let isAC: Bool?
    let boundProcessCount: Int?
    let agentMood: String?
}

struct AgentHookState: Decodable {
    let state: String?
    let event: String?
    let updatedAt: Double?
}

struct FeedState: Codable {
    let snackID: String
    let until: Double
}

struct WeatherCache: Codable {
    let condition: String
    let temp: String
    let location: String
    let fetchedAt: Double
}

struct MTMRImageSource: Encodable {
    let filePath: String
}

struct MTMRScriptResult: Encodable {
    let title: String
    let image: MTMRImageSource
}

enum AvatarMood: String {
    case idle
    case working
    case eating
    case sleep
    case happy
    case alert
}

enum AvatarTheme: String, CaseIterable {
    case normal     = "default"
    case snow       = "snow"
    case sakura     = "sakura"
    case rain       = "rain"
    case cny        = "cny"
    case christmas  = "christmas"
    case halloween  = "halloween"
    case midAutumn  = "mid_autumn"

    var exclusiveSnack: PixelSnack? {
        switch self {
        case .normal:     return nil
        case .snow:       return .cocoa
        case .sakura:     return .daifuku
        case .rain:       return .tea
        case .cny:        return .dumpling
        case .christmas:  return .ginger
        case .halloween:  return .pumpkin
        case .midAutumn:  return .mooncake
        }
    }
}

enum PixelSnack: String, CaseIterable {
    // 5 Core Snacks
    case battery
    case chip
    case dango
    case mochi
    case cake

    // 7 Seasonal / Weather / Festival Exclusive Snacks
    case cocoa
    case daifuku
    case tea
    case dumpling
    case ginger
    case pumpkin
    case mooncake

    static let coreSnacks: [PixelSnack] = [.battery, .chip, .dango, .mochi, .cake]

    var fileName: String { "\(rawValue).png" }

    var reactionLabel: String {
        switch self {
        case .battery:  return "\u{001B}[92mCHARGED!\u{001B}[0m"
        case .chip:     return "\u{001B}[33m+TOKENS\u{001B}[0m"
        case .dango:    return "\u{001B}[95mYUMMY ♥\u{001B}[0m"
        case .mochi:    return "\u{001B}[95mSOFT ♥\u{001B}[0m"
        case .cake:     return "\u{001B}[95mSWEET ♥\u{001B}[0m"
        case .cocoa:    return "\u{001B}[33mWARM ♥\u{001B}[0m"
        case .daifuku:  return "\u{001B}[95mSAKURA ♥\u{001B}[0m"
        case .tea:      return "\u{001B}[92mCOZY ♥\u{001B}[0m"
        case .dumpling: return "\u{001B}[33mFORTUNE!\u{001B}[0m"
        case .ginger:   return "\u{001B}[33mMERRY ♥\u{001B}[0m"
        case .pumpkin:  return "\u{001B}[33mSPOOKY!\u{001B}[0m"
        case .mooncake: return "\u{001B}[33mFULL MOON\u{001B}[0m"
        }
    }
}

@main
struct KeepRunAvatarCLI {
    static var supportDir: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/KeepRun", isDirectory: true)
    }

    static var avatarDir: URL { supportDir.appendingPathComponent("avatar", isDirectory: true) }
    static var framesDir: URL { avatarDir.appendingPathComponent("frames", isDirectory: true) }
    static var iconsDir: URL  { avatarDir.appendingPathComponent("icons", isDirectory: true) }
    static var snacksDir: URL { avatarDir.appendingPathComponent("snacks", isDirectory: true) }

    static var keepRunStatusURL: URL { supportDir.appendingPathComponent("status.json") }
    static var agentStateURL: URL    { avatarDir.appendingPathComponent("agent_state.json") }
    static var petUntilURL: URL      { avatarDir.appendingPathComponent("pet_until.txt") }
    static var currentSnackURL: URL  { avatarDir.appendingPathComponent("current_snack.txt") }
    static var feedStateURL: URL     { avatarDir.appendingPathComponent("feed_state.json") }
    static var themeModeURL: URL     { avatarDir.appendingPathComponent("theme_mode.txt") }
    static var weatherCityURL: URL   { avatarDir.appendingPathComponent("weather_city.txt") }
    static var weatherCacheURL: URL  { avatarDir.appendingPathComponent("weather_cache.json") }
    static var weatherLockURL: URL   { avatarDir.appendingPathComponent("weather_fetching.lock") }
    static var overrideMoodURL: URL  { avatarDir.appendingPathComponent("mood_override.txt") }

    static let ansiAmber  = "\u{001B}[33m"
    static let ansiPink   = "\u{001B}[95m"
    static let ansiRed    = "\u{001B}[91m"
    static let ansiBlue   = "\u{001B}[94m"
    static let ansiCyan   = "\u{001B}[96m"
    static let ansiWhite  = "\u{001B}[97m"
    static let ansiMuted  = "\u{001B}[90m"
    static let ansiPurple = "\u{001B}[35m"
    static let ansiReset  = "\u{001B}[0m"

    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        switch args.first {
        case "--status":
            emitKeepRunStatusButton()
        case "--snack":
            emitSnackBasketButton()
        case "--ambient":
            let side = args.count >= 2 ? args[1] : "left"
            emitAmbientStrip(side: side)
        case "--feed":
            feedCurrentSnack()
        case "--reroll":
            _ = pickNextRandomSnack(excluding: getCurrentSnack())
        case "--pet":
            triggerPet()
        case "--theme":
            if args.count >= 2 { setThemeMode(args[1]) }
        case "--city":
            if args.count >= 2 { setWeatherCity(args[1]) }
        case "--weather-fetch":
            fetchWeatherSync()
        case "--info":
            printDebugInfo()
        case "--mood":
            if args.count >= 2 { setOverrideMood(args[1]) }
        default:
            emitCurrentRobotFrame()
        }
    }

    // MARK: - Theme Resolution (Holidays -> Live Weather -> Season -> Default)

    static func readThemeMode() -> String {
        guard let raw = try? String(contentsOf: themeModeURL, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
              !raw.isEmpty else {
            return "auto"
        }
        return raw
    }

    static func setThemeMode(_ raw: String) {
        let mode = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
        if mode == "auto" {
            try? "auto".write(to: themeModeURL, atomically: true, encoding: .utf8)
            spawnWeatherRefreshIfStale(force: true)
        } else if let chosen = AvatarTheme(rawValue: mode) {
            try? chosen.rawValue.write(to: themeModeURL, atomically: true, encoding: .utf8)
            // Showcase the theme's exclusive snack immediately when switching manually!
            if let special = chosen.exclusiveSnack {
                try? special.rawValue.write(to: currentSnackURL, atomically: true, encoding: .utf8)
            } else {
                _ = pickNextRandomSnack(excluding: nil)
            }
        }
    }

    static func resolveActiveTheme(now: Date = Date()) -> AvatarTheme {
        let mode = readThemeMode()
        if mode != "auto", let forced = AvatarTheme(rawValue: mode) {
            return forced
        }

        // 1. Holidays (Lunar CNY & Mid-Autumn 2025-2030, plus Christmas & Halloween)
        if let holiday = detectHolidayTheme(date: now) {
            return holiday
        }

        // 2. Live Local Weather (cached 20 minutes; non-blocking background refresh)
        spawnWeatherRefreshIfStale(force: false)
        if let cache = readJSON(WeatherCache.self, from: weatherCacheURL) {
            let cond = cache.condition.lowercased()
            if cond.contains("snow") || cond.contains("sleet") || cond.contains("blizzard") || cond.contains("ice") {
                return .snow
            }
            if cond.contains("rain") || cond.contains("drizzle") || cond.contains("shower") || cond.contains("storm") || cond.contains("thunder") {
                return .rain
            }
        }

        // 3. Seasonal fallback (Sakura season: March 15 – April 30)
        let cal = Calendar.current
        let month = cal.component(.month, from: now)
        let day = cal.component(.day, from: now)
        if (month == 3 && day >= 15) || month == 4 {
            return .sakura
        }

        return .normal
    }

    static func detectHolidayTheme(date: Date) -> AvatarTheme? {
        let cal = Calendar.current
        let y = cal.component(.year, from: date)
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        let md = m * 100 + d

        // Western fixed holidays
        if md >= 1222 && md <= 1226 { return .christmas }
        if (md >= 1029 && md <= 1031) || md == 1101 { return .halloween }

        // Lunar New Year (CNY: Eve through Day 5)
        let cnyStartByYear: [Int: (Int, Int)] = [
            2025: (1, 29), 2026: (2, 17), 2027: (2, 6),
            2028: (1, 26), 2029: (2, 13), 2030: (2, 3)
        ]
        if let (cm, cd) = cnyStartByYear[y],
           let cnyDate = cal.date(from: DateComponents(year: y, month: cm, day: cd)) {
            let diff = cal.dateComponents([.day], from: cnyDate, to: date).day ?? 99
            if diff >= -1 && diff <= 5 { return .cny }
        }

        // Mid-Autumn Festival (Eve through Day+1)
        let midAutumnByYear: [Int: (Int, Int)] = [
            2025: (10, 6), 2026: (9, 25), 2027: (9, 15),
            2028: (10, 3), 2029: (9, 22), 2030: (9, 12)
        ]
        if let (mm, mdDay) = midAutumnByYear[y],
           let midDate = cal.date(from: DateComponents(year: y, month: mm, day: mdDay)) {
            let diff = cal.dateComponents([.day], from: midDate, to: date).day ?? 99
            if diff >= -1 && diff <= 1 { return .midAutumn }
        }

        return nil
    }

    // MARK: - Background Non-Blocking Live Weather (`wttr.in`)

    static func spawnWeatherRefreshIfStale(force: Bool) {
        let now = Date().timeIntervalSince1970
        if !force, let cache = readJSON(WeatherCache.self, from: weatherCacheURL), (now - cache.fetchedAt) < 1200 {
            return
        }
        // Debounce concurrent fetches via 60s lock timestamp
        if !force,
           let lockStr = try? String(contentsOf: weatherLockURL, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines),
           let lockTime = Double(lockStr),
           (now - lockTime) < 60 {
            return
        }
        try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
        try? String(format: "%.0f", now).write(to: weatherLockURL, atomically: true, encoding: .utf8)

        let exePath = CommandLine.arguments[0]
        let task = Process()
        task.executableURL = URL(fileURLWithPath: exePath)
        task.arguments = ["--weather-fetch"]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run() // returns immediately without blocking!
    }

    static func readWeatherCity() -> String {
        if let raw = try? String(contentsOf: weatherCityURL, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty {
            return raw
        }
        return "Guangzhou"
    }

    static func setWeatherCity(_ city: String) {
        let cleaned = city.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
        try? cleaned.write(to: weatherCityURL, atomically: true, encoding: .utf8)
        fetchWeatherSync()
    }

    static func fetchWeatherSync() {
        let city = readWeatherCity().addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "Guangzhou"
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
        task.arguments = ["-s", "--max-time", "5", "https://wttr.in/\(city)?format=%C|%t|%l"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice

        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            guard task.terminationStatus == 0,
                  let text = String(data: data, encoding: .utf8)?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                return
            }
            let parts = text.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            let cache = WeatherCache(
                condition: parts.indices.contains(0) ? parts[0] : text,
                temp: parts.indices.contains(1) ? parts[1] : "",
                location: parts.indices.contains(2) ? parts[2] : "",
                fetchedAt: Date().timeIntervalSince1970
            )
            try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
            if let encoded = try? JSONEncoder().encode(cache) {
                try? encoded.write(to: weatherCacheURL, options: .atomic)
            }
        } catch {
            // Silently ignore offline/timeout errors
        }
    }

    static func printDebugInfo() {
        let mode = readThemeMode()
        let active = resolveActiveTheme()
        let snack = getCurrentSnack()
        let weather = readJSON(WeatherCache.self, from: weatherCacheURL)
        print("themeMode=\(mode) activeTheme=\(active.rawValue) currentSnack=\(snack.rawValue) weather=\(weather?.condition ?? "none") (\(weather?.temp ?? ""), \(weather?.location ?? ""))")
    }

    // MARK: - Full-Touch-Bar Ambient Weather & Festival Particle Strips
    // Uses Unicode Braille 2x4 pixel matrices (U+2800..U+28FF) + crisp ANSI colors
    // to animate true 4-vertical-row falling rain, drifting snow, sakura petals,
    // CNY snow+sparks, Halloween wisps, and Mid-Autumn starlight across the ENTIRE Touch Bar!

    static func emitAmbientStrip(side: String) {
        let theme = resolveActiveTheme()
        let cols = 22
        let blank = String(repeating: "\u{2800}", count: cols) // empty Braille cells preserve exact alignment

        guard theme != .normal else {
            print(blank)
            return
        }

        let now = Date().timeIntervalSince1970
        let seedOffset = (side == "right") ? 137 : 19

        // Braille bit mapping for (dx: 0..1, dy: 0..3):
        let leftBits:  [UInt32] = [0x01, 0x02, 0x04, 0x40]
        let rightBits: [UInt32] = [0x08, 0x10, 0x20, 0x80]

        func braille(_ mask: UInt32) -> String {
            String(UnicodeScalar(0x2800 + mask)!)
        }

        // Organic pseudo-random per-column hash so particles spread evenly across the full bar
        func colHash(_ c: Int, salt: Int = 0) -> Int {
            var x = (c &* 2654435761) ^ ((seedOffset + salt) &* 2246822519)
            x ^= (x >> 13)
            x = x &* 3266489917
            x ^= (x >> 16)
            return abs(x)
        }

        var out = ""
        switch theme {
        case .rain:
            // Organic falling diagonal rain streaks evenly spread across all 22 columns!
            let tick = Int(now * 4.2)
            for c in 0..<cols {
                let h = colHash(c)
                if h % 2 == 0 {
                    let phase = (tick + (h % 7)) % 6
                    let color = (h % 4 == 0) ? ansiCyan : ansiBlue
                    switch phase {
                    case 0: out += "\(color)\(braille(rightBits[0]))\(ansiReset)"
                    case 1: out += "\(color)\(braille(rightBits[0] | leftBits[1]))\(ansiReset)"
                    case 2: out += "\(color)\(braille(rightBits[1] | leftBits[2]))\(ansiReset)"
                    case 3: out += "\(color)\(braille(rightBits[2] | leftBits[3]))\(ansiReset)"
                    case 4: out += "\(color)\(braille(leftBits[3]))\(ansiReset)"
                    default: out += "\u{2800}"
                    }
                } else {
                    out += "\u{2800}"
                }
            }

        case .snow, .christmas:
            // Gentle floating snowflakes spread across the entire bar
            let tick = Int(now * 2.2)
            for c in 0..<cols {
                let h = colHash(c)
                if h % 2 == 0 {
                    let row = (tick + (h % 6)) % 5
                    let xCol = ((tick / 2) + h) % 2
                    let color = (h % 4 == 0) ? ansiCyan : ansiWhite
                    if row < 4 {
                        let mask = (xCol == 0) ? leftBits[row] : rightBits[row]
                        out += "\(color)\(braille(mask))\(ansiReset)"
                    } else if theme == .christmas && (h % 10 == 0) {
                        out += "\(ansiRed)\(braille(leftBits[1] | rightBits[2]))\(ansiReset)"
                    } else {
                        out += "\u{2800}"
                    }
                } else {
                    out += "\u{2800}"
                }
            }

        case .sakura:
            // Delicate pink & cream petals drifting diagonally across the entire bar
            let tick = Int(now * 2.4)
            for c in 0..<cols {
                let h = colHash(c)
                if h % 2 == 0 {
                    let phase = (tick + (h % 7)) % 6
                    let color = (h % 3 == 0) ? ansiWhite : ansiPink
                    switch phase {
                    case 0: out += "\(color)\(braille(rightBits[0] | leftBits[0]))\(ansiReset)"
                    case 1: out += "\(color)\(braille(leftBits[1] | rightBits[1]))\(ansiReset)"
                    case 2: out += "\(color)\(braille(rightBits[2] | leftBits[1]))\(ansiReset)"
                    case 3: out += "\(color)\(braille(leftBits[3] | rightBits[2]))\(ansiReset)"
                    case 4: out += "\(color)\(braille(leftBits[3]))\(ansiReset)"
                    default: out += "\u{2800}"
                    }
                } else {
                    out += "\u{2800}"
                }
            }

        case .cny:
            // Falling winter snow + festive gold & red firework glints spread across the whole bar!
            let tick = Int(now * 2.4)
            for c in 0..<cols {
                let h = colHash(c)
                if h % 7 == 0 {
                    let p = (tick + h) % 4
                    let color = (h % 2 == 0) ? ansiAmber : ansiRed
                    if p == 0 {
                        out += "\(color)\(braille(leftBits[1] | rightBits[1]))\(ansiReset)"
                    } else if p == 1 {
                        out += "\(color)\(braille(leftBits[0] | rightBits[0] | leftBits[2] | rightBits[2]))\(ansiReset)"
                    } else {
                        out += "\u{2800}"
                    }
                } else if h % 2 == 0 {
                    let row = (tick + (h % 6)) % 5
                    if row < 4 {
                        let mask = (h % 4 == 0) ? leftBits[row] : rightBits[row]
                        out += "\(ansiWhite)\(braille(mask))\(ansiReset)"
                    } else {
                        out += "\u{2800}"
                    }
                } else {
                    out += "\u{2800}"
                }
            }

        case .halloween:
            // Rising spooky amber & purple wisps spread across the bar
            let tick = Int(now * 2.0)
            for c in 0..<cols {
                let h = colHash(c)
                if h % 3 == 0 {
                    let row = 3 - ((tick + (h % 5)) % 4)
                    let color = (h % 2 == 0) ? ansiAmber : ansiPurple
                    out += "\(color)\(braille(leftBits[row] | rightBits[row]))\(ansiReset)"
                } else {
                    out += "\u{2800}"
                }
            }

        case .midAutumn:
            // Twinkling golden starlight across the dark OLED sky
            let tick = Int(now * 1.6)
            for c in 0..<cols {
                let h = colHash(c)
                if h % 2 == 0 {
                    let p = (tick + (h % 5)) % 5
                    let row = h % 4
                    if p == 0 {
                        out += "\(ansiAmber)\(braille(leftBits[row]))\(ansiReset)"
                    } else if p == 1 {
                        out += "\(ansiWhite)\(braille(leftBits[row] | rightBits[row]))\(ansiReset)"
                    } else if p == 2 {
                        out += "\(ansiAmber)\(braille(rightBits[row]))\(ansiReset)"
                    } else {
                        out += "\u{2800}"
                    }
                } else {
                    out += "\u{2800}"
                }
            }

        case .normal:
            out = blank
        }

        print(out)
    }

    // MARK: - Random Pixel Snack Basket (Core + Featured Theme Exclusive Snack)

    static func getCurrentSnack() -> PixelSnack {
        if let raw = try? String(contentsOf: currentSnackURL, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           let snack = PixelSnack(rawValue: raw) {
            return snack
        }
        return pickNextRandomSnack(excluding: nil)
    }

    @discardableResult
    static func pickNextRandomSnack(excluding current: PixelSnack? = nil) -> PixelSnack {
        let theme = resolveActiveTheme()
        let chosen: PixelSnack

        if let special = theme.exclusiveSnack, special != current, Double.random(in: 0..<1) < 0.45 {
            chosen = special
        } else {
            var pool = PixelSnack.coreSnacks
            if let special = theme.exclusiveSnack {
                pool.append(special)
            }
            let filtered = pool.filter { $0 != current }
            chosen = filtered.randomElement() ?? .battery
        }

        try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
        try? chosen.rawValue.write(to: currentSnackURL, atomically: true, encoding: .utf8)
        return chosen
    }

    static func emitSnackBasketButton() {
        let snack = getCurrentSnack()
        let url = snacksDir.appendingPathComponent(snack.fileName)
        printJSON(MTMRScriptResult(title: "", image: MTMRImageSource(filePath: url.path)))
    }

    static func feedCurrentSnack() {
        let eaten = getCurrentSnack()
        let state = FeedState(snackID: eaten.rawValue, until: Date().timeIntervalSince1970 + 4.5)
        try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: feedStateURL, options: .atomic)
        }
        pickNextRandomSnack(excluding: eaten)
    }

    // MARK: - Left KeepRun Status Button (Unified Cream Pixel UI + Full Moon on Mid-Autumn)

    static func emitKeepRunStatusButton() {
        let keepRun = readJSON(KeepRunStatus.self, from: keepRunStatusURL)
        let isRunning = (keepRun?.running == true) && isKeepRunProcessAlive()
        let activeTheme = resolveActiveTheme()
        let idleMoonIcon = (activeTheme == .midAutumn) ? "full_moon.png" : "moon_muted.png"

        let iconName: String
        let title: String

        if !isRunning {
            iconName = idleMoonIcon
            title = "OFF"
        } else if keepRun?.sleepActive == true && keepRun?.networkState == "offline" {
            iconName = "alert_red.png"
            title = "\(ansiRed)OFFLINE\(ansiReset)"
        } else if keepRun?.clamshellActive == true {
            iconName = "lock_orange.png"
            if let rem = keepRun?.remainingText, !rem.isEmpty {
                title = "\(ansiAmber)LID \(rem)\(ansiReset)"
            } else {
                title = "\(ansiAmber)LID\(ansiReset)"
            }
        } else if keepRun?.sleepActive == true {
            iconName = "bolt_amber.png"
            if let rem = keepRun?.remainingText, !rem.isEmpty {
                title = "GUARD \(rem)"
            } else if let count = keepRun?.boundProcessCount, count > 0 {
                title = "GUARD \(count)"
            } else {
                title = "GUARD"
            }
        } else {
            iconName = idleMoonIcon
            title = "IDLE"
        }

        let iconURL = iconsDir.appendingPathComponent(iconName)
        printJSON(MTMRScriptResult(title: title, image: MTMRImageSource(filePath: iconURL.path)))
    }

    static func isKeepRunProcessAlive() -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        task.arguments = ["-xq", "KeepRun"]
        do {
            try task.run()
            task.waitUntilExit()
            return task.terminationStatus == 0
        } catch {
            return true
        }
    }

    // MARK: - Center Animated Pixel Robot

    static func triggerPet() {
        try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
        let until = Date().timeIntervalSince1970 + 5.0
        try? String(format: "%.3f", until).write(to: petUntilURL, atomically: true, encoding: .utf8)
    }

    static func setOverrideMood(_ raw: String) {
        if raw == "clear" || raw == "auto" {
            try? FileManager.default.removeItem(at: overrideMoodURL)
            return
        }
        try? FileManager.default.createDirectory(at: avatarDir, withIntermediateDirectories: true)
        try? raw.write(to: overrideMoodURL, atomically: true, encoding: .utf8)
    }

    static func emitCurrentRobotFrame() {
        let now = Date().timeIntervalSince1970
        let theme = resolveActiveTheme()
        let (mood, subtitle) = resolveMoodAndSubtitle(now: now)
        let frameURL = selectFrame(for: mood, theme: theme, now: now)
        printJSON(MTMRScriptResult(title: subtitle, image: MTMRImageSource(filePath: frameURL.path)))
    }

    static func animatedDots(now: Double) -> String {
        let step = Int(now * 2.0) % 3
        return String(repeating: ".", count: step + 1)
    }

    static func resolveMoodAndSubtitle(now: Double) -> (AvatarMood, String) {
        if let rawOverride = try? String(contentsOf: overrideMoodURL, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           let forced = AvatarMood(rawValue: rawOverride) {
            let dots = animatedDots(now: now)
            switch forced {
            case .idle:    return (.idle, "")
            case .working: return (.working, "THINKING\(dots)")
            case .eating:  return (.eating, "\(ansiPink)YUMMY ♥\(ansiReset)")
            case .sleep:   return (.sleep, "ZZZ")
            case .happy:   return (.happy, "\(ansiPink)♥\(ansiReset)")
            case .alert:   return (.alert, "\(ansiRed)! OFFLINE\(ansiReset)")
            }
        }

        if let feed = readJSON(FeedState.self, from: feedStateURL),
           now < feed.until,
           let snack = PixelSnack(rawValue: feed.snackID) {
            return (.eating, snack.reactionLabel)
        }

        if let petStr = try? String(contentsOf: petUntilURL, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines),
           let petUntil = Double(petStr),
           now < petUntil {
            return (.happy, "\(ansiPink)♥\(ansiReset)")
        }

        let keepRun = readJSON(KeepRunStatus.self, from: keepRunStatusURL)
        let agent = readJSON(AgentHookState.self, from: agentStateURL)

        if keepRun?.running == true && keepRun?.sleepActive == true && keepRun?.networkState == "offline" {
            return (.alert, "\(ansiRed)! OFFLINE\(ansiReset)")
        }

        let dots = animatedDots(now: now)
        if let agent, let updatedAt = agent.updatedAt {
            let age = now - updatedAt
            switch agent.state {
            case "thinking":
                if age < 180 { return (.working, "THINKING\(dots)") }
            case "working":
                if age < 180 { return (.working, "RUNNING\(dots)") }
            case "done":
                if age < 8 { return (.happy, "\(ansiPink)♥\(ansiReset) DONE") }
            default:
                break
            }
        }

        if keepRun?.running == true {
            if keepRun?.clamshellActive == true {
                return (.working, "\(ansiAmber)LID GUARD\(ansiReset)")
            }
            if keepRun?.sleepActive == true {
                if let count = keepRun?.boundProcessCount, count > 0 {
                    return (.working, "TASK\(dots)")
                }
                return (.working, "")
            }
        }

        if let updatedAt = agent?.updatedAt, (now - updatedAt) > 600 {
            return (.sleep, "")
        }
        let hour = Calendar.current.component(.hour, from: Date())
        if hour >= 1 && hour < 6 {
            return (.sleep, "")
        }

        return (.idle, "")
    }

    static func selectFrame(for mood: AvatarMood, theme: AvatarTheme, now: Double) -> URL {
        let fm = FileManager.default
        let themeDir = framesDir.appendingPathComponent(theme.rawValue, isDirectory: true)
        let searchDir = fm.fileExists(atPath: themeDir.path) ? themeDir : framesDir
        let prefix = mood.rawValue + "_"

        let candidates: [URL]
        if let files = try? fm.contentsOfDirectory(at: searchDir, includingPropertiesForKeys: nil) {
            candidates = files
                .filter { $0.pathExtension.lowercased() == "png" && $0.lastPathComponent.hasPrefix(prefix) }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        } else {
            candidates = []
        }

        guard !candidates.isEmpty else {
            return framesDir.appendingPathComponent("idle_0.png")
        }

        let fps: Double
        switch mood {
        case .idle:    fps = 2.0
        case .working: fps = 2.8
        case .eating:  fps = 3.2
        case .sleep:   fps = 1.4
        case .happy:   fps = 3.2
        case .alert:   fps = 3.5
        }

        let index = Int(now * fps) % candidates.count
        return candidates[index]
    }

    static func readJSON<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func printJSON(_ payload: MTMRScriptResult) {
        if let data = try? JSONEncoder().encode(payload),
           let json = String(data: data, encoding: .utf8) {
            print(json)
        }
    }
}
