//
//  PixelWorldBarItem.swift
//  CustomMTMR — Full-Width Unified Pixel Touch Bar World (2008x60 Retina OLED)
//
//  Features:
//  - True 5x7 pixel font & unified hand-drawn pixel UI across the entire Touch Bar
//  - Free-roaming terracotta orange pixel robot (Antigravity + KeepRun synced)
//  - Drag-and-drop random pixel snack basket (drag snacks out onto the floor -> robot runs over & eats!)
//  - Full-width seamless 30fps weather & festival particle layer flowing OVER & landing ON UI icons
//    (Rain splashes, Snow caps on icons, Tumbling Sakura petals, CNY snow + fireworks, Halloween wisps, Mid-Autumn stars)
//  - Inline pixel drawers for KeepRun timers & instant theme switching
//

import Cocoa
import CoreAudio
import Foundation

// MARK: - Touch Bar Item Wrapper

final class PixelWorldBarItem: NSCustomTouchBarItem {
    static let itemIdentifierBase = "com.keeprun.mtmr.pixelWorld."
    private let worldView: PixelWorldView

    override init(identifier: NSTouchBarItem.Identifier) {
        self.worldView = PixelWorldView(
            frame: NSRect(x: 0, y: 0, width: TouchBarGeometry.physicalEscapePanel, height: TouchBarMetrics.height)
        )
        super.init(identifier: identifier)
        self.view = worldView
        worldView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            worldView.widthAnchor.constraint(equalToConstant: TouchBarGeometry.physicalEscapePanel),
            worldView.heightAnchor.constraint(equalToConstant: TouchBarMetrics.height)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        worldView.stopEngine()
    }
}

// MARK: - Shared State Models

private struct PWKeepRunStatus: Decodable {
    let running: Bool?
    let sleepActive: Bool?
    let clamshellActive: Bool?
    let remainingText: String?
    let networkState: String?
    let boundProcessCount: Int?
}

private struct PWAgentHookState: Decodable {
    let state: String?
    let updatedAt: Double?
}

private struct PWWeatherCache: Decodable {
    let condition: String
    let temp: String
    let location: String
    let fetchedAt: Double
}

private enum PWTheme: String, CaseIterable {
    case normal     = "default"
    case snow       = "snow"
    case sakura     = "sakura"
    case rain       = "rain"
    case nye        = "new_year"
    case cny        = "cny"
    case christmas  = "christmas"
    case halloween  = "halloween"
    case midAutumn  = "mid_autumn"

    var shortLabel: String {
        switch self {
        case .normal:    return "DEF"
        case .snow:      return "SNOW"
        case .sakura:    return "SAKURA"
        case .rain:      return "RAIN"
        case .nye:       return "FIRE"
        case .cny:       return "CNY"
        case .christmas: return "XMAS"
        case .halloween: return "HALLOW"
        case .midAutumn: return "MOON"
        }
    }

    var hasTopHat: Bool {
        switch self {
        case .snow, .sakura, .cny, .christmas, .halloween: return true
        case .normal, .rain, .nye, .midAutumn: return false
        }
    }

    var exclusiveSnack: PWSnack? {
        switch self {
        case .normal:    return nil
        case .snow:      return .cocoa
        case .sakura:    return .daifuku
        case .rain:      return .tea
        case .nye:       return .cake
        case .cny:       return .dumpling
        case .christmas: return .ginger
        case .halloween: return .pumpkin
        case .midAutumn: return .mooncake
        }
    }
}

private enum PWSnack: String, CaseIterable {
    case battery, chip, dango, mochi, cake
    case cocoa, daifuku, tea, dumpling, ginger, pumpkin, mooncake

    static let core: [PWSnack] = [.battery, .chip, .dango, .mochi, .cake]

    var reaction: (text: String, color: PWRGB) {
        switch self {
        case .battery:  return ("CHARGED!", PWRGB(0x52D681))
        case .chip:     return ("+TOKENS",  PWRGB(0xFFBA42))
        case .dango:    return ("YUMMY",    PWRGB(0xFF8FA8))
        case .mochi:    return ("SOFT",     PWRGB(0xFF8FA8))
        case .cake:     return ("SWEET",    PWRGB(0xFF8FA8))
        case .cocoa:    return ("WARM",     PWRGB(0xFFBA42))
        case .daifuku:  return ("SAKURA",   PWRGB(0xFF94B2))
        case .tea:      return ("COZY",     PWRGB(0x52D681))
        case .dumpling: return ("FORTUNE!", PWRGB(0xFFBA42))
        case .ginger:   return ("MERRY!",   PWRGB(0xFFBA42))
        case .pumpkin:  return ("SPOOKY!",  PWRGB(0xFF8C24))
        case .mooncake: return ("MOON!",    PWRGB(0xFFBA42))
        }
    }
}

private enum PWOverlayMode {
    case none
    case timer
    case theme
}

private enum PWGaugeStyle: String {
    case tachometer = "tachometer"
    case valve = "valve"
}

private struct PWSpriteRGBA {
    let width: Int
    let height: Int
    let premulRGBA: [UInt8] // 4 bytes per pixel, premultiplied RGBA top-down

    static func load(url: URL, targetSize: Int = 56) -> PWSpriteRGBA? {
        guard let nsImage = NSImage(contentsOf: url),
              let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        var buf = [UInt8](repeating: 0, count: targetSize * targetSize * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &buf,
            width: targetSize,
            height: targetSize,
            bitsPerComponent: 8,
            bytesPerRow: targetSize * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.interpolationQuality = .high
        ctx.clear(CGRect(x: 0, y: 0, width: targetSize, height: targetSize))
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetSize, height: targetSize))
        return PWSpriteRGBA(width: targetSize, height: targetSize, premulRGBA: buf)
    }
}

private enum PWGuestPhase {
    case hidden
    case entering
    case visiting
    case leaving
}

private struct PWSystemMetrics {
    let cpu: Double      // 0.0 ... 1.0
    let memRatio: Double // 0.0 ... 1.0
    let memPressure: Int // 1=normal, 2=warn, 4=critical
    let thermal: Int     // 0=nominal, 1=fair, 2=serious, 3=critical
    let load: Double     // composite 0.0 ... 1.0
}

// MARK: - Pixel Color & Fast Reusable RGBA Buffer (2008x60 physical Retina pixels)

private struct PWRGB {
    let r: UInt8, g: UInt8, b: UInt8
    init(_ r: UInt8, _ g: UInt8, _ b: UInt8) { self.r = r; self.g = g; self.b = b }
    init(_ hex: UInt32) {
        self.r = UInt8((hex >> 16) & 0xFF)
        self.g = UInt8((hex >> 8) & 0xFF)
        self.b = UInt8(hex & 0xFF)
    }
}

private final class PWPixelCanvas {
    let width: Int
    let height: Int
    var bytes: [UInt8]
    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.bytes = [UInt8](repeating: 0, count: width * height * 4)
    }

    func clearBlack() {
        bytes.withUnsafeMutableBytes { ptr in
            guard let base = ptr.baseAddress else { return }
            memset(base, 0, width * height * 4)
        }
        // Set alpha = 255 in one tight loop (4th byte)
        var i = 3
        let count = bytes.count
        while i < count {
            bytes[i] = 255
            i += 4
        }
    }

    @inline(__always)
    func setPixel(_ x: Int, _ y: Int, _ c: PWRGB) {
        guard x >= 0, x < width, y >= 0, y < height else { return }
        let o = (y * width + x) * 4
        bytes[o] = c.r
        bytes[o + 1] = c.g
        bytes[o + 2] = c.b
    }

    @inline(__always)
    func blendPixel(_ x: Int, _ y: Int, _ c: PWRGB, alpha a: Int) {
        guard x >= 0, x < width, y >= 0, y < height, a > 0 else { return }
        let o = (y * width + x) * 4
        if a >= 255 {
            bytes[o] = c.r; bytes[o + 1] = c.g; bytes[o + 2] = c.b
            return
        }
        let inv = 255 - a
        bytes[o]     = UInt8((Int(c.r) * a + Int(bytes[o]) * inv) / 255)
        bytes[o + 1] = UInt8((Int(c.g) * a + Int(bytes[o + 1]) * inv) / 255)
        bytes[o + 2] = UInt8((Int(c.b) * a + Int(bytes[o + 2]) * inv) / 255)
    }

    func fillRect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: PWRGB) {
        let x0 = max(0, x), y0 = max(0, y)
        let x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            var o = (yy * width + x0) * 4
            for _ in x0..<x1 {
                bytes[o] = c.r; bytes[o + 1] = c.g; bytes[o + 2] = c.b
                o += 4
            }
        }
    }

    func blendRect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: PWRGB, alpha: Int) {
        let x0 = max(0, x), y0 = max(0, y)
        let x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            for xx in x0..<x1 {
                blendPixel(xx, yy, c, alpha: alpha)
            }
        }
    }

    func drawLine(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, thickness: Int, _ c: PWRGB) {
        let steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        let half = thickness / 2
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let x = Int((Double(x0) + Double(x1 - x0) * t).rounded())
            let y = Int((Double(y0) + Double(y1 - y0) * t).rounded())
            fillRect(x - half, y - half, thickness, thickness, c)
        }
    }

    func blitPremulSprite(_ sprite: PWSpriteRGBA, atX ox: Int, atY oy: Int, flipX: Bool, alphaScale: Double = 1.0) {
        let aScale = min(256, max(0, Int((alphaScale * 256.0).rounded())))
        guard aScale > 0 else { return }
        let sw = sprite.width
        let sh = sprite.height
        let yStart = max(0, -oy)
        let yEnd = min(sh, height - oy)
        let xStart = max(0, -ox)
        let xEnd = min(sw, width - ox)
        guard xStart < xEnd, yStart < yEnd else { return }

        let src = sprite.premulRGBA
        for sy in yStart..<yEnd {
            let dy = oy + sy
            for sx in xStart..<xEnd {
                let sampleX = flipX ? (sw - 1 - sx) : sx
                let so = (sy * sw + sampleX) * 4
                let rawA = Int(src[so + 3])
                if rawA == 0 { continue }
                let sa = (rawA * aScale) >> 8
                if sa <= 0 { continue }
                let doff = (dy * width + (ox + sx)) * 4
                if sa >= 255 {
                    bytes[doff]     = src[so]
                    bytes[doff + 1] = src[so + 1]
                    bytes[doff + 2] = src[so + 2]
                } else {
                    let inv = 255 - sa
                    let sr = (Int(src[so])     * aScale) >> 8
                    let sg = (Int(src[so + 1]) * aScale) >> 8
                    let sb = (Int(src[so + 2]) * aScale) >> 8
                    bytes[doff]     = UInt8(min(255, sr + (Int(bytes[doff])     * inv) / 255))
                    bytes[doff + 1] = UInt8(min(255, sg + (Int(bytes[doff + 1]) * inv) / 255))
                    bytes[doff + 2] = UInt8(min(255, sb + (Int(bytes[doff + 2]) * inv) / 255))
                }
            }
        }
    }

    func makeCGImage() -> CGImage? {
        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}

// MARK: - Pixel Art Library (5x7 Font, 11x11 UI Icons, 16x16 Snacks, Robot)

private enum PWArt {
    static let body    = PWRGB(0xDC7856)
    static let hi      = PWRGB(0xEB9070)
    static let shade   = PWRGB(0xAD5438)
    static let eye     = PWRGB(0x161110)
    static let blush   = PWRGB(0xFF9CAD)
    static let cream   = PWRGB(0xF5F2EB)
    static let white   = PWRGB(0xFFFFFF)
    static let snow    = PWRGB(0xCFE8FF)
    static let rain    = PWRGB(0x66B8FF)
    static let rainLt  = PWRGB(0xBEE2FF)
    static let red     = PWRGB(0xE83E46)
    static let redDk   = PWRGB(0xA82028)
    static let gold    = PWRGB(0xFFBA42)
    static let pink    = PWRGB(0xFF8FA8)
    static let pinkDk  = PWRGB(0xE06086)
    static let purple  = PWRGB(0x7E4EC4)
    static let purpDk  = PWRGB(0x492875)
    static let green   = PWRGB(0x52D681)
    static let orange  = PWRGB(0xFF8C24)
    static let tan     = PWRGB(0xC49A6C)
    static let tanDk   = PWRGB(0x8C6742)
    static let muted   = PWRGB(0x8A857E)
    static let darkMet = PWRGB(0x3D3A36)
    static let brass   = PWRGB(0xD8A85C)
    static let brassDk = PWRGB(0x8F6830)
    static let hpDark  = PWRGB(0x2B2D33)
    static let hpBand  = PWRGB(0xE8E2D8)
    static let hpPad   = PWRGB(0xFFBA42)
    static let cyan    = PWRGB(0x7AD8FF)
    static let greenDk = PWRGB(0x2F9E58)

    static let font5x7: [Character: [String]] = [
        "A": [".XXX.", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
        "B": ["XXXX.", "X...X", "X...X", "XXXX.", "X...X", "X...X", "XXXX."],
        "C": [".XXX.", "X...X", "X....", "X....", "X....", "X...X", ".XXX."],
        "D": ["XXXX.", "X...X", "X...X", "X...X", "X...X", "X...X", "XXXX."],
        "E": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "XXXXX"],
        "F": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "X...."],
        "G": [".XXX.", "X...X", "X....", "X.XXX", "X...X", "X...X", ".XXXX"],
        "H": ["X...X", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
        "I": ["XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "XXXXX"],
        "J": ["..XXX", "...X.", "...X.", "...X.", "...X.", "X..X.", ".XX.."],
        "K": ["X...X", "X..X.", "X.X..", "XX...", "X.X..", "X..X.", "X...X"],
        "L": ["X....", "X....", "X....", "X....", "X....", "X....", "XXXXX"],
        "M": ["X...X", "XX.XX", "X.X.X", "X.X.X", "X...X", "X...X", "X...X"],
        "N": ["X...X", "XX..X", "X.X.X", "X..XX", "X...X", "X...X", "X...X"],
        "O": [".XXX.", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
        "P": ["XXXX.", "X...X", "X...X", "XXXX.", "X....", "X....", "X...."],
        "Q": [".XXX.", "X...X", "X...X", "X...X", "X.X.X", "X..X.", ".XX.X"],
        "R": ["XXXX.", "X...X", "X...X", "XXXX.", "X.X..", "X..X.", "X...X"],
        "S": [".XXXX", "X....", "X....", ".XXX.", "....X", "....X", "XXXX."],
        "T": ["XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "..X.."],
        "U": ["X...X", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
        "V": ["X...X", "X...X", "X...X", "X...X", "X...X", ".X.X.", "..X.."],
        "W": ["X...X", "X...X", "X...X", "X.X.X", "X.X.X", "XX.XX", "X...X"],
        "X": ["X...X", "X...X", ".X.X.", "..X..", ".X.X.", "X...X", "X...X"],
        "Y": ["X...X", "X...X", ".X.X.", "..X..", "..X..", "..X..", "..X.."],
        "Z": ["XXXXX", "....X", "...X.", "..X..", ".X...", "X....", "XXXXX"],
        "0": [".XXX.", "X...X", "X..XX", "X.X.X", "XX..X", "X...X", ".XXX."],
        "1": ["..X..", ".XX..", "..X..", "..X..", "..X..", "..X..", ".XXX."],
        "2": [".XXX.", "X...X", "....X", "...X.", "..X..", ".X...", "XXXXX"],
        "3": ["XXXXX", "...X.", "..X..", "...X.", "....X", "X...X", ".XXX."],
        "4": ["...X.", "..XX.", ".X.X.", "X..X.", "XXXXX", "...X.", "...X."],
        "5": ["XXXXX", "X....", "XXXX.", "....X", "....X", "X...X", ".XXX."],
        "6": ["..XX.", ".X...", "X....", "XXXX.", "X...X", "X...X", ".XXX."],
        "7": ["XXXXX", "....X", "...X.", "..X..", ".X...", ".X...", ".X..."],
        "8": [".XXX.", "X...X", "X...X", ".XXX.", "X...X", "X...X", ".XXX."],
        "9": [".XXX.", "X...X", "X...X", ".XXXX", "....X", "...X.", ".XX.."],
        ":": [".....", ".XX..", ".XX..", ".....", ".XX..", ".XX..", "....."],
        ".": [".....", ".....", ".....", ".....", ".....", ".XX..", ".XX.."],
        "!": ["..X..", "..X..", "..X..", "..X..", "..X..", ".....", "..X.."],
        "+": [".....", "..X..", "..X..", "XXXXX", "..X..", "..X..", "....."],
        "-": [".....", ".....", ".....", "XXXXX", ".....", ".....", "....."],
        "<": ["...X.", "..X..", ".X...", "X....", ".X...", "..X..", "...X."],
        ">": [".X...", "..X..", "...X.", "....X", "...X.", "..X..", ".X..."],
        "%": ["XX..X", "XX.X.", "..X..", ".X.XX", "X..XX", ".....", "....."],
        " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
    ]

    static let icons11: [String: [String]] = [
        "moon": [
            "...XXXX....", ".XXXX......", ".XXX.......", "XXX........", "XXX........",
            "XXX........", "XXX........", "XXXX.....X.", ".XXXX..XXX.", "..XXXXXXX..", "....XXXX..."
        ],
        "fullMoon": [
            "...XXXXX...", ".XXXXXXXXX.", ".XXXXXXXXX.", "XXXXXXXXXXX", "XXXX.XXXXXX",
            "XXXXXXXXXXX", "XXXXXX.XXXX", "XXXXXXXXXXX", ".XXXXXXXXX.", ".XXXXXXXXX.", "...XXXXX..."
        ],
        "bolt": [
            "......XXX..", ".....XXX...", "....XXX....", "...XXX.....", "..XXXXXXX..",
            ".....XXX...", "....XXX....", "...XXX.....", "..XXX......", "..XX.......", "..X........"
        ],
        "lock": [
            "...XXXXX...", "..XX...XX..", "..X.....X..", "..X.....X..", "XXXXXXXXXXX",
            "XXXXXXXXXXX", "XXXXX.XXXXX", "XXXXX.XXXXX", "XXXXXXXXXXX", "XXXXXXXXXXX", "..........."
        ],
        "alert": [
            "....XXX....", "....XXX....", "....XXX....", "....XXX....", "....XXX....",
            "....XXX....", ".....X.....", "...........", "....XXX....", "....XXX....", "..........."
        ],
        "hourglass": [
            "XXXXXXXXXXX", ".X.......X.", ".XX.....XX.", "..XX...XX..", "...XX.XX...",
            "....XXX....", "...XX.XX...", "..XX.X.XX..", ".XX.XXX.XX.", ".X.XXXXX.X.", "XXXXXXXXXXX"
        ],
        "sunLow": [
            ".....X.....", "...........", "..X.....X..", "....XXX....", "...XXXXX...",
            "X..XXXXX..X", "...XXXXX...", "....XXX....", "..X.....X..", "...........", ".....X....."
        ],
        "sunHigh": [
            ".....X.....", ".X...X...X.", "..X.....X..", "....XXX....", "...XXXXX...",
            "XX.XXXXX.XX", "...XXXXX...", "....XXX....", "..X.....X..", ".X...X...X.", ".....X....."
        ],
        "volLow": [
            ".....X.....", "....XX.....", "...XXX.....", "XXXXXX.....", "XXXXXX..X..",
            "XXXXXX..X..", "XXXXXX..X..", "XXXXXX.....", "...XXX.....", "....XX.....", ".....X....."
        ],
        "volHigh": [
            ".....X.....", "....XX..X..", "...XXX...X.", "XXXXXX.X..X", "XXXXXX..X.X",
            "XXXXXX..X.X", "XXXXXX..X.X", "XXXXXX.X..X", "...XXX...X.", "....XX..X..", ".....X....."
        ]
    ]

    static let snackPalette: [Character: PWRGB] = [
        "W": PWRGB(0xF5F2EB), "S": PWRGB(0xD8D2C8), "G": PWRGB(0x52D681), "g": PWRGB(0x2F9E58),
        "Y": PWRGB(0xFFBA42), "y": PWRGB(0xC98824), "O": PWRGB(0xDC7856), "o": PWRGB(0xCC6214),
        "P": PWRGB(0xFF8FA8), "p": PWRGB(0xD86682), "R": PWRGB(0xE83E46), "r": PWRGB(0xA82028),
        "M": PWRGB(0x88D18A), "m": PWRGB(0x589C5C), "C": PWRGB(0x2B2F36), "c": PWRGB(0x464C56),
        "K": PWRGB(0x18161A), "T": PWRGB(0xC49A6C), "B": PWRGB(0x9A6238), "b": PWRGB(0x6E4020),
        "H": PWRGB(0x523420), "N": PWRGB(0xFF8C24)
    ]

    static let snackArt: [PWSnack: [String]] = [
        .battery: [
            "................","................","................","................",
            "..WWWWWWWWWWW...",".WCCCCCCCCCCCW..",".WCGG.GG.GG.CWW.",".WCGG.GG.GG.CWW.",
            ".WCGg.Gg.Gg.CWW.",".WCGg.Gg.Gg.CWW.",".WCCCCCCCCCCCW..","..WWWWWWWWWWW...",
            "................","................","................","................"
        ],
        .chip: [
            "................","....Y..Y..Y.....","....Y..Y..Y.....","...ccccccccc....",
            ".YYcCCCCCCCcYY..","...cCYYYYYCc....","...cCYOOOYCc....",".YYcCYOWOYCcYY..",
            "...cCYOOOYCc....","...cCYYYYYCc....",".YYcCCCCCCCcYY..","...ccccccccc....",
            "....Y..Y..Y.....","....Y..Y..Y.....","................","................"
        ],
        .dango: [
            "................","............T...","..........PPP...",".........PPPPP..",
            ".........PPPPP..","........WWWWp...",".......WWWWW....",".......WWWWW....",
            "......MMMWS.....",".....MMMMM......",".....MMMMM......","....T.mmm.......",
            "...T............","..T.............","................","................"
        ],
        .mochi: [
            "................","................","................","......WWWW......",
            "....WWWWWWWW....","...WWWWWWWWWW...","..WWWWWWWWWWWW..","..WWWKWWWWKWWW..",
            "..WWPKWWWWKPWW..","..WWWWWWWWWWWW..","..SWWWWWWWWWWS..","...SSWWWWWWSS...",
            "....SSSSSSSS....","................","................","................"
        ],
        .cake: [
            "................",".......G........","......RRR.......",".....RRRRr......",
            "....WWWWWWW.....","...WWWWWWWWW....","..WWWWWWWWWWW...","..WWSSWWWSSWW...",
            "..YYYYYYYYYYY...","..RRRRRRRRRRR...","..YYYYYYYYYYY...","..yyyyyyyyyyy...",
            "..TTTTTTTTTTT...","................","................","................"
        ],
        .cocoa: [
            "................",".....W...W......","......W...W.....",".....W...W......",
            "................","...RRRRRRRRR....","...RWWWWWWWRR...","...RHHHHHHHR.R..",
            "...RRRRRRRRR.R..","...RRRRRRRRRR...","...RWWWWWWWR....","...RRRRRRRRR....",
            "...rrrrrrrrr....","....rrrrrrr.....","................","................"
        ],
        .daifuku: [
            "................","................","................","......PPPP......",
            "....PPPPPPPP....","...PPPPPPPPPP...","..PPPPPPPPPPPP..","..PPPPWPPWPPPP..",
            "..PPPPPPPPPPPP..","..pPPPPPPPPPPp..","..GGGGGGGGGGGG..","...gGGGGGGGGg...",
            "....gggggggg....","................","................","................"
        ],
        .tea: [
            "................","......W..W......",".....W..W.......","................",
            "...GGGGGGGGGG...","..GWWWWWWWWWWG..","..GggggggggggG..","..GGGGGGGGGGGG..",
            "..GGGGWWWWGGGG..","..GGGGGGGGGGGG..","...GggggggggG...","....GGGGGGGG....",
            "....gggggggg....","................","................","................"
        ],
        .dumpling: [
            "................","................","................","................",
            ".....WWWWWW.....","...WWSSSSSSWW...","..WSSWWWWWWSSW..",".WSWWWWWWWWWWWS.",
            ".WWWWWWWWWWWWWW.",".WWWWWWWWWWWWWW.","..SSSSSSSSSSSS..","...SSSSSSSSSS...",
            "................","................","................","................"
        ],
        .ginger: [
            "................",".....BBBBBB.....","....BBBBBBBB....","....BBWBBWBB....",
            "....BBBBBBBB....",".....BBBBBB.....","..BBBBBBBBBBBB..","..BBBBBRRBBBBB..",
            ".....BBGGBB.....",".....BBBBBB.....","....BBBBBBBB....","....BBB..BBB....",
            "....bbb..bbb....","................","................","................"
        ],
        .pumpkin: [
            "................",".......GG.......","......GGG.......","....NNNNNNNN....",
            "...NoooNNoooN...","..NNoNNNNNNoNN..","..NNYNNNNNNYNN..","..NYYYNNNNYYYN..",
            "..NNNNNNNNNNNN..","..NNYNYNNYNYNN..","..NNNYYYYYYNNN..","...NNooooooNN...",
            "....oooooooo....","................","................","................"
        ],
        .mooncake: [
            "................","................","....YYYYYYYY....","...YyyyyyyyyY...",
            "..YyYYYYYYYYyY..","..YyYyyYYyyYyY..","..YyYyYYYYyYyY..","..YyYYYYYYYYyY..",
            "..YyYyYYYYyYyY..","..YyYyyYYyyYyY..","..YyYYYYYYYYyY..","...YyyyyyyyyY...",
            "....yyyyyyyy....","................","................","................"
        ]
    ]

    static func textWidth(_ text: String, scale: Int) -> Int {
        max(0, text.count * 6 - 1) * scale
    }

    static func drawText(_ canvas: PWPixelCanvas, _ text: String, x: Int, y: Int, scale: Int, color: PWRGB) {
        var cx = x
        for ch in text.uppercased() {
            if let g = font5x7[ch] {
                for (gy, row) in g.enumerated() {
                    for (gx, p) in row.enumerated() where p == "X" {
                        canvas.fillRect(cx + gx * scale, y + gy * scale, scale, scale, color)
                    }
                }
            }
            cx += 6 * scale
        }
    }

    static func drawIcon(_ canvas: PWPixelCanvas, name: String, x: Int, y: Int, scale: Int, color: PWRGB) {
        guard let rows = icons11[name] else { return }
        for (gy, row) in rows.enumerated() {
            for (gx, p) in row.enumerated() where p == "X" {
                canvas.fillRect(x + gx * scale, y + gy * scale, scale, scale, color)
            }
        }
    }

    static func drawSnack(_ canvas: PWPixelCanvas, _ snack: PWSnack, x: Int, y: Int, scale: Int) {
        guard let rows = snackArt[snack] else { return }
        for (gy, row) in rows.enumerated() {
            for (gx, ch) in row.enumerated() {
                if let col = snackPalette[ch] {
                    canvas.fillRect(x + gx * scale, y + gy * scale, scale, scale, col)
                }
            }
        }
    }

    static func drawHeart(_ canvas: PWPixelCanvas, x: Int, y: Int, scale: Int, color: PWRGB) {
        let rows = [".X.X.", "XXXXX", ".XXX.", "..X.."]
        for (gy, row) in rows.enumerated() {
            for (gx, ch) in row.enumerated() where ch == "X" {
                canvas.fillRect(x + gx * scale, y + gy * scale, scale, scale, color)
            }
        }
    }

    static func drawMusicNote(_ canvas: PWPixelCanvas, x: Int, y: Int, color: PWRGB) {
        canvas.fillRect(x, y + 6, 4, 4, color)
        canvas.fillRect(x + 2, y, 2, 8, color)
        canvas.fillRect(x + 4, y, 4, 2, color)
    }

    static func drawBubble(_ canvas: PWPixelCanvas, cx: Int, cy: Int, large: Bool, tint: PWRGB, alpha: Int) {
        let art: [String] = large ? [
            "..XXXX..",
            ".XWW..X.",
            "XW.....X",
            "X......X",
            "X......X",
            "X.....PX",
            ".X...PX.",
            "..XXXX.."
        ] : [
            ".XXXX.",
            "XW...X",
            "X....X",
            "X...PX",
            ".XXXX."
        ]
        let ox = cx - art[0].count
        let oy = cy - art.count
        for (gy, row) in art.enumerated() {
            for (gx, ch) in row.enumerated() {
                if ch == "X" {
                    canvas.blendRect(ox + gx * 2, oy + gy * 2, 2, 2, tint, alpha: alpha)
                } else if ch == "W" {
                    canvas.blendRect(ox + gx * 2, oy + gy * 2, 2, 2, white, alpha: min(255, alpha + 35))
                } else if ch == "P" {
                    canvas.blendRect(ox + gx * 2, oy + gy * 2, 2, 2, pink, alpha: alpha * 3 / 4)
                }
            }
        }
    }

    static func drawPixelCat(
        _ canvas: PWPixelCanvas,
        originX: Int,
        originY: Int,
        scale: Int,
        flipX: Bool,
        walking: Bool,
        walkPhase: Int,
        happy: Bool,
        blink: Bool,
        tailPhase: Int
    ) {
        let catBody = PWRGB(0x2B2C34)
        let catHi   = PWRGB(0x474957)
        let catDk   = PWRGB(0x1D1E24)
        let catRim  = PWRGB(0x636678)
        let earPink = PWRGB(0xFF9CAD)
        let eyeGold = PWRGB(0xFFCA4A)
        let eyePup  = PWRGB(0x141214)

        let gridW = 20
        func px(_ gx0: Int, _ gy0: Int, _ gx1: Int, _ gy1: Int, _ col: PWRGB) {
            let ax0 = flipX ? (gridW - 1 - gx1) : gx0
            let ax1 = flipX ? (gridW - 1 - gx0) : gx1
            canvas.fillRect(
                originX + ax0 * scale,
                originY + gy0 * scale,
                (ax1 - ax0 + 1) * scale,
                (gy1 - gy0 + 1) * scale,
                col
            )
        }

        // Animated curling tail
        let tailLift = (tailPhase == 0) ? 0 : (tailPhase == 1 ? -1 : 1)
        px(1, 10 + tailLift, 2, 13, catHi)
        px(0, 7 + tailLift, 1, 10 + tailLift, catRim)
        px(1, 6 + tailLift, 2, 7 + tailLift, catHi)
        px(2, 12, 4, 14, catBody)

        // Plump cat body
        px(4, 9, 14, 15, catBody)
        px(5, 8, 13, 9, catHi)
        px(4, 14, 14, 15, catDk)

        // Paws (trotting vs neat sitting mittens!)
        if walking {
            let stepA = (walkPhase % 2 == 0) ? 0 : -1
            let stepB = (walkPhase % 2 == 0) ? -1 : 0
            px(5, 16, 6, 17 + stepA, catHi)
            px(8, 16, 9, 17 + stepB, catHi)
            px(12, 16, 13, 17 + stepA, catHi)
            px(14, 16, 15, 17 + stepB, catHi)
        } else {
            px(5, 16, 7, 17, catHi)
            px(11, 16, 12, 17, cream)
            px(14, 16, 15, 17, cream)
        }

        // Matching terracotta collar + tiny golden bell
        px(9, 10, 15, 10, body)
        px(13, 11, 14, 11, gold)

        // Round chunky cat head
        px(8, 3, 18, 9, catBody)
        px(9, 2, 17, 3, catHi)
        px(8, 2, 18, 2, catRim)

        // Pointy cat ears + pink inner triangles
        px(8, 0, 10, 2, catHi); px(9, 1, 9, 2, earPink)
        px(16, 0, 18, 2, catHi); px(17, 1, 17, 2, earPink)

        // Glowing golden eyes
        if happy {
            px(10, 5, 10, 5, eyeGold); px(11, 4, 11, 4, eyeGold); px(12, 5, 12, 5, eyeGold)
            px(15, 5, 15, 5, eyeGold); px(16, 4, 16, 4, eyeGold); px(17, 5, 17, 5, eyeGold)
        } else if blink {
            px(10, 5, 12, 5, eyeGold)
            px(15, 5, 17, 5, eyeGold)
        } else {
            px(10, 4, 11, 6, eyeGold); px(11, 5, 11, 6, eyePup)
            px(15, 4, 16, 6, eyeGold); px(16, 5, 16, 6, eyePup)
        }
        // Tiny pink nose + whiskers
        px(13, 6, 14, 6, earPink)
        px(18, 6, 19, 6, catRim)
        px(18, 8, 19, 8, catRim)
    }

    static func drawPixelFlower(_ canvas: PWPixelCanvas, cx: Int, floorY: Int, growProgress: Double, swayPx: Int, petalCol: PWRGB, alpha: Int) {
        let art: [String] = [
            "...PP...",
            "..PPPP..",
            ".PPYYPP.",
            "..PPPP..",
            "...GG...",
            ".g.GG.g.",
            "..gGGg..",
            "...GG...",
            "...gg..."
        ]
        let visibleRows = max(2, Int((Double(art.count) * min(1.0, growProgress)).rounded()))
        let ox = cx - 8
        let startRow = art.count - visibleRows
        for rIdx in startRow..<art.count {
            let gy = rIdx - startRow
            let y = floorY - (visibleRows - gy) * 2
            let rowSway = (rIdx < 5) ? swayPx : 0
            for (gx, ch) in art[rIdx].enumerated() {
                let col: PWRGB?
                switch ch {
                case "P": col = petalCol
                case "Y": col = gold
                case "G": col = green
                case "g": col = greenDk
                default:  col = nil
                }
                if let col {
                    canvas.blendRect(ox + gx * 2 + rowSway, y, 2, 2, col, alpha: alpha)
                }
            }
        }
    }

    /// MAX-SIZE Half-circle car tachometer / steam boost gauge (~88px wide x 48px tall inside 60px OLED!)
    static func drawHalfTachometer(
        _ canvas: PWPixelCanvas,
        cx: Int,
        baseY: Int,
        load: Double,
        redThreshold: Double,
        bounceY: Int,
        shakeX: Int,
        tint: PWRGB
    ) {
        let clamped = min(1.0, max(0.0, load))
        let isRed = clamped >= redThreshold
        let isWarm = clamped >= (redThreshold - 0.20) && !isRed
        let x = cx + shakeX
        let cy = baseY + bounceY

        // Subtle dark instrument face fill inside the huge semicircle (Rx = 41, Ry = 37)
        let faceCol = isRed ? PWRGB(0x1E0D0D) : PWRGB(0x121110)
        for dy in -37...0 {
            let ny = Double(dy) / 37.0
            let ny2 = ny * ny
            if ny2 <= 0.96 {
                let halfW = Int((sqrt(0.96 - ny2) * 41.0).rounded())
                canvas.fillRect(x - halfW, cy + dy, halfW * 2 + 1, 1, faceCol)
            }
        }

        // Bold thick segmented outer pixel arc (Rx = 42, Ry = 38 -> ~88px wide, 44px tall!)
        let segCount = 24
        for i in 0...segCount {
            let frac = Double(i) / Double(segCount)
            let ang = Double.pi + frac * Double.pi
            let rx = x + Int((cos(ang) * 42.0).rounded())
            let ry = cy + Int((sin(ang) * 38.0).rounded())

            let segCol: PWRGB
            if frac >= redThreshold {
                segCol = isRed ? red : redDk
            } else if frac >= (redThreshold - 0.22) {
                segCol = (frac <= clamped) ? gold : PWRGB(0x5A4B2A)
            } else {
                segCol = (frac <= clamped) ? tint : PWRGB(0x4A4742)
            }
            canvas.fillRect(rx - 2, ry - 2, 5, 5, segCol)

            // Chunky radial tick marks every 4th step
            if i % 4 == 0 {
                let ix0 = x + Int((cos(ang) * 35.0).rounded())
                let iy0 = cy + Int((sin(ang) * 31.0).rounded())
                let ix1 = x + Int((cos(ang) * 29.0).rounded())
                let iy1 = cy + Int((sin(ang) * 26.0).rounded())
                let tickCol = frac >= redThreshold ? red : (frac <= clamped ? tint : muted)
                canvas.drawLine(ix0, iy0, ix1, iy1, thickness: 2, tickCol)
            }
        }

        // Chunky bottom dashboard housing bar
        canvas.fillRect(x - 44, cy + 1, 88, 4, isRed ? redDk : darkMet)
        canvas.fillRect(x - 38, cy + 5, 76, 2, isRed ? red : muted)

        // Bold sweeping needle (31px long, 4px thick!)
        let angle = Double.pi + clamped * Double.pi
        let nx = x + Int((cos(angle) * 31.0).rounded())
        let ny = cy + Int((sin(angle) * 28.0).rounded())
        let needleCol = isRed ? red : (isWarm ? gold : body)
        canvas.drawLine(x, cy, nx, ny, thickness: 4, needleCol)
        canvas.fillRect(nx - 2, ny - 2, 4, 4, isRed ? white : needleCol)

        // Big crisp center hub rivet
        canvas.fillRect(x - 5, cy - 5, 10, 10, tint)
        canvas.fillRect(x - 2, cy - 2, 4, 4, eye)
    }

    /// MAX-SIZE Vintage circular brass pressure valve (46x46px full-height dial + whistle cap + pipe flange!)
    static func drawPressureValve(
        _ canvas: PWPixelCanvas,
        cx: Int,
        baseY: Int,
        load: Double,
        redThreshold: Double,
        bounceY: Int,
        shakeX: Int,
        tint: PWRGB
    ) {
        let clamped = min(1.0, max(0.0, load))
        let isRed = clamped >= redThreshold
        let isWarm = clamped >= (redThreshold - 0.20) && !isRed
        let x = cx + shakeX
        let y = baseY + bounceY

        // Top chunky brass relief whistle valve
        canvas.fillRect(x - 6, y - 27, 12, 4, isRed ? red : brass)
        canvas.fillRect(x - 9, y - 29, 18, 3, isRed ? gold : tint)

        // Bottom chunky brass pipe flange
        canvas.fillRect(x - 6, y + 20, 12, 4, brassDk)
        canvas.fillRect(x - 2, y + 20, 4, 4, brass)
        canvas.fillRect(x - 12, y + 23, 24, 3, isRed ? redDk : brass)

        // Full-size 46x46px circular bezel & face (radius 22px!)
        let rimCol = isRed ? red : (isWarm ? gold : tint)
        let faceCol = isRed ? PWRGB(0x1E0D0D) : PWRGB(0x141210)
        for dy in -22...22 {
            for dx in -22...22 {
                let d2 = dx * dx + dy * dy
                if d2 <= 484 {
                    canvas.setPixel(x + dx, y + dy, d2 >= 361 ? rimCol : faceCol)
                }
            }
        }

        // Crisp 250° dial ticks with redline zone
        let tickSteps = 12
        for i in 0...tickSteps {
            let frac = Double(i) / Double(tickSteps)
            let ang = (-215.0 + frac * 250.0) * Double.pi / 180.0
            let x0 = x + Int((cos(ang) * 18.0).rounded())
            let y0 = y + Int((sin(ang) * 18.0).rounded())
            let x1 = x + Int((cos(ang) * 14.0).rounded())
            let y1 = y + Int((sin(ang) * 14.0).rounded())
            let col = frac >= redThreshold ? red : (frac <= clamped ? tint : muted)
            canvas.drawLine(x0, y0, x1, y1, thickness: 2, col)
        }

        // Bold sweeping needle (-215° .. +35°)
        let angle = (-215.0 + clamped * 250.0) * Double.pi / 180.0
        let nx = x + Int((cos(angle) * 15.0).rounded())
        let ny = y + Int((sin(angle) * 15.0).rounded())
        let needleCol = isRed ? red : (isWarm ? gold : body)
        canvas.drawLine(x, y, nx, ny, thickness: 3, needleCol)
        canvas.fillRect(nx - 1, ny - 1, 3, 3, isRed ? white : needleCol)

        // Brass center pivot
        canvas.fillRect(x - 4, y - 4, 8, 8, tint)
        canvas.fillRect(x - 2, y - 2, 4, 4, eye)
    }

    /// Draws the full-size no-mouth terracotta orange robot directly onto the Retina pixel canvas!
    static func drawRobot(
        _ canvas: PWPixelCanvas,
        originX: Int,
        originY: Int,
        scale: Int,
        theme: PWTheme,
        facingDir: Int, // -1 left, 0 front, +1 right
        blink: Bool,
        happy: Bool,
        alert: Bool,
        sleep: Bool,
        armsMode: Int, // 0 down, 1 leftUp, 2 rightUp, 3 bothUp
        legPhase: Int, // 0 grounded, 1 stepA, 2 stepB, 3 tucked jump
        blush: Bool,
        time: Double,
        headSwayX: Int = 0,
        headBobY: Int = 0,
        wearingHeadphones: Bool = false,
        musicNotePhase: Double? = nil
    ) {
        let hatSpace = theme.hasTopHat && !sleep
        let floorY = 23
        let bodyTop = sleep ? 10 : (hatSpace ? 6 : 2)
        let bodyBottom = sleep ? 22 : (hatSpace ? 19 : 17)
        let x0 = 3, x1 = 20

        func rLeg(_ gx0: Int, _ gy0: Int, _ gx1: Int, _ gy1: Int, _ c: PWRGB) {
            canvas.fillRect(
                originX + gx0 * scale,
                originY + gy0 * scale,
                (gx1 - gx0 + 1) * scale,
                (gy1 - gy0 + 1) * scale,
                c
            )
        }

        func r(_ gx0: Int, _ gy0: Int, _ gx1: Int, _ gy1: Int, _ c: PWRGB) {
            canvas.fillRect(
                originX + (gx0 + headSwayX) * scale,
                originY + (gy0 + headBobY) * scale,
                (gx1 - gx0 + 1) * scale,
                (gy1 - gy0 + 1) * scale,
                c
            )
        }

        // Legs stay planted calmly on the floor during music head-sway (NO leg-tapping!)
        if !sleep {
            let legs = [(5, 6), (8, 9), (14, 15), (17, 18)]
            for (i, pair) in legs.enumerated() {
                let lifted = (legPhase == 1 && i % 2 == 0) || (legPhase == 2 && i % 2 == 1)
                let endY = (legPhase == 3) ? min(floorY, bodyBottom + 3) : floorY - (lifted ? 2 : 0)
                rLeg(pair.0, bodyBottom + 1, pair.1, endY, shade)
            }
        } else {
            rLeg(5, bodyBottom + 1, 7, floorY, shade)
            rLeg(16, bodyBottom + 1, 18, floorY, shade)
        }

        // Square body
        r(x0, bodyTop, x1, bodyBottom, body)
        r(x0, bodyTop, x1, bodyTop, hi)
        r(x0, bodyBottom - 1, x1, bodyBottom, shade)

        // Arms (sit cleanly below headphone ear cups when listening to music!)
        let armBase: Int
        if sleep {
            armBase = bodyTop + 5
        } else if wearingHeadphones {
            armBase = hatSpace ? (bodyTop + 7) : (bodyTop + 8)
        } else {
            armBase = hatSpace ? (bodyTop + 5) : (bodyTop + 7)
        }
        let lArm = (armsMode == 1 || armsMode == 3) ? max(0, armBase - 4) : armBase
        let rArm = (armsMode == 2 || armsMode == 3) ? max(0, armBase - 4) : armBase
        r(x0 - 3, lArm, x0 - 1, lArm + 3, body); r(x0 - 3, lArm + 3, x0 - 1, lArm + 3, shade)
        r(x1 + 1, rArm, x1 + 3, rArm + 3, body); r(x1 + 1, rArm + 3, x1 + 3, rArm + 3, shade)

        // Eyes (iconic no-mouth face!)
        let ey = bodyTop + (hatSpace ? 4 : 5)
        let gaze = (happy || sleep || alert) ? 0 : facingDir
        let lx = x0 + 4 + gaze
        let rx = x1 - 5 + gaze

        if sleep || blink {
            r(lx - 1, ey + 2, lx + 2, ey + 3, eye)
            r(rx - 1, ey + 2, rx + 2, ey + 3, eye)
        } else if happy {
            r(lx - 1, ey + 2, lx - 1, ey + 3, eye); r(lx, ey + 1, lx + 1, ey + 1, eye); r(lx + 2, ey + 2, lx + 2, ey + 3, eye)
            r(rx - 1, ey + 2, rx - 1, ey + 3, eye); r(rx, ey + 1, rx + 1, ey + 1, eye); r(rx + 2, ey + 2, rx + 2, ey + 3, eye)
        } else if alert {
            r(lx - 1, ey, lx + 1, ey + 3, eye)
            r(rx, ey, rx + 2, ey + 3, eye)
        } else {
            r(lx, ey, lx + 1, ey + 3, eye)
            r(rx, ey, rx + 1, ey + 3, eye)
        }

        if blush || happy {
            r(lx - 2, ey + 5, lx - 1, ey + 5, blushColor())
            r(rx + 2, ey + 5, rx + 3, ey + 5, blushColor())
        }

        // Pixel Headphones (drawn before theme hat so winter/festival hats sit cozily over headband!)
        if wearingHeadphones && !sleep {
            let cupY0 = bodyTop + 2
            let cupY1 = bodyTop + 6
            // Slim cream headband arching across the head top
            r(x0 - 1, bodyTop - 1, x1 + 1, bodyTop - 1, hpBand)
            r(x0 - 2, bodyTop, x0 - 1, cupY0, hpBand)
            r(x1 + 1, bodyTop, x1 + 2, cupY0, hpBand)
            // Chunky left & right ear cups with warm gold cushions
            r(x0 - 3, cupY0, x0 - 1, cupY1, hpDark)
            r(x0 - 2, cupY0 + 1, x0 - 2, cupY1 - 1, hpPad)
            r(x1 + 1, cupY0, x1 + 3, cupY1, hpDark)
            r(x1 + 2, cupY0 + 1, x1 + 2, cupY1 - 1, hpPad)
        }

        // Theme Hat Layer (anchored directly to head top & sways along with head!)
        let ht = bodyTop - 6
        switch theme {
        case .snow:
            r(5, ht + 4, 18, ht + 5, cream)
            r(6, ht + 2, 17, ht + 3, red)
            r(8, ht + 1, 15, ht + 2, red)
            r(6, ht + 3, 17, ht + 3, redDk)
            r(11, ht + 0, 12, ht + 1, cream)

        case .sakura:
            r(14, ht + 1, 16, ht + 2, pink)
            r(12, ht + 3, 14, ht + 4, pink)
            r(16, ht + 3, 18, ht + 4, pink)
            r(13, ht + 5, 14, ht + 5, pinkDk)
            r(16, ht + 5, 17, ht + 5, pinkDk)
            r(14, ht + 3, 16, ht + 4, cream)
            r(15, ht + 3, 15, ht + 3, gold)
            r(18, ht + 5, 19, ht + 5, green)
            r(19, ht + 4, 19, ht + 4, green)

        case .cny:
            r(5, ht + 4, 18, ht + 5, gold)
            r(6, ht + 2, 17, ht + 3, red)
            r(8, ht + 1, 15, ht + 2, red)
            r(10, ht + 3, 13, ht + 4, gold)
            r(11, ht + 0, 12, ht + 1, redDk)

        case .christmas:
            r(4, ht + 4, 19, ht + 5, cream)
            r(6, ht + 2, 17, ht + 3, red)
            r(8, ht + 1, 16, ht + 2, red)
            r(12, ht + 0, 18, ht + 1, red)
            r(17, ht + 1, 20, ht + 3, redDk)
            r(19, ht + 3, 21, ht + 5, cream)

        case .halloween:
            r(2, ht + 4, 21, ht + 5, purpDk)
            r(6, ht + 3, 17, ht + 3, gold)
            r(10, ht + 3, 13, ht + 3, orange)
            r(7, ht + 2, 16, ht + 2, purple)
            r(9, ht + 1, 15, ht + 1, purple)
            r(11, ht + 0, 14, ht + 0, purple)

        case .normal, .rain, .nye, .midAutumn:
            break
        }

        // Floating golden pixel music note beside ear cup when vibing!
        if let notePhase = musicNotePhase, wearingHeadphones && !sleep {
            let bob = Int(sin(notePhase * 3.5) * 4.0)
            let nx = originX + (25 + headSwayX) * scale
            let ny = max(2, originY + (bodyTop + 1) * scale + bob)
            drawMusicNote(canvas, x: nx, y: ny, color: gold)
        }

        // Sleep floating Z's
        if sleep {
            let zPhase = Int(time * 1.8) % 3
            let zX = originX + 20 * scale
            let zY = originY + (zPhase == 0 ? 4 : (zPhase == 1 ? 1 : 2)) * scale
            drawText(canvas, "Z", x: zX, y: zY, scale: 2, color: cream)
            if zPhase >= 1 {
                drawText(canvas, "Z", x: zX + 12, y: max(0, zY - 8), scale: 1, color: snow)
            }
        }
    }

    private static func blushColor() -> PWRGB { blush }
}

// MARK: - Weather & Interaction Particle Types

private struct WeatherParticle {
    var x: Double      // physical px (0 ..< 2008)
    var y: Double      // physical px (0 ..< 60)
    var vx: Double     // base px/sec
    var vy: Double     // base px/sec
    var boostVX: Double = 0 // localized finger-wind impulse px/sec (decays independently!)
    var boostVY: Double = 0 // localized vertical swirl impulse px/sec
    var size: Int      // 1..3
    var phase: Double
    var kind: Int      // snow shape / petal shape / star tint
}

private struct SplashEffect {
    var x: Double
    var y: Double
    var age: Double
    var maxAge: Double
    var color: PWRGB
}

private struct HeartEffect {
    var x: Double
    var y: Double
    var vy: Double
    var age: Double
    var color: PWRGB
    var isCrumb: Bool
}

private struct FireworkBurst {
    var cx: Double
    var cy: Double
    var age: Double
    var colorA: PWRGB
    var colorB: PWRGB
    var radius: Double = 24.0
    var seed: Int = 0
}

private struct PWPixelBubble {
    var x: Double      // physical px
    var y: Double      // physical px
    var vx: Double
    var vy: Double
    var large: Bool
    var tint: PWRGB
    var age: Double
    var maxAge: Double
    var phase: Double
}

private struct PWShootingStar {
    var x: Double      // physical px
    var y: Double      // physical px
    var vx: Double     // px/sec
    var vy: Double     // px/sec
    var age: Double
    var maxAge: Double
    var color: PWRGB
}

private struct PWFloorFlower {
    var x: Double      // physical px
    var age: Double
    var maxAge: Double
    var petalColor: PWRGB
    var phase: Double
}

private struct SteamPuff {
    var x: Double      // physical px
    var y: Double      // physical px
    var vx: Double
    var vy: Double
    var age: Double
    var maxAge: Double
    var size: Int      // 4..8 px
}

private struct WindStreak {
    var x: Double      // physical px
    var y: Double      // physical px
    var vx: Double
    var len: Int
    var age: Double
    var maxAge: Double
}

private struct DroppedSnack {
    var snack: PWSnack
    var x: Double // logical pt
    var y: Double // logical pt (0 = top, 30 = bottom)
    var vx: Double
    var vy: Double
    var grounded: Bool
}

// MARK: - The 30fps Full-Width Interactive Pixel World NSView

final class PixelWorldView: NSView {
    // Hardware layout constants (logical pt; rendered at 2x physical Retina pixels!)
    private let scaleFactor = 2
    private var pixW: Int = 2008
    private let pixH: Int = 60
    private var canvas: PWPixelCanvas

    // Dynamic left UI zones (in logical points: IDLE/GUARD -> Hourglass -> Snack Basket!)
    private var statusEndPt: Double = 70.0
    private var hourglassStartPt: Double = 82.0
    private var hourglassEndPt: Double = 110.0
    private var basketStartPt: Double = 116.0
    private var basketEndPt: Double = 152.0
    private var basketCenterPt: Double { (basketStartPt + basketEndPt) * 0.5 }
    private var stageMinX: Double { max(164.0, basketEndPt + 14.0) }
    private let stageMaxX = 746.0
    private let gaugeZone = 758.0..<838.0
    private let gaugeCenterPt = 802.0
    private let rightStart = 844.0
    private let rightBtnW = 40.0

    // Timers
    private var renderTimer: Timer?
    private var pollTimer: Timer?
    private var holdRepeatTimer: Timer?
    private var lastFrameTime: TimeInterval = CFAbsoluteTimeGetCurrent()
    private var simTime: Double = 0

    // Synced External State
    private let bridge = PixelWorldSharedBridge.shared
    private var keepRunStatus: PWKeepRunStatus?
    private var keepRunAlive: Bool = false
    private var agentState: PWAgentHookState?
    private var weatherCache: PWWeatherCache?
    private var themeMode: String = "auto"
    private var activeTheme: PWTheme = .normal
    private var weatherOverlay: PWTheme? = nil

    // Guest Cameo State (Built-in Original Pixel Black Cat + Optional Custom User Sprites in avatar/guest/)
    private var guestCustomIdle: [PWSpriteRGBA] = []
    private var guestCustomWork: [PWSpriteRGBA] = []
    private var guestCustomHappy: [PWSpriteRGBA] = []
    private var guestPhase: PWGuestPhase = .hidden
    private var guestX: Double = -40.0
    private var guestTargetX: Double = 360.0
    private var guestFacingRight: Bool = true
    private var guestEnterLeft: Bool = true
    private var guestPhaseStart: Double = 0.0
    private var guestVisitDuration: Double = 20.0
    private var guestHappyUntil: TimeInterval = 0
    private var guestNextAutoVisitAt: TimeInterval = CFAbsoluteTimeGetCurrent() + 1800.0
    private var guestSparkleTimer: Double = 0.0

    // Inline Pixel Toolbar State
    private var overlayMode: PWOverlayMode = .none

    // Robot Physics & Autonomous AI State (logical pt!)
    private var botX: Double = 490.0
    private var botTargetX: Double = 490.0
    private var botYOffset: Double = 0.0 // negative = jumping upward!
    private var botVY: Double = 0.0
    private var botFacing: Int = 0
    private var botWalkTimer: Double = 2.0
    private var botNextHopTime: Double = 8.0
    private var botBlinkUntil: Double = 0
    private var botNextBlinkTime: Double = 3.2
    private var botAwakeUntil: Double = CFAbsoluteTimeGetCurrent() + 900 // Awake for 15 min on launch/interaction!
    private var petUntil: Double = 0
    private var reactionText: String?
    private var reactionColor: PWRGB = PWArt.pink
    private var reactionUntil: Double = 0
    private var eatingUntil: Double = 0
    private var floorTapRipple: (x: Double, age: Double)?
    private var watchFireworkUntil: Double = 0
    private var watchFireworkX: Double = 490.0

    // Composite System Load Gauge (CPU + Memory Pressure + Thermal -> red jump + steam!)
    private var prevCPULoad: host_cpu_load_info?
    private var lastMetricsSampleTime: TimeInterval = 0
    private var latestMetrics = PWSystemMetrics(cpu: 0.15, memRatio: 0.5, memPressure: 1, thermal: 0, load: 0.22)
    private var displayedLoad: Double = 0.22
    private var gaugeStyle: PWGaugeStyle = .tachometer
    private var gaugeTestUntil: TimeInterval = 0
    private var gaugeHintText: String?
    private var gaugeHintUntil: TimeInterval = 0
    private var lastGaugeTapTime: TimeInterval = 0
    private var steamPuffs: [SteamPuff] = []
    private var nextSteamTime: Double = 0

    // Music Stage State (CoreAudio universal playback detection -> headphones + head sway, NO leg-tapping!)
    private var audioRunningSince: TimeInterval?
    private var audioSilentSince: TimeInterval?
    private var isMusicPlaying: Bool = false
    private var musicEqLevels: [Double] = Array(repeating: 0.0, count: 40)

    // Finger Swipe Local Wind & Double-Tap Fireworks State
    private var windStreaks: [WindStreak] = []
    private var lastTouchPt: NSPoint?
    private var lastTouchTime: TimeInterval = 0
    private var didSwipeWind: Bool = false
    private var lastFloorTapTime: TimeInterval = 0
    private var lastFloorTapX: Double = 0

    // Random Snack Basket & Drag-to-Feed State
    private var basketSnack: PWSnack = .battery
    private var draggingSnack: (snack: PWSnack, x: Double, y: Double)?
    private var droppedSnacks: [DroppedSnack] = []

    // Particles
    private var weatherParticles: [WeatherParticle] = []
    private var overlayParticles: [WeatherParticle] = []
    private var splashes: [SplashEffect] = []
    private var hearts: [HeartEffect] = []
    private var fireworks: [FireworkBurst] = []
    private var bubbles: [PWPixelBubble] = []
    private var shootingStars: [PWShootingStar] = []
    private var floorFlowers: [PWFloorFlower] = []
    private var nextFireworkTime: Double = 1.5
    private var lastParticleTheme: PWTheme = .normal

    // Touch Tracking
    private var activeTouchStart: NSPoint?
    private var activeTouchStartTime: TimeInterval = 0
    private var isDraggingFromBasket: Bool = false
    private var longPressFired: Bool = false
    private var longPressWorkItem: DispatchWorkItem?
    private var activeHoldRightIndex: Int?

    // Paths
    private let supportDir: URL
    private let avatarDir: URL

    override init(frame frameRect: NSRect) {
        let base = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/KeepRun", isDirectory: true)
        self.supportDir = base
        self.avatarDir = base.appendingPathComponent("avatar", isDirectory: true)
        let w = max(600, Int((frameRect.width * 2).rounded()))
        self.pixW = w
        self.canvas = PWPixelCanvas(width: w, height: 60)

        super.init(frame: frameRect)
        self.allowedTouchTypes = [.direct]
        self.wantsLayer = true
        self.layer?.backgroundColor = NSColor.black.cgColor

        self.themeMode = bridge.settings.themeMode
        if let parsed = PWGaugeStyle(rawValue: bridge.settings.gaugeStyle) {
            self.gaugeStyle = parsed
        }
        let initMinutes = Double(max(10, bridge.settings.guestIntervalMinutes))
        self.guestNextAutoVisitAt = CFAbsoluteTimeGetCurrent() + initMinutes * 60.0 * Double.random(in: 0.85...1.15)
        loadCustomGuestSprites()
        wireStudioBridge()

        pollExternalState()
        seedWeatherParticles(for: activeTheme)
        startEngine()
    }

    private func loadCustomGuestSprites() {
        let dir = avatarDir.appendingPathComponent("guest", isDirectory: true)
        guestCustomIdle = (0..<4).compactMap { PWSpriteRGBA.load(url: dir.appendingPathComponent("idle_\($0).png"), targetSize: 56) }
        guestCustomWork = (0..<2).compactMap { PWSpriteRGBA.load(url: dir.appendingPathComponent("working_\($0).png"), targetSize: 56) }
        guestCustomHappy = (0..<2).compactMap { PWSpriteRGBA.load(url: dir.appendingPathComponent("happy_\($0).png"), targetSize: 56) }
        bridge.usingCustomGuestSprites = !guestCustomIdle.isEmpty
    }

    private func wireStudioBridge() {
        bridge.onSettingsChanged = { [weak self] in
            DispatchQueue.main.async {
                self?.applyBridgeSettings()
            }
        }
        bridge.onSummonGuest = { [weak self] in
            DispatchQueue.main.async {
                self?.summonGuest()
            }
        }
        bridge.onDismissGuest = { [weak self] in
            DispatchQueue.main.async {
                self?.dismissGuest()
            }
        }
        bridge.onReloadCustomGuest = { [weak self] in
            DispatchQueue.main.async {
                self?.loadCustomGuestSprites()
            }
        }
        bridge.onTriggerFirework = { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                let x = Double.random(in: (self.stageMinX + 45)...(self.stageMaxX - 45))
                self.triggerDoubleTapToy(atPtX: x, ptY: 15.0)
                self.watchFireworkX = x
                self.watchFireworkUntil = CFAbsoluteTimeGetCurrent() + 1.8
                self.botAwakeUntil = CFAbsoluteTimeGetCurrent() + 900
            }
        }
        bridge.onTossSnack = { [weak self] in
            DispatchQueue.main.async {
                self?.tossCurrentBasketSnack()
            }
        }
        bridge.onPetRobot = { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                let now = CFAbsoluteTimeGetCurrent()
                self.botAwakeUntil = now + 900
                self.petUntil = now + 4.0
                self.botVY = -70.0
                self.spawnHeartBurst(atPtX: self.botX, count: 4)
            }
        }
        bridge.onTestGaugeSteam = { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                let now = CFAbsoluteTimeGetCurrent()
                self.gaugeTestUntil = now + 3.6
                self.gaugeHintText = "STEAM!"
                self.gaugeHintUntil = now + 2.6
                self.spawnSteamBurst(count: 5)
            }
        }
        bridge.onRefreshWeather = { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                self.lastWeatherTrigger = 0
                self.triggerBackgroundWeatherFetch()
            }
        }
    }

    private func applyBridgeSettings() {
        let s = bridge.settings
        themeMode = s.themeMode
        if let parsed = PWGaugeStyle(rawValue: s.gaugeStyle) {
            gaugeStyle = parsed
        }
        if !s.musicModeEnabled {
            isMusicPlaying = false
        }
        if !s.guestCameoEnabled && guestPhase != .hidden {
            dismissGuest()
        }
        refreshResolvedThemeAndOverlay(updateSnackOnChange: true)
        pushTelemetryToBridge()
    }

    private func tossCurrentBasketSnack() {
        let eatenSnack = basketSnack
        let startX = basketCenterPt
        let targetX = min(stageMaxX - 18, max(stageMinX + 24, botX + (botX > 360 ? -70.0 : 70.0)))
        let launchVX = min(400.0, max(-400.0, (targetX - startX) * 1.45))
        droppedSnacks.append(DroppedSnack(
            snack: eatenSnack,
            x: startX,
            y: 12.0,
            vx: launchVX,
            vy: -78.0,
            grounded: false
        ))
        botAwakeUntil = CFAbsoluteTimeGetCurrent() + 900
        refreshRandomBasketSnack(excluding: eatenSnack)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { false }

    override func layout() {
        super.layout()
        let newW = max(600, Int((bounds.width * 2).rounded()))
        if newW != pixW {
            pixW = newW
            canvas = PWPixelCanvas(width: newW, height: pixH)
            seedWeatherParticles(for: activeTheme)
        }
    }

    func startEngine() {
        renderTimer?.invalidate()
        lastFrameTime = CFAbsoluteTimeGetCurrent()
        renderTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.stepFrame()
        }
        RunLoop.main.add(renderTimer!, forMode: .common)

        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak self] _ in
            self?.pollExternalState()
        }
        RunLoop.main.add(pollTimer!, forMode: .common)
    }

    func stopEngine() {
        renderTimer?.invalidate(); renderTimer = nil
        pollTimer?.invalidate(); pollTimer = nil
        holdRepeatTimer?.invalidate(); holdRepeatTimer = nil
        longPressWorkItem?.cancel(); longPressWorkItem = nil
    }

    // MARK: - External State Polling (KeepRun + Antigravity + Weather + Theme)

    private func pollExternalState() {
        let musicEnabled = bridge.settings.musicModeEnabled
        let musicAppsOnly = bridge.settings.musicAppsOnly
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }
            let kr: PWKeepRunStatus? = Self.decodeJSON(self.supportDir.appendingPathComponent("status.json"))
            let ag: PWAgentHookState? = Self.decodeJSON(self.avatarDir.appendingPathComponent("agent_state.json"))
            let wc: PWWeatherCache? = Self.decodeJSON(self.avatarDir.appendingPathComponent("weather_cache.json"))

            let alive = Self.checkKeepRunAlive()
            let audioActive = musicEnabled
                ? (musicAppsOnly ? Self.isMusicAppPlaying() : Self.isAnySystemAudioPlaying())
                : false

            // Sample composite system load (CPU + Memory Pressure + Thermal) every ~1.2s
            let monoNow = CFAbsoluteTimeGetCurrent()
            var sampledMetrics: PWSystemMetrics? = nil
            if monoNow - self.lastMetricsSampleTime >= 1.15 {
                self.lastMetricsSampleTime = monoNow
                sampledMetrics = self.sampleSystemMetrics()
            }

            // Lazy background weather refresh if > 20 minutes stale
            let nowEpoch = Date().timeIntervalSince1970
            if wc == nil || (nowEpoch - (wc?.fetchedAt ?? 0)) > 1200 {
                self.triggerBackgroundWeatherFetch()
            }

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                let prevAgentState = self.agentState?.state
                self.keepRunStatus = kr
                self.keepRunAlive = alive
                self.agentState = ag
                self.weatherCache = wc

                if let m = sampledMetrics {
                    self.latestMetrics = m
                }

                // Debounced music playback detection (1.2s to enter, 2.0s to exit so short system chimes don't trigger!)
                if audioActive {
                    self.audioSilentSince = nil
                    if self.audioRunningSince == nil { self.audioRunningSince = monoNow }
                    if let since = self.audioRunningSince, (monoNow - since) >= 1.2 {
                        self.isMusicPlaying = true
                        self.botAwakeUntil = max(self.botAwakeUntil, monoNow + 300)
                    }
                } else {
                    self.audioRunningSince = nil
                    if self.isMusicPlaying {
                        if self.audioSilentSince == nil { self.audioSilentSince = monoNow }
                        if let since = self.audioSilentSince, (monoNow - since) >= 2.0 {
                            self.isMusicPlaying = false
                        }
                    }
                }

                // Check automatic manual-theme revert rule (nextDay / fourHours / never)
                self.checkManualThemeAutoRevert()
                self.refreshResolvedThemeAndOverlay(updateSnackOnChange: false)
                self.pushTelemetryToBridge()

                // Wake robot when Antigravity starts thinking/working or finishes!
                if let st = ag?.state, (st == "thinking" || st == "working" || (st == "done" && prevAgentState != "done")) {
                    if let upd = ag?.updatedAt, (nowEpoch - upd) < 15 {
                        self.botAwakeUntil = CFAbsoluteTimeGetCurrent() + 900
                        if st == "done" && prevAgentState != "done" {
                            self.spawnHeartBurst(atPtX: self.botX, count: 4)
                            self.spawnCelebrationFireworks(aroundPtX: self.botX)
                            self.botVY = -65
                        }
                    }
                }
            }
        }
    }

    private func checkManualThemeAutoRevert() {
        let s = bridge.settings
        guard s.themeMode != "auto", s.manualThemeSetAt > 0 else { return }
        let nowEpoch = Date().timeIntervalSince1970
        let shouldRevert: Bool
        switch s.manualThemeRevertMode {
        case "nextDay":
            shouldRevert = !Calendar.current.isDateInToday(Date(timeIntervalSince1970: s.manualThemeSetAt))
        case "fourHours":
            shouldRevert = (nowEpoch - s.manualThemeSetAt) >= 14400
        default:
            shouldRevert = false
        }
        if shouldRevert {
            bridge.selectTheme("auto", notifyWorld: false)
            themeMode = "auto"
        }
    }

    private func liveWeatherTheme(from weather: PWWeatherCache?) -> PWTheme? {
        guard let cond = weather?.condition.lowercased() else { return nil }
        if cond.contains("snow") || cond.contains("sleet") || cond.contains("blizzard") || cond.contains("ice") { return .snow }
        if cond.contains("rain") || cond.contains("drizzle") || cond.contains("shower") || cond.contains("storm") || cond.contains("thunder") { return .rain }
        return nil
    }

    private func refreshResolvedThemeAndOverlay(updateSnackOnChange: Bool) {
        let mode = bridge.settings.themeMode
        themeMode = mode
        let resolved = resolveActiveTheme(mode: mode, weather: weatherCache)
        let newOverlay: PWTheme?
        if mode == "auto" && bridge.settings.overlayWeatherOnHolidays,
           let liveW = liveWeatherTheme(from: weatherCache),
           (resolved == .nye || resolved == .midAutumn || resolved == .halloween) {
            newOverlay = liveW
        } else {
            newOverlay = nil
        }

        if resolved != activeTheme {
            activeTheme = resolved
            seedWeatherParticles(for: resolved)
            if updateSnackOnChange {
                if let special = resolved.exclusiveSnack {
                    basketSnack = special
                } else {
                    refreshRandomBasketSnack(excluding: basketSnack)
                }
            }
        }
        if newOverlay != weatherOverlay {
            weatherOverlay = newOverlay
            overlayParticles = newOverlay.map { makeParticles(for: $0) } ?? []
        }
    }

    private func pushTelemetryToBridge() {
        bridge.activeThemeRaw = activeTheme.rawValue
        bridge.weatherOverlayRaw = weatherOverlay?.rawValue ?? ""
        if let wc = weatherCache {
            bridge.weatherCondition = wc.condition
            bridge.weatherTemp = wc.temp
            bridge.weatherLocation = wc.location
        } else {
            bridge.weatherLocation = bridge.settings.weatherCity
        }
        bridge.cpuPct = Int((latestMetrics.cpu * 100.0).rounded())
        bridge.memPct = Int((latestMetrics.memRatio * 100.0).rounded())
        bridge.compositeLoadPct = Int((latestMetrics.load * 100.0).rounded())
        switch latestMetrics.thermal {
        case 0: bridge.thermalLabel = "正常"
        case 1: bridge.thermalLabel = "温热"
        case 2: bridge.thermalLabel = "偏烫"
        default: bridge.thermalLabel = "过热"
        }
        bridge.isMusicPlaying = isMusicPlaying

        let (mood, _, _) = currentMoodAndLabel(now: CFAbsoluteTimeGetCurrent())
        switch mood {
        case .working: bridge.robotStatusText = "协助任务中"
        case .eating:  bridge.robotStatusText = "开心吃零食"
        case .happy:   bridge.robotStatusText = "被摸头开心"
        case .alert:   bridge.robotStatusText = "网络断开警报"
        case .sleep:   bridge.robotStatusText = "打盹睡觉 ZZZ"
        case .idle:
            if guestPhase == .visiting {
                bridge.robotStatusText = guestCustomIdle.isEmpty ? "和像素小黑猫玩耍中" : "和客串伙伴玩耍中"
            } else if isMusicPlaying {
                bridge.robotStatusText = "戴耳机听歌摇头"
            } else {
                bridge.robotStatusText = "自由漫游中"
            }
        }

        bridge.isGuestVisiting = (guestPhase != .hidden)
        bridge.usingCustomGuestSprites = !guestCustomIdle.isEmpty
        switch guestPhase {
        case .hidden:   bridge.guestStatusText = bridge.settings.guestCameoEnabled ? "等待下次串门" : "已关闭自动串门"
        case .entering: bridge.guestStatusText = "正在跑来串门..."
        case .visiting: bridge.guestStatusText = "正在陪伴小机器人"
        case .leaving:  bridge.guestStatusText = "挥手告别溜走中..."
        }

        bridge.keepRunRunning = keepRunAlive
        bridge.keepRunGuardActive = keepRunAlive && (keepRunStatus?.sleepActive == true)
        bridge.keepRunClamshell = keepRunAlive && (keepRunStatus?.clamshellActive == true)
        bridge.keepRunRemaining = keepRunStatus?.remainingText ?? ""
    }

    private static func decodeJSON<T: Decodable>(_ url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func checkKeepRunAlive() -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        task.arguments = ["-xq", "KeepRun"]
        do {
            try task.run(); task.waitUntilExit()
            return task.terminationStatus == 0
        } catch { return false }
    }

    /// Detects ONLY dedicated music apps outputting audio via CoreAudio Process Object API
    /// (zero permissions! Apple Music / Spotify / NetEase / QQ Music / Kugou / Soda / YesPlayMusic / VOX / etc.,
    ///  explicitly ignoring Bilibili, Safari, Chrome / YouTube!)
    private static func isMusicAppPlaying() -> Bool {
        var listAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &listAddr, 0, nil, &dataSize) == noErr,
              dataSize > 0 else {
            return false
        }

        let count = Int(dataSize) / MemoryLayout<AudioObjectID>.size
        var processObjs = [AudioObjectID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &listAddr, 0, nil, &dataSize, &processObjs) == noErr else {
            return false
        }

        var runAddr = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyIsRunningOutput,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var bidAddr = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyBundleID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        for obj in processObjs {
            var isRunning: UInt32 = 0
            var rSize = UInt32(MemoryLayout<UInt32>.size)
            guard AudioObjectGetPropertyData(obj, &runAddr, 0, nil, &rSize, &isRunning) == noErr,
                  isRunning != 0 else {
                continue
            }

            var bidRef: Unmanaged<CFString>?
            var bSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            if AudioObjectGetPropertyData(obj, &bidAddr, 0, nil, &bSize, &bidRef) == noErr,
               let cfStr = bidRef?.takeRetainedValue() {
                let bid = (cfStr as String).lowercased()
                if isDedicatedMusicBundleID(bid) {
                    return true
                }
            }
        }
        return false
    }

    /// Fallback all-audio check when user toggles "全部系统音频" in Pixel World Studio
    private static func isAnySystemAudioPlaying() -> Bool {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let st1 = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID)
        guard st1 == noErr, deviceID != 0 else { return false }

        var isRunning: UInt32 = 0
        var runSize = UInt32(MemoryLayout<UInt32>.size)
        var runAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let st2 = AudioObjectGetPropertyData(deviceID, &runAddr, 0, nil, &runSize, &isRunning)
        return st2 == noErr && isRunning != 0
    }

    private static func isDedicatedMusicBundleID(_ bid: String) -> Bool {
        guard !bid.isEmpty else { return false }
        // Explicitly never trigger for browsers or video apps (Bilibili, Safari, Chrome/YouTube, etc.)
        let excluded = ["bilibili", "safari", "webkit", "chrome", "firefox", "arc", "edge", "brave", "opera", "vivaldi", "iina", "vlc", "quicktime"]
        for ex in excluded where bid.contains(ex) {
            return false
        }
        // Dedicated music player bundle IDs
        let musicHints = [
            "com.apple.music",
            "com.apple.itunes",
            "spotify",
            "163music",
            "netease",
            "qqmusic",
            "kugou",
            "kuwo",
            "luna.music",
            "bytedance.music",
            "soda",
            "coppertino.vox",
            "tidal",
            "qobuz",
            "yesplaymusic",
            "lxmusic",
            "toside.music",
            "cider",
            "listen1",
            "roon",
            "audirvana",
            "foobar2000",
            "music.app",
            ".music"
        ]
        for hint in musicHints where bid.contains(hint) {
            return true
        }
        return false
    }

    /// Composite CPU + Memory Pressure + Thermal evaluator calibrated for Apple Silicon Macs
    private func sampleSystemMetrics() -> PWSystemMetrics {
        // 1. CPU delta via mach host_statistics
        var cpuBusy = latestMetrics.cpu
        var cpuSize = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        var cpuInfo = host_cpu_load_info()
        let cpuRes = withUnsafeMutablePointer(to: &cpuInfo) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(cpuSize)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &cpuSize)
            }
        }
        if cpuRes == KERN_SUCCESS {
            if let prev = prevCPULoad {
                let u = Double(cpuInfo.cpu_ticks.0 &- prev.cpu_ticks.0)
                let s = Double(cpuInfo.cpu_ticks.1 &- prev.cpu_ticks.1)
                let id = Double(cpuInfo.cpu_ticks.2 &- prev.cpu_ticks.2)
                let n = Double(cpuInfo.cpu_ticks.3 &- prev.cpu_ticks.3)
                let tot = u + s + id + n
                if tot > 0 {
                    cpuBusy = min(1.0, max(0.0, (u + s + n) / tot))
                }
            }
            prevCPULoad = cpuInfo
        }

        // 2. Memory ratio + macOS kernel memory pressure level (1=normal, 2=warn, 4=critical)
        var vmStats = vm_statistics64()
        var vmCount = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let vmRes = withUnsafeMutablePointer(to: &vmStats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(vmCount)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &vmCount)
            }
        }
        var memRatio = latestMetrics.memRatio
        if vmRes == KERN_SUCCESS {
            let pageSize = UInt64(vm_kernel_page_size)
            let totalMem = max(1.0, Double(ProcessInfo.processInfo.physicalMemory))
            let appPages = vmStats.internal_page_count >= vmStats.purgeable_count
                ? (vmStats.internal_page_count - vmStats.purgeable_count)
                : vmStats.internal_page_count
            let usedBytes = Double(UInt64(appPages) + UInt64(vmStats.wire_count) + UInt64(vmStats.compressor_page_count)) * Double(pageSize)
            memRatio = min(1.0, max(0.0, usedBytes / totalMem))
        }
        var pressureLevel: Int32 = 1
        var pSize = MemoryLayout<Int32>.size
        sysctlbyname("kern.memorystatus_vm_pressure_level", &pressureLevel, &pSize, nil, 0)

        let memDrive: Double
        if pressureLevel >= 4 {
            memDrive = 0.94
        } else if pressureLevel == 2 {
            // 8GB Apple Silicon normally sits around 75-84% cached/compressed with level 2; keep calm!
            memDrive = min(0.55, 0.28 + max(0.0, memRatio - 0.76) * 1.4)
        } else {
            memDrive = min(0.28, max(0.0, (memRatio - 0.50) * 0.6))
        }

        // 3. Thermal state boost (real heat drives needle up cleanly)
        let thermalState = ProcessInfo.processInfo.thermalState
        let thermalDrive: Double
        switch thermalState {
        case .nominal:  thermalDrive = 0.0
        case .fair:     thermalDrive = 0.58
        case .serious:  thermalDrive = 0.86
        case .critical: thermalDrive = 1.00
        @unknown default: thermalDrive = 0.0
        }

        // Balanced M1 8-core CPU curve: 15%->0.13, 30%->0.33, 45%->0.53, 60%->0.73 (red!), 80%+->1.0
        let cpuDrive = min(1.0, max(0.0, (cpuBusy - 0.05) / 0.75))

        // Composite score + peak bottleneck overrides (idle 30% CPU stays calmly around ~34%!)
        var load = cpuDrive * 0.72 + memDrive * 0.28
        load = max(load, cpuDrive * 0.98)
        load = max(load, thermalDrive)
        if pressureLevel >= 4 { load = max(load, 0.90) }
        load = min(1.0, max(0.06, load))

        return PWSystemMetrics(
            cpu: cpuBusy,
            memRatio: memRatio,
            memPressure: Int(pressureLevel),
            thermal: thermalState.rawValue,
            load: load
        )
    }

    private func currentGaugeRedThreshold() -> Double {
        switch bridge.settings.gaugeSensitivity {
        case "sensitive": return 0.62
        case "strict":    return 0.82
        default:          return 0.72
        }
    }

    private func toggleGaugeStyle() {
        gaugeStyle = (gaugeStyle == .tachometer) ? .valve : .tachometer
        bridge.updateSettings({ $0.gaugeStyle = self.gaugeStyle.rawValue }, notifyWorld: false)
        gaugeHintText = (gaugeStyle == .tachometer) ? "DIAL" : "VALVE"
        gaugeHintUntil = CFAbsoluteTimeGetCurrent() + 2.2
        spawnSteamBurst(count: 3)
    }

    private func spawnSteamBurst(count: Int) {
        let cx = gaugeCenterPt * 2.0
        for _ in 0..<count {
            let side: Double = Bool.random() ? 1.0 : -1.0
            let startX: Double
            let startY: Double
            if gaugeStyle == .tachometer {
                startX = cx + side * Double.random(in: 8...30)
                startY = Double.random(in: 8...14)
            } else {
                startX = cx + side * Double.random(in: 8...16)
                startY = Double.random(in: 4...10)
            }
            steamPuffs.append(SteamPuff(
                x: startX,
                y: startY,
                vx: side * Double.random(in: 24...54),
                vy: -Double.random(in: 14...28),
                age: 0,
                maxAge: Double.random(in: 0.50...0.80),
                size: Int.random(in: 6...10)
            ))
        }
    }

    private var lastWeatherTrigger: TimeInterval = 0
    private func triggerBackgroundWeatherFetch() {
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastWeatherTrigger > 90 else { return }
        lastWeatherTrigger = now
        let exe = avatarDir.appendingPathComponent("keeprun-avatar")
        guard FileManager.default.isExecutableFile(atPath: exe.path) else { return }
        let p = Process()
        p.executableURL = exe
        p.arguments = ["--weather-fetch"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
    }

    private func resolveActiveTheme(mode: String, weather: PWWeatherCache?) -> PWTheme {
        if mode != "auto", let forced = PWTheme(rawValue: mode) {
            return forced
        }
        let now = Date()
        let cal = Calendar.current
        let y = cal.component(.year, from: now)
        let m = cal.component(.month, from: now)
        let d = cal.component(.day, from: now)
        let md = m * 100 + d

        if md >= 1222 && md <= 1226 { return .christmas }
        if (md >= 1231 || md <= 102) || (md >= 1001 && md <= 1003) { return .nye }
        if (md >= 1029 && md <= 1031) || md == 1101 { return .halloween }

        let cny: [Int: (Int, Int)] = [2025: (1,29), 2026: (2,17), 2027: (2,6), 2028: (1,26), 2029: (2,13), 2030: (2,3)]
        if let (cm, cd) = cny[y], let dt = cal.date(from: DateComponents(year: y, month: cm, day: cd)) {
            let diff = cal.dateComponents([.day], from: dt, to: now).day ?? 99
            if diff >= -1 && diff <= 5 { return .cny }
        }
        let mid: [Int: (Int, Int)] = [2025: (10,6), 2026: (9,25), 2027: (9,15), 2028: (10,3), 2029: (9,22), 2030: (9,12)]
        if let (mm, mdDay) = mid[y], let dt = cal.date(from: DateComponents(year: y, month: mm, day: mdDay)) {
            let diff = cal.dateComponents([.day], from: dt, to: now).day ?? 99
            if diff >= -1 && diff <= 1 { return .midAutumn }
        }

        if let cond = weather?.condition.lowercased() {
            if cond.contains("snow") || cond.contains("sleet") || cond.contains("blizzard") || cond.contains("ice") { return .snow }
            if cond.contains("rain") || cond.contains("drizzle") || cond.contains("shower") || cond.contains("storm") || cond.contains("thunder") { return .rain }
        }

        if (m == 3 && d >= 15) || m == 4 { return .sakura }
        return .normal
    }

    private func setThemeMode(_ mode: String) {
        bridge.selectTheme(mode, notifyWorld: false)
        refreshResolvedThemeAndOverlay(updateSnackOnChange: true)
        if mode == "auto" {
            lastWeatherTrigger = 0
            triggerBackgroundWeatherFetch()
        }
        pushTelemetryToBridge()
    }

    private func refreshRandomBasketSnack(excluding prev: PWSnack) {
        if let special = activeTheme.exclusiveSnack, special != prev, Double.random(in: 0..<1) < 0.45 {
            basketSnack = special
            return
        }
        var pool = PWSnack.core
        if let special = activeTheme.exclusiveSnack { pool.append(special) }
        basketSnack = pool.filter { $0 != prev }.randomElement() ?? .battery
    }

    // MARK: - 30fps Simulation Step

    private func stepFrame() {
        let now = CFAbsoluteTimeGetCurrent()
        let dt = min(0.08, max(0.005, now - lastFrameTime))
        lastFrameTime = now
        simTime += dt

        stepRobotAndSnacks(dt: dt, now: now)
        stepGuestCameo(dt: dt, now: now)
        stepGaugeAndMusic(dt: dt, now: now)
        stepWeather(dt: dt)
        renderToCanvas(now: now)
        needsDisplay = true
    }

    // MARK: - Guest Cameo Choreography (Built-in Pixel Black Cat + Optional Custom User Sprites)

    private func summonGuest() {
        loadCustomGuestSprites()
        guard guestPhase == .hidden || guestPhase == .leaving else { return }
        let now = CFAbsoluteTimeGetCurrent()
        let enterFromLeft = (botX > (stageMinX + stageMaxX) * 0.5)
        guestEnterLeft = enterFromLeft
        guestX = enterFromLeft ? (stageMinX - 24.0) : (stageMaxX + 24.0)
        let desiredX = enterFromLeft ? (botX - 42.0) : (botX + 42.0)
        guestTargetX = min(stageMaxX - 28.0, max(stageMinX + 28.0, desiredX))
        guestFacingRight = enterFromLeft
        guestPhase = .entering
        guestPhaseStart = simTime
        guestVisitDuration = Double.random(in: 18.0...24.0)
        guestHappyUntil = now + 2.0
        botAwakeUntil = now + 900
        pushTelemetryToBridge()
    }

    private func dismissGuest() {
        guard guestPhase == .entering || guestPhase == .visiting else { return }
        guestPhase = .leaving
        guestPhaseStart = simTime
        let exitRight = guestEnterLeft
        guestTargetX = exitRight ? (stageMaxX + 34.0) : (stageMinX - 34.0)
        guestFacingRight = exitRight
        spawnHeartBurst(atPtX: guestX, count: 2)
        pushTelemetryToBridge()
    }

    private func stepGuestCameo(dt: Double, now: TimeInterval) {
        switch guestPhase {
        case .hidden:
            if bridge.settings.guestCameoEnabled && overlayMode == .none && now >= guestNextAutoVisitAt {
                summonGuest()
            }

        case .entering:
            let desired = guestEnterLeft ? (botX - 42.0) : (botX + 42.0)
            guestTargetX = min(stageMaxX - 28.0, max(stageMinX + 28.0, desired))
            let dx = guestTargetX - guestX
            let speed = 74.0
            guestFacingRight = dx >= 0
            if abs(dx) > 3.0 {
                guestX += (dx > 0 ? 1.0 : -1.0) * min(abs(dx), speed * dt)
                if !guestCustomIdle.isEmpty {
                    guestSparkleTimer += dt
                    if guestSparkleTimer >= 0.16 {
                        guestSparkleTimer = 0
                        spawnGuestSparkle(atPtX: guestX + (guestFacingRight ? -10 : 10))
                    }
                }
            } else {
                guestPhase = .visiting
                guestPhaseStart = simTime
                guestHappyUntil = now + 3.2
                guestFacingRight = (botX >= guestX)
                botAwakeUntil = now + 900
                botVY = -58.0
                spawnHeartBurst(atPtX: (guestX + botX) * 0.5, count: 3)
                pushTelemetryToBridge()
            }

        case .visiting:
            guestFacingRight = (botX >= guestX)
            let dist = abs(botX - guestX)
            if dist < 28.0 {
                let pushDir = (guestX < botX) ? -1.0 : 1.0
                guestX = min(stageMaxX - 26.0, max(stageMinX + 26.0, guestX + pushDir * 40.0 * dt))
            }
            guestSparkleTimer += dt
            if guestSparkleTimer >= 0.85 {
                guestSparkleTimer = 0
                if !guestCustomIdle.isEmpty {
                    spawnGuestSparkle(atPtX: guestX + Double.random(in: -12...12))
                }
            }
            if (simTime - guestPhaseStart) >= guestVisitDuration {
                dismissGuest()
            }

        case .leaving:
            let dx = guestTargetX - guestX
            let speed = 82.0
            if abs(dx) > 3.0 {
                guestX += (dx > 0 ? 1.0 : -1.0) * min(abs(dx), speed * dt)
                if !guestCustomIdle.isEmpty {
                    guestSparkleTimer += dt
                    if guestSparkleTimer >= 0.16 {
                        guestSparkleTimer = 0
                        spawnGuestSparkle(atPtX: guestX + (guestFacingRight ? -10 : 10))
                    }
                }
            } else {
                guestPhase = .hidden
                let baseSec = Double(max(10, bridge.settings.guestIntervalMinutes)) * 60.0
                guestNextAutoVisitAt = now + baseSec * Double.random(in: 0.85...1.20)
                pushTelemetryToBridge()
            }
        }
    }

    private func spawnGuestSparkle(atPtX x: Double) {
        let col = Bool.random() ? PWArt.gold : PWArt.pink
        hearts.append(HeartEffect(
            x: x + Double.random(in: -6...6),
            y: Double.random(in: 10...22),
            vy: -Double.random(in: 12...24),
            age: 0,
            color: col,
            isCrumb: true
        ))
    }

    private func stepGaugeAndMusic(dt: Double, now: TimeInterval) {
        // 1. Smoothly damp needle toward live composite load (or 94% during manual double-tap steam test!)
        let targetLoad = (now < gaugeTestUntil) ? 0.94 : latestMetrics.load
        displayedLoad += (targetLoad - displayedLoad) * min(1.0, dt * 6.5)

        let redT = currentGaugeRedThreshold()
        // Emit white pixel steam clouds continuously when overloaded (>= redT)!
        if displayedLoad >= redT && simTime >= nextSteamTime {
            spawnSteamBurst(count: displayedLoad >= (redT + 0.15) ? 2 : 1)
            nextSteamTime = simTime + (displayedLoad >= (redT + 0.15) ? 0.14 : 0.24)
        }

        // Step rising steam puffs
        for i in (0..<steamPuffs.count).reversed() {
            steamPuffs[i].age += dt
            steamPuffs[i].x += steamPuffs[i].vx * dt
            steamPuffs[i].y += steamPuffs[i].vy * dt
            steamPuffs[i].vx *= exp(-dt * 1.4)
            if steamPuffs[i].age >= steamPuffs[i].maxAge || steamPuffs[i].y < -10 {
                steamPuffs.remove(at: i)
            }
        }

        // 2. Smooth organic equalizer bars for the minimal OLED music stage
        for i in musicEqLevels.indices {
            if isMusicPlaying {
                let f = Double(i) * 0.55
                let beat = (sin(simTime * 5.2 + f) + 1.0) * 0.32
                    + (sin(simTime * 8.7 - f * 1.4) + 1.0) * 0.24
                    + (cos(simTime * 3.1 + f * 0.7) + 1.0) * 0.18
                let target = min(1.0, max(0.08, beat))
                musicEqLevels[i] += (target - musicEqLevels[i]) * min(1.0, dt * 14.0)
            } else {
                musicEqLevels[i] = max(0.0, musicEqLevels[i] - dt * 3.5)
            }
        }
    }

    private enum LiveRobotMood {
        case idle, working, eating, happy, sleep, alert
    }

    private func currentMoodAndLabel(now: TimeInterval) -> (LiveRobotMood, String?, PWRGB) {
        let epochNow = Date().timeIntervalSince1970

        if now < eatingUntil {
            return (.eating, reactionText, reactionColor)
        }
        if now < petUntil {
            return (.happy, nil, PWArt.pink)
        }
        if keepRunAlive && keepRunStatus?.sleepActive == true && keepRunStatus?.networkState == "offline" {
            return (.alert, "OFFLINE!", PWArt.red)
        }
        if let ag = agentState, let upd = ag.updatedAt {
            let age = epochNow - upd
            let dots = String(repeating: ".", count: (Int(simTime * 2.2) % 3) + 1)
            switch ag.state {
            case "thinking" where age < 180:
                return (.working, "THINKING\(dots)", PWArt.cream)
            case "working" where age < 180:
                return (.working, "RUNNING\(dots)", PWArt.cream)
            case "done" where age < 8:
                return (.happy, "DONE!", PWArt.pink)
            default:
                break
            }
        }
        if keepRunAlive && keepRunStatus?.sleepActive == true {
            if let cnt = keepRunStatus?.boundProcessCount, cnt > 0 {
                let dots = String(repeating: ".", count: (Int(simTime * 2.2) % 3) + 1)
                return (.working, "TASK\(dots)", PWArt.cream)
            }
        }

        // Sleep only if NOT recently woken by user interaction or Antigravity activity
        if now > botAwakeUntil {
            if let upd = agentState?.updatedAt, (epochNow - upd) > 600 {
                return (.sleep, nil, PWArt.cream)
            }
            let hr = Calendar.current.component(.hour, from: Date())
            if hr >= 1 && hr < 6 {
                return (.sleep, nil, PWArt.cream)
            }
        }

        return (.idle, nil, PWArt.cream)
    }

    private func stepRobotAndSnacks(dt: Double, now: TimeInterval) {
        let (mood, _, _) = currentMoodAndLabel(now: now)

        // 1. Step dropped snacks physics (gravity + floor bounce)
        for i in droppedSnacks.indices {
            if !droppedSnacks[i].grounded {
                droppedSnacks[i].vy += 260.0 * dt
                droppedSnacks[i].x += droppedSnacks[i].vx * dt
                droppedSnacks[i].y += droppedSnacks[i].vy * dt
                droppedSnacks[i].x = min(stageMaxX, max(stageMinX, droppedSnacks[i].x))
                if droppedSnacks[i].y >= 20.0 {
                    droppedSnacks[i].y = 20.0
                    if abs(droppedSnacks[i].vy) > 35.0 {
                        droppedSnacks[i].vy = -droppedSnacks[i].vy * 0.42
                        droppedSnacks[i].vx *= 0.65
                    } else {
                        droppedSnacks[i].vy = 0
                        droppedSnacks[i].vx = 0
                        droppedSnacks[i].grounded = true
                    }
                }
            }
        }

        // 2. Robot Jump Gravity
        if botYOffset < 0 || botVY < 0 {
            botVY += 280.0 * dt
            botYOffset += botVY * dt
            if botYOffset >= 0 {
                botYOffset = 0
                botVY = 0
            }
        }

        // 3. Robot Blinking
        if simTime > botNextBlinkTime {
            botBlinkUntil = simTime + 0.16
            botNextBlinkTime = simTime + Double.random(in: 2.6...5.4)
        }

        // 4. Robot Movement & AI
        if let targetSnack = droppedSnacks.first {
            // Sprint excitedly toward the dropped snack!
            let dx = targetSnack.x - botX
            if abs(dx) > 10.0 {
                let speed = 155.0
                botFacing = dx > 0 ? 1 : -1
                botX += Double(botFacing) * min(abs(dx), speed * dt)
            } else if targetSnack.grounded || targetSnack.y > 14.0 {
                // CHOMP! Eat the snack!
                let eaten = droppedSnacks.removeFirst()
                let react = eaten.snack.reaction
                reactionText = react.text
                reactionColor = react.color
                reactionUntil = now + 3.2
                eatingUntil = now + 2.4
                botAwakeUntil = now + 900
                botVY = -72.0
                botFacing = 0
                HapticFeedback.instance.tap(type: .weak)
                spawnHeartBurst(atPtX: botX, count: 4)
                spawnSnackCrumbs(atPtX: eaten.x, color: react.color)
            }
        } else if let drag = draggingSnack {
            // Watch the dragged snack curiously!
            botAwakeUntil = now + 900
            let dx = drag.x - botX
            botFacing = abs(dx) < 12 ? 0 : (dx > 0 ? 1 : -1)
        } else if mood == .idle {
            // If user just launched a firework nearby, pause and watch it happily!
            if now < watchFireworkUntil {
                botFacing = abs(watchFireworkX - botX) < 18 ? 0 : (watchFireworkX > botX ? 1 : -1)
            } else if guestPhase == .visiting {
                // Pause wandering and happily face our visiting guest!
                botFacing = (guestX > botX) ? 1 : -1
                botTargetX = botX
            } else {
                // Autonomous Free Roaming & Hopscotch across the full playground!
                let dx = botTargetX - botX
                if abs(dx) > 2.5 {
                    let walkSpeed = isMusicPlaying ? 38.0 : 48.0
                    botFacing = dx > 0 ? 1 : -1
                    botX += Double(botFacing) * min(abs(dx), walkSpeed * dt)
                } else {
                    botFacing = 0
                    botWalkTimer -= dt
                    if botWalkTimer <= 0 {
                        // When vibing to music, pause longer in place so you can enjoy the cute head sway!
                        let nextX = Double.random(in: (stageMinX + 20)...(stageMaxX - 20))
                        botTargetX = nextX
                        botWalkTimer = isMusicPlaying ? Double.random(in: 5.5...10.5) : Double.random(in: 2.2...5.5)
                    }
                }
                // Occasional playful little hop (skipped while calmly vibing to music)!
                if !isMusicPlaying && simTime > botNextHopTime && botYOffset == 0 {
                    botVY = -55.0
                    botNextHopTime = simTime + Double.random(in: 7.5...14.0)
                }
            }
        } else if mood == .working {
            // Gently face right toward the `THINKING...` label
            botFacing = 1
            // Keep enough room on the right for the `THINKING...` text
            let maxWorkX = stageMaxX - 115.0
            if botX > maxWorkX {
                botX -= min(botX - maxWorkX, 120.0 * dt)
            }
        } else if mood == .happy || mood == .eating {
            botFacing = 0
            if botYOffset == 0 && Int(simTime * 3.0) % 2 == 0 {
                botVY = -48.0
            }
        } else {
            botFacing = 0
        }

        // 5. Step Floating Hearts / Crumbs / Floor Tap Ripple
        for i in (0..<hearts.count).reversed() {
            hearts[i].age += dt
            hearts[i].y += hearts[i].vy * dt
            if hearts[i].isCrumb {
                hearts[i].vy += 190.0 * dt
            }
            if hearts[i].age > (hearts[i].isCrumb ? 0.55 : 1.15) {
                hearts.remove(at: i)
            }
        }
        if var rip = floorTapRipple {
            rip.age += dt
            floorTapRipple = rip.age < 0.45 ? rip : nil
        }
    }

    // MARK: - Full-Width Seamless 30fps Weather & Festival Physics

    private func seedWeatherParticles(for theme: PWTheme) {
        weatherParticles = makeParticles(for: theme)
        splashes.removeAll()
        fireworks.removeAll()
        lastParticleTheme = theme
    }

    private func makeParticles(for theme: PWTheme) -> [WeatherParticle] {
        var result: [WeatherParticle] = []
        let w = Double(pixW)
        switch theme {
        case .rain:
            for _ in 0..<42 {
                let speed = Double.random(in: 170...270)
                result.append(WeatherParticle(
                    x: Double.random(in: 0..<w),
                    y: Double.random(in: 0..<60),
                    vx: -speed * 0.28,
                    vy: speed,
                    size: Bool.random() ? 2 : 1,
                    phase: Double.random(in: 0..<6.28),
                    kind: Int.random(in: 0...1)
                ))
            }
        case .snow, .christmas:
            for _ in 0..<48 {
                let depth = Int.random(in: 0...2)
                let vy = depth == 0 ? Double.random(in: 14...22) : (depth == 1 ? Double.random(in: 22...34) : Double.random(in: 30...42))
                result.append(WeatherParticle(
                    x: Double.random(in: 0..<w),
                    y: Double.random(in: 0..<60),
                    vx: Double.random(in: -14...(-4)),
                    vy: vy,
                    size: depth,
                    phase: Double.random(in: 0..<6.28),
                    kind: depth
                ))
            }
        case .cny:
            for _ in 0..<36 {
                let depth = Int.random(in: 0...1)
                result.append(WeatherParticle(
                    x: Double.random(in: 0..<w),
                    y: Double.random(in: 0..<60),
                    vx: Double.random(in: -12...(-4)),
                    vy: Double.random(in: 16...30),
                    size: depth,
                    phase: Double.random(in: 0..<6.28),
                    kind: depth
                ))
            }
        case .sakura:
            for _ in 0..<34 {
                result.append(WeatherParticle(
                    x: Double.random(in: 0..<w),
                    y: Double.random(in: 0..<60),
                    vx: Double.random(in: -46...(-20)),
                    vy: Double.random(in: 16...30),
                    size: Int.random(in: 0...1),
                    phase: Double.random(in: 0..<6.28),
                    kind: Int.random(in: 0...3)
                ))
            }
        case .halloween:
            for _ in 0..<30 {
                result.append(WeatherParticle(
                    x: Double.random(in: 0..<w),
                    y: Double.random(in: 0..<60),
                    vx: Double.random(in: -10...10),
                    vy: -Double.random(in: 14...28),
                    size: Int.random(in: 1...2),
                    phase: Double.random(in: 0..<6.28),
                    kind: Int.random(in: 0...1)
                ))
            }
        case .midAutumn:
            for _ in 0..<38 {
                result.append(WeatherParticle(
                    x: Double.random(in: 0..<w),
                    y: Double.random(in: 2..<38),
                    vx: 0,
                    vy: 0,
                    size: Int.random(in: 1...2),
                    phase: Double.random(in: 0..<6.28),
                    kind: Int.random(in: 0...1)
                ))
            }
        case .nye:
            for _ in 0..<24 {
                result.append(WeatherParticle(
                    x: Double.random(in: 0..<w),
                    y: Double.random(in: 2..<36),
                    vx: 0,
                    vy: 0,
                    size: 1,
                    phase: Double.random(in: 0..<6.28),
                    kind: Int.random(in: 0...1)
                ))
            }
        case .normal:
            break
        }
        return result
    }

    private func uiRoofPixelRanges() -> [(x0: Double, x1: Double, roofY: Double)] {
        if overlayMode != .none { return [] }
        // Physical px ranges of left KeepRun, hourglass, basket, and 4 right icons + robot head!
        let botPxX = botX * 2.0
        let botTopY = (activeTheme.hasTopHat ? 12.0 : 4.0) + botYOffset * 2.0
        return [
            (18, statusEndPt * 2.0, 14),
            (hourglassStartPt * 2.0, hourglassEndPt * 2.0, 14),
            (basketStartPt * 2.0, basketEndPt * 2.0, 14),
            (botPxX - 20, botPxX + 20, max(4, botTopY)),
            (1558, 1650, 12),
            (1696, 1756, 14),
            (1776, 1836, 14),
            (1856, 1916, 14),
            (1936, 1996, 14),
        ]
    }

    private func stepWeather(dt: Double) {
        let w = Double(pixW)

        // Step fingertip wind streak trails
        for i in (0..<windStreaks.count).reversed() {
            windStreaks[i].age += dt
            windStreaks[i].x += windStreaks[i].vx * dt
            if windStreaks[i].age >= windStreaks[i].maxAge {
                windStreaks.remove(at: i)
            }
        }

        stepParticleList(&weatherParticles, theme: activeTheme, dt: dt, w: w, roofs: (activeTheme == .rain) ? uiRoofPixelRanges() : [])
        if let over = weatherOverlay {
            stepParticleList(&overlayParticles, theme: over, dt: dt, w: w, roofs: (over == .rain) ? uiRoofPixelRanges() : [])
        }
        stepSplashesAndFireworks(dt: dt, w: w)
    }

    private func stepParticleList(_ list: inout [WeatherParticle], theme: PWTheme, dt: Double, w: Double, roofs: [(x0: Double, x1: Double, roofY: Double)]) {
        let dragX = exp(-dt * 2.9)
        let dragY = exp(-dt * 3.4)

        for i in list.indices {
            var p = list[i]
            if abs(p.boostVX) > 0.5 { p.boostVX *= dragX } else { p.boostVX = 0 }
            if abs(p.boostVY) > 0.5 { p.boostVY *= dragY } else { p.boostVY = 0 }

            switch theme {
            case .rain:
                let prevY = p.y
                p.x += (p.vx + p.boostVX) * dt
                p.y += max(20.0, p.vy + p.boostVY) * dt

                var splashed = false
                for roof in roofs {
                    if p.x >= roof.x0 && p.x <= roof.x1 && prevY < roof.roofY && p.y >= roof.roofY {
                        if Double.random(in: 0..<1) < 0.35 {
                            splashes.append(SplashEffect(x: p.x, y: roof.roofY, age: 0, maxAge: 0.22, color: PWArt.rainLt))
                            splashed = true
                            break
                        }
                    }
                }
                if splashed || p.y >= 58 {
                    if !splashed && Double.random(in: 0..<1) < 0.55 {
                        splashes.append(SplashEffect(x: p.x, y: 57, age: 0, maxAge: 0.22, color: PWArt.rainLt))
                    }
                    p.x = Double.random(in: 0..<(w + 60))
                    p.y = Double.random(in: -14...(-2))
                    p.boostVX = 0; p.boostVY = 0
                }
                if p.x < -10 { p.x += w + 20 }
                if p.x > w + 10 { p.x -= w + 20 }

            case .snow, .christmas, .cny:
                p.phase += dt * (1.8 + abs(p.boostVX) * 0.025)
                p.x += (p.vx + sin(p.phase) * 14.0 + p.boostVX) * dt
                p.y += (p.vy + p.boostVY) * dt
                if p.y < -12 { p.y = -4; p.boostVY = max(0, p.boostVY) }
                if p.y >= 60 {
                    p.y = Double.random(in: -8...(-2))
                    p.x = Double.random(in: 0..<w)
                    p.boostVX = 0; p.boostVY = 0
                }
                if p.x < -6 { p.x += w + 12 }
                if p.x > w + 6 { p.x -= w + 12 }

            case .sakura:
                p.phase += dt * (2.6 + abs(p.boostVX) * 0.03)
                p.x += (p.vx + sin(p.phase) * 18.0 + p.boostVX) * dt
                p.y += (p.vy + cos(p.phase * 0.8) * 6.0 + p.boostVY) * dt
                if p.y < -14 { p.y = -4; p.boostVY = max(0, p.boostVY) }
                if p.y >= 60 {
                    p.y = Double.random(in: -10...(-2))
                    p.x = Double.random(in: 0..<(w + 120))
                    p.boostVX = 0; p.boostVY = 0
                }
                if p.x < -12 { p.x += w + 24 }
                if p.x > w + 12 { p.x -= w + 24 }

            case .halloween:
                p.phase += dt * 2.2
                p.x += (sin(p.phase) * 12.0 + p.boostVX) * dt
                p.y += (p.vy + p.boostVY) * dt
                if p.y < -6 {
                    p.y = 62
                    p.x = Double.random(in: 0..<w)
                    p.boostVX = 0; p.boostVY = 0
                }
                if p.x < -8 { p.x += w + 16 }
                if p.x > w + 8 { p.x -= w + 16 }

            case .midAutumn, .nye:
                p.phase += dt * 2.0

            case .normal:
                break
            }
            list[i] = p
        }
    }

    private func stepSplashesAndFireworks(dt: Double, w: Double) {

        // Step rain splashes
        for i in (0..<splashes.count).reversed() {
            splashes[i].age += dt
            if splashes[i].age >= splashes[i].maxAge {
                splashes.remove(at: i)
            }
        }

        // Step CNY / New Year (and Antigravity Done / Double-Tap!) crisp round fireworks
        if activeTheme == .cny || activeTheme == .nye {
            if simTime > nextFireworkTime {
                let fx = Double.random(in: 160...(w - 200))
                let fy = Double.random(in: 24...30)
                let palettes: [(PWRGB, PWRGB)] = (activeTheme == .cny)
                    ? [(PWArt.gold, PWArt.red), (PWArt.red, PWArt.cream)]
                    : [(PWArt.gold, PWArt.pink), (PWArt.cyan, PWArt.cream), (PWArt.red, PWArt.gold), (PWArt.green, PWArt.gold)]
                let pair = palettes.randomElement() ?? (PWArt.gold, PWArt.red)
                fireworks.append(FireworkBurst(
                    cx: fx,
                    cy: fy,
                    age: 0,
                    colorA: pair.0,
                    colorB: pair.1,
                    radius: Double.random(in: 20.0...25.0),
                    seed: Int.random(in: 0...99)
                ))
                nextFireworkTime = simTime + (activeTheme == .nye ? Double.random(in: 1.0...2.0) : Double.random(in: 1.6...3.0))
            }
        }
        for i in (0..<fireworks.count).reversed() {
            fireworks[i].age += dt
            if fireworks[i].age > 1.28 {
                fireworks.remove(at: i)
            }
        }

        // Step floating pixel bubbles (sway, drift upward, pop cleanly into droplets!)
        for i in (0..<bubbles.count).reversed() {
            bubbles[i].age += dt
            bubbles[i].phase += dt * 3.2
            bubbles[i].x += (bubbles[i].vx + sin(bubbles[i].phase) * 14.0) * dt
            bubbles[i].y += bubbles[i].vy * dt
            bubbles[i].vx *= exp(-dt * 2.2)
            if bubbles[i].age >= bubbles[i].maxAge || bubbles[i].y < 5.0 {
                // Pop into tiny crisp sparkle droplets!
                splashes.append(SplashEffect(x: bubbles[i].x, y: max(6.0, bubbles[i].y), age: 0, maxAge: 0.24, color: bubbles[i].tint))
                bubbles.remove(at: i)
            }
        }

        // Step diagonal shooting stars
        for i in (0..<shootingStars.count).reversed() {
            shootingStars[i].age += dt
            guard shootingStars[i].age >= 0 else { continue }
            shootingStars[i].x += shootingStars[i].vx * dt
            shootingStars[i].y += shootingStars[i].vy * dt
            if shootingStars[i].age >= shootingStars[i].maxAge || shootingStars[i].y > 68 || shootingStars[i].x < -40 || shootingStars[i].x > w + 40 {
                shootingStars.remove(at: i)
            }
        }

        // Step sprouting pixel floor flowers
        for i in (0..<floorFlowers.count).reversed() {
            floorFlowers[i].age += dt
            floorFlowers[i].phase += dt * 2.2
            if floorFlowers[i].age >= floorFlowers[i].maxAge {
                splashes.append(SplashEffect(x: floorFlowers[i].x, y: 50.0, age: 0, maxAge: 0.30, color: floorFlowers[i].petalColor))
                floorFlowers.remove(at: i)
            }
        }
    }

    // MARK: - Full-Width Pixel Canvas Rendering (Zero Gaps, Weather Over UI!)

    private func uiBaseTint() -> PWRGB {
        switch activeTheme {
        case .rain:      return PWRGB(0xDCEEFF) // Cool misty rain tint
        case .snow:      return PWRGB(0xEEF6FF) // Crisp winter ice-white
        case .sakura:    return PWRGB(0xFFF0F4) // Warm sakura blush cream
        case .cny, .nye: return PWRGB(0xFFF0CE) // Festive warm gold cream
        case .christmas: return PWRGB(0xF5F2EB)
        case .halloween: return PWRGB(0xFFE3C2) // Warm pumpkin glow
        case .midAutumn: return PWRGB(0xFFF2CC) // Soft moonlight cream
        case .normal:    return PWArt.cream
        }
    }

    private func renderToCanvas(now: TimeInterval) {
        canvas.clearBlack()

        // Layer 0: Subtle ambient sky / ground accents (Mid-Autumn stars, CNY fireworks, Snow frost edge)
        renderBackgroundWeather()

        // Layer 1: UI Controls OR Inline Pixel Drawer
        if overlayMode == .none {
            renderMainUIAndWorld(now: now)
        } else {
            renderInlinePixelDrawer()
        }

        // Layer 2: Seamless Full-Width Weather Foreground Layer (0 ..< 2008 px, flowing RIGHT OVER UI & Robot!)
        renderForegroundWeather()
    }

    private func renderBackgroundWeather() {
        switch activeTheme {
        case .midAutumn, .nye:
            for p in weatherParticles {
                let tw = (sin(p.phase) + 1.0) * 0.5
                let alpha = Int(55 + tw * 190)
                let col = (p.kind == 0) ? PWArt.gold : PWArt.cream
                let ix = Int(p.x), iy = Int(p.y)
                canvas.blendRect(ix, iy, 2, 2, col, alpha: alpha)
                if p.size == 2 && tw > 0.72 {
                    canvas.blendRect(ix - 2, iy, 6, 2, col, alpha: alpha / 2)
                    canvas.blendRect(ix, iy - 2, 2, 6, col, alpha: alpha / 2)
                }
            }

        case .snow, .christmas:
            // Delicate frosted snow patches along the very bottom 2px OLED edge
            var x = 14
            while x < pixW - 14 {
                let patchW = ((x * 7) % 18) + 8
                canvas.blendRect(x, 58, patchW, 2, PWArt.snow, alpha: 95)
                x += patchW + ((x * 13) % 44) + 22
            }

        case .sakura:
            // Occasional tiny fallen pink petals resting gently along the bottom edge
            var x = 40
            while x < pixW - 40 {
                canvas.blendRect(x, 57, 4, 2, PWArt.pink, alpha: 140)
                canvas.blendRect(x + 2, 56, 2, 2, PWArt.pinkDk, alpha: 110)
                x += ((x * 17) % 90) + 76
            }

        default:
            break
        }

        // Minimal warm pixel audio spectrum bars along the playground floor when music is playing!
        if overlayMode == .none {
            let maxEq = musicEqLevels.max() ?? 0
            if maxEq > 0.02 {
                let startPx = Int(stageMinX * 2.0) + 12
                let endPx = Int(stageMaxX * 2.0) - 12
                let span = max(40, endPx - startPx)
                let count = musicEqLevels.count
                let step = max(12, span / count)
                let tint = uiBaseTint()
                for i in 0..<count {
                    let lv = musicEqLevels[i]
                    let h = Int((lv * 14.0).rounded())
                    guard h >= 2 else { continue }
                    let bx = startPx + i * step
                    guard bx + 6 < endPx else { break }
                    let col = (i % 4 == 0) ? PWArt.body : tint
                    canvas.blendRect(bx, 58 - h, 6, h, col, alpha: 105)
                }
            }
        }
    }

    private func renderMainUIAndWorld(now: TimeInterval) {
        let tint = uiBaseTint()
        let cy = pixH / 2

        // 1. LEFT KEEPRUN STATUS BUTTON (True 5x7 Pixel Font + 3x Pixel Icon!)
        let idleMoon = (activeTheme == .midAutumn) ? "fullMoon" : "moon"
        let (statusIcon, iconCol, statusText, textCol): (String, PWRGB, String, PWRGB)
        if !keepRunAlive {
            (statusIcon, iconCol, statusText, textCol) = (idleMoon, tint, "OFF", tint)
        } else if keepRunStatus?.sleepActive == true && keepRunStatus?.networkState == "offline" {
            (statusIcon, iconCol, statusText, textCol) = ("alert", PWArt.red, "OFFLINE", PWArt.red)
        } else if keepRunStatus?.clamshellActive == true {
            let txt = keepRunStatus?.remainingText.map { "LID \($0)" } ?? "LID"
            (statusIcon, iconCol, statusText, textCol) = ("lock", PWArt.body, txt, PWArt.gold)
        } else if keepRunStatus?.sleepActive == true {
            let txt: String
            if let rem = keepRunStatus?.remainingText, !rem.isEmpty {
                txt = rem
            } else if let cnt = keepRunStatus?.boundProcessCount, cnt > 0 {
                txt = "GUARD \(cnt)"
            } else {
                txt = "GUARD"
            }
            (statusIcon, iconCol, statusText, textCol) = ("bolt", PWArt.gold, txt, tint)
        } else {
            let moonColor = (activeTheme == .midAutumn) ? PWArt.gold : tint
            (statusIcon, iconCol, statusText, textCol) = (idleMoon, moonColor, "IDLE", tint)
        }

        let iconX = 16
        let iconY = cy - 16
        PWArt.drawIcon(canvas, name: statusIcon, x: iconX, y: iconY, scale: 3, color: iconCol)
        let textX = iconX + 42
        PWArt.drawText(canvas, statusText, x: textX, y: cy - 10, scale: 3, color: textCol)
        drawUIWeatherDecoration(atX: iconX, y: iconY, width: 33)

        // 2. LEFT PIXEL HOURGLASS BUTTON (tightly hugs right next to IDLE / GUARD!)
        let statusEndPx = textX + PWArt.textWidth(statusText, scale: 3)
        let hgX = statusEndPx + 24
        let hgY = cy - 16
        PWArt.drawIcon(canvas, name: "hourglass", x: hgX, y: hgY, scale: 3, color: tint)
        drawUIWeatherDecoration(atX: hgX, y: hgY, width: 33)

        // 2.5 LEFT PIXEL SNACK BASKET (right beside Hourglass, freeing up the entire right side for the MAX gauge!)
        let bx = hgX + 54
        canvas.fillRect(bx - 4, 46, 40, 4, PWArt.tan)
        canvas.fillRect(bx - 2, 50, 36, 6, PWArt.tanDk)
        canvas.fillRect(bx + 2, 52, 6, 2, PWArt.tan)
        canvas.fillRect(bx + 14, 52, 6, 2, PWArt.tan)
        canvas.fillRect(bx + 26, 52, 6, 2, PWArt.tan)
        if draggingSnack == nil {
            let bob = Int(sin(simTime * 2.5) * 1.5)
            PWArt.drawSnack(canvas, basketSnack, x: bx, y: 12 + bob, scale: 2)
            drawUIWeatherDecoration(atX: bx, y: 12, width: 32)
        }

        // Sync live touch hitboxes to exact drawn pixel positions!
        statusEndPt = Double(statusEndPx + 10) / 2.0
        hourglassStartPt = Double(hgX - 8) / 2.0
        hourglassEndPt = Double(hgX + 39) / 2.0
        basketStartPt = Double(bx - 10) / 2.0
        basketEndPt = Double(bx + 42) / 2.0

        // 3. FLOOR TAP RIPPLE (if user tapped the playground floor)
        if let rip = floorTapRipple {
            let r = Int(rip.age * 36.0)
            let alpha = Int((1.0 - rip.age / 0.45) * 180.0)
            let rx = Int(rip.x * 2.0)
            canvas.blendRect(rx - r, 55, r * 2, 2, PWArt.body, alpha: alpha)
        }

        // 3.5 SPROUTING PIXEL FLOOR FLOWERS (from double-tap!)
        for fl in floorFlowers {
            let grow = min(1.0, fl.age / 0.35)
            let remain = fl.maxAge - fl.age
            let alpha = remain < 1.2 ? Int(max(0.0, remain / 1.2) * 255.0) : 255
            let sway = Int((sin(fl.phase) * 1.4).rounded())
            PWArt.drawPixelFlower(canvas, cx: Int(fl.x), floorY: 59, growProgress: grow, swayPx: sway, petalCol: fl.petalColor, alpha: alpha)
        }

        // 4. DROPPED SNACKS ON THE PLAYGROUND FLOOR
        for item in droppedSnacks {
            let sx = Int(item.x * 2.0) - 16
            let sy = Int(item.y * 2.0) - 16
            PWArt.drawSnack(canvas, item.snack, x: sx, y: sy, scale: 2)
        }

        // 4.5 GUEST CAMEO! (Built-in original Pixel Black Cat, or user's custom PNG sprites from avatar/guest/)
        if guestPhase != .hidden {
            let leftAlpha = min(1.0, max(0.0, (guestX - (stageMinX - 20.0)) / 24.0))
            let rightAlpha = min(1.0, max(0.0, ((stageMaxX + 20.0) - guestX) / 24.0))
            let edgeAlpha = min(leftAlpha, rightAlpha)

            if !guestCustomIdle.isEmpty {
                let frames: [PWSpriteRGBA]
                if now < guestHappyUntil && !guestCustomHappy.isEmpty {
                    frames = guestCustomHappy
                } else if guestPhase == .visiting && !guestCustomWork.isEmpty && (Int((simTime - guestPhaseStart) / 4.8) % 2 == 1) {
                    frames = guestCustomWork
                } else {
                    frames = guestCustomIdle
                }
                let idx = Int(simTime * 3.4) % frames.count
                let sprite = frames[idx]
                let bobPx = Int((sin(simTime * 3.4) * 2.5).rounded())
                let sx = Int(guestX * 2.0) - sprite.width / 2
                let sy = 2 + bobPx
                canvas.blitPremulSprite(sprite, atX: sx, atY: sy, flipX: !guestFacingRight, alphaScale: edgeAlpha)
            } else if edgeAlpha > 0.25 {
                // Built-in 100% original procedural Pixel Black Cat!
                let isWalking = (guestPhase == .entering || guestPhase == .leaving)
                let walkPhase = Int(simTime * 8.0) % 2
                let tailPhase = Int(simTime * 2.4) % 3
                let isHappy = (now < guestHappyUntil)
                let catBlink = !isHappy && (Int(simTime * 1.4) % 9 == 0)
                let hopY = isHappy ? -Int(abs(sin(simTime * 9.0)) * 5.0) : 0
                let catX = Int(guestX * 2.0) - 20
                let catY = 22 + hopY
                PWArt.drawPixelCat(
                    canvas,
                    originX: catX,
                    originY: catY,
                    scale: 2,
                    flipX: !guestFacingRight,
                    walking: isWalking,
                    walkPhase: walkPhase,
                    happy: isHappy,
                    blink: catBlink,
                    tailPhase: tailPhase
                )
            }

            // Cheerful golden greeting when guest arrives beside the orange robot!
            if guestPhase == .visiting && (simTime - guestPhaseStart) < 2.8 {
                let greet = guestCustomIdle.isEmpty ? "MEOW!" : "HI!"
                let gw = PWArt.textWidth(greet, scale: 2)
                let gx = Int(((guestX + botX) * 0.5) * 2.0) - gw / 2
                PWArt.drawText(canvas, greet, x: gx, y: 6, scale: 2, color: PWArt.gold)
            }
        }

        // 5. FREE-ROAMING ORANGE PIXEL ROBOT!
        let (mood, label, labelColor) = currentMoodAndLabel(now: now)
        let isMoving = abs(botTargetX - botX) > 3.0 || !droppedSnacks.isEmpty
        let walkCycle = Int(simTime * (droppedSnacks.isEmpty ? 7.0 : 11.0)) % 2

        let wearingHeadphones = isMusicPlaying && mood != .sleep && mood != .alert
        let vibingHeadSway: Int
        let vibingHeadBob: Int
        if wearingHeadphones && !isMoving && botYOffset == 0 && (mood == .idle || mood == .happy) {
            // Smooth gentle left-center-right head sway to the beat (ZERO leg-tapping!)
            let swayPhase = Int(simTime * 3.8) % 4
            switch swayPhase {
            case 0: (vibingHeadSway, vibingHeadBob) = (-1, 0)
            case 1: (vibingHeadSway, vibingHeadBob) = (0, 1)
            case 2: (vibingHeadSway, vibingHeadBob) = (1, 0)
            default: (vibingHeadSway, vibingHeadBob) = (0, 1)
            }
        } else {
            (vibingHeadSway, vibingHeadBob) = (0, 0)
        }

        let breathePx: Int
        let legPhase: Int
        let armsMode: Int
        switch mood {
        case .idle:
            breathePx = (isMoving || wearingHeadphones) ? 0 : (Int(simTime * 2.0) % 2 == 0 ? 2 : 0)
            // Keep legs calmly planted when vibing to music (strictly NO leg-tapping!)
            legPhase = botYOffset < -1 ? 3 : (isMoving ? (walkCycle + 1) : 0)
            armsMode = 0
        case .working:
            let step = Int(simTime * 3.0) % 2
            breathePx = step == 0 ? 2 : 0
            legPhase = wearingHeadphones ? 0 : (step + 1)
            armsMode = step == 0 ? 1 : 2
        case .eating:
            let step = Int(simTime * 5.0) % 2
            breathePx = 0
            legPhase = botYOffset < -1 ? 3 : 0
            armsMode = step == 0 ? 1 : 2
        case .happy:
            breathePx = 0
            legPhase = botYOffset < -1 ? 3 : 0
            armsMode = 3
        case .alert:
            breathePx = 0
            legPhase = 0
            armsMode = 3
        case .sleep:
            breathePx = Int(simTime * 1.4) % 2 == 0 ? 2 : 0
            legPhase = 0
            armsMode = 0
        }

        let shakePx = (mood == .alert) ? (Int(simTime * 12.0) % 2 == 0 ? -3 : 3) : 0
        let robotOriginX = Int(botX * 2.0) - 24 + shakePx
        let robotOriginY = 10 + Int(botYOffset * 2.0) + breathePx
        let musicHappyEyes = (wearingHeadphones && mood == .idle && !isMoving && now >= watchFireworkUntil)
        let guestHappyEyes = (guestPhase == .visiting && mood == .idle && (simTime - guestPhaseStart) < 4.5)

        PWArt.drawRobot(
            canvas,
            originX: robotOriginX,
            originY: robotOriginY,
            scale: 2,
            theme: activeTheme,
            facingDir: botFacing,
            blink: simTime < botBlinkUntil,
            happy: (mood == .happy || mood == .eating || musicHappyEyes || guestHappyEyes),
            alert: (mood == .alert),
            sleep: (mood == .sleep),
            armsMode: armsMode,
            legPhase: legPhase,
            blush: (mood == .happy || mood == .eating || guestPhase == .visiting),
            time: simTime,
            headSwayX: vibingHeadSway,
            headBobY: vibingHeadBob,
            wearingHeadphones: wearingHeadphones,
            musicNotePhase: wearingHeadphones ? simTime : nil
        )

        // Status / Reaction Text beside the robot in TRUE 5x7 PIXEL FONT!
        if let label, !label.isEmpty {
            let txtX = robotOriginX + 58
            let txtW = PWArt.textWidth(label, scale: 3)
            let clampedX = min(1490 - txtW, max(Int(stageMinX * 2.0) + 8, txtX))
            PWArt.drawText(canvas, label, x: clampedX, y: cy - 10, scale: 3, color: labelColor)
        }

        // 6. MAX-SIZE COMPOSITE SYSTEM LOAD GAUGE (CPU + Memory + Thermal, right to the left of brightness controls!)
        let gx = Int(gaugeCenterPt * 2.0)
        let redT = currentGaugeRedThreshold()
        let isOverloaded = displayedLoad >= redT
        let isWarm = displayedLoad >= (redT - 0.20) && !isOverloaded
        let gaugeBounceY: Int
        let gaugeShakeX: Int
        if isOverloaded {
            // Energetic jump + rattle when system is running hot / full load!
            let hopWave = abs(sin(simTime * 11.5))
            let maxHop = (gaugeStyle == .tachometer) ? 6.5 : 4.5
            gaugeBounceY = -Int((hopWave * maxHop).rounded())
            gaugeShakeX = (Int(simTime * 24.0) % 2 == 0) ? -3 : 3
        } else if isWarm {
            gaugeBounceY = 0
            gaugeShakeX = (Int(simTime * 8.0) % 6 == 0) ? 1 : 0
        } else {
            gaugeBounceY = 0
            gaugeShakeX = 0
        }

        switch gaugeStyle {
        case .tachometer:
            PWArt.drawHalfTachometer(canvas, cx: gx, baseY: 52, load: displayedLoad, redThreshold: redT, bounceY: gaugeBounceY, shakeX: gaugeShakeX, tint: tint)
            if displayedLoad < (redT - 0.08) {
                drawUIWeatherDecoration(atX: gx - 24, y: 13, width: 48)
            }
        case .valve:
            PWArt.drawPressureValve(canvas, cx: gx, baseY: 32, load: displayedLoad, redThreshold: redT, bounceY: gaugeBounceY, shakeX: gaugeShakeX, tint: tint)
            if displayedLoad < (redT - 0.08) {
                drawUIWeatherDecoration(atX: gx - 16, y: 9, width: 32)
            }
        }

        // Render billowing white pixel steam puffs in front of / over the vents when hot!
        for puff in steamPuffs {
            let prog = puff.age / puff.maxAge
            let alpha = Int((1.0 - prog) * 235.0)
            let sz = puff.size + Int(prog * 4.0)
            let col = (prog < 0.45) ? PWArt.white : PWArt.cream
            canvas.blendRect(Int(puff.x) - sz / 2, Int(puff.y) - sz / 2, sz, max(4, sz - 2), col, alpha: alpha)
        }

        // Brief crisp pixel readout right to the left of the big gauge when user taps or toggles!
        if now < gaugeHintUntil, let hint = gaugeHintText {
            let hw = PWArt.textWidth(hint, scale: 2)
            let hx = max(Int(stageMinX * 2.0) + 12, gx - 54 - hw)
            canvas.blendRect(hx - 6, cy - 11, hw + 12, 22, PWRGB(0x000000), alpha: 210)
            let hCol = isOverloaded ? PWArt.red : (isWarm ? PWArt.gold : tint)
            PWArt.drawText(canvas, hint, x: hx, y: cy - 7, scale: 2, color: hCol)
        }

        // 7. RIGHT SYSTEM CONTROLS (Brightness Down/Up, Volume Down/Up)
        let rightNames = ["sunLow", "sunHigh", "volLow", "volHigh"]
        for (i, name) in rightNames.enumerated() {
            let rx = Int((rightStart + Double(i) * rightBtnW) * 2.0) + 22
            let ry = cy - 16
            PWArt.drawIcon(canvas, name: name, x: rx, y: ry, scale: 3, color: tint)
            drawUIWeatherDecoration(atX: rx, y: ry, width: 33)
        }

        // 8. FLOATING HEARTS & SNACK CRUMBS
        for h in hearts {
            let hx = Int(h.x * 2.0)
            let hy = Int(h.y * 2.0)
            if h.isCrumb {
                canvas.fillRect(hx, hy, 4, 4, h.color)
            } else {
                PWArt.drawHeart(canvas, x: hx - 5, y: hy - 4, scale: 2, color: h.color)
            }
        }

        // 9. CURRENTLY DRAGGED SNACK FOLLOWING USER'S FINGER!
        if let drag = draggingSnack {
            let dx = Int(drag.x * 2.0) - 24
            let dy = max(0, min(14, Int(drag.y * 2.0) - 24))
            // Soft shadow on the floor below the dragged snack
            canvas.blendRect(dx + 8, 54, 32, 4, PWArt.muted, alpha: 90)
            // Enlarged 3x crisp snack under the fingertip!
            PWArt.drawSnack(canvas, drag.snack, x: dx, y: dy, scale: 3)
        }
    }

    /// Directly integrates weather onto the UI icons themselves (snow caps, resting sakura petals, etc.)!
    private func drawUIWeatherDecoration(atX x: Int, y: Int, width: Int) {
        switch activeTheme {
        case .snow, .christmas:
            // Crisp white pixel snow cap resting right on top of the UI icon!
            canvas.fillRect(x + 4, max(0, y - 3), width - 8, 3, PWArt.white)
            canvas.fillRect(x + 2, max(0, y - 1), width - 4, 2, PWArt.snow)
        case .sakura:
            // Tiny pink cherry blossom petal perched on the top-right edge of the icon
            canvas.fillRect(x + width - 7, max(0, y - 2), 5, 3, PWArt.pink)
            canvas.fillRect(x + width - 5, max(0, y - 3), 3, 2, PWArt.white)
        default:
            break
        }

        // Minimal warm pixel audio spectrum bars along the playground floor when music is playing!
        if overlayMode == .none {
            let maxEq = musicEqLevels.max() ?? 0
            if maxEq > 0.02 {
                let startPx = Int(stageMinX * 2.0) + 12
                let endPx = Int(stageMaxX * 2.0) - 12
                let span = max(40, endPx - startPx)
                let count = musicEqLevels.count
                let step = max(12, span / count)
                let tint = uiBaseTint()
                for i in 0..<count {
                    let lv = musicEqLevels[i]
                    let h = Int((lv * 14.0).rounded())
                    guard h >= 2 else { continue }
                    let bx = startPx + i * step
                    guard bx + 6 < endPx else { break }
                    let col = (i % 4 == 0) ? PWArt.body : tint
                    canvas.blendRect(bx, 58 - h, 6, h, col, alpha: 105)
                }
            }
        }
    }

    // MARK: - Inline Pixel Toolbar Drawers (Timer & Theme Switcher)

    private struct DrawerButton {
        let title: String
        let xPt: Double
        let wPt: Double
        let highlight: Bool
        let action: () -> Void
    }

    private func activeDrawerButtons() -> [DrawerButton] {
        switch overlayMode {
        case .none:
            return []
        case .timer:
            return [
                DrawerButton(title: "X",      xPt: 14,  wPt: 44,  highlight: false) { [weak self] in self?.overlayMode = .none },
                DrawerButton(title: "INF",    xPt: 70,  wPt: 70,  highlight: false) { [weak self] in self?.openURL("keeprun://timer/0", bg: true); self?.overlayMode = .none },
                DrawerButton(title: "1H",     xPt: 152, wPt: 60,  highlight: false) { [weak self] in self?.openURL("keeprun://timer/60", bg: true); self?.overlayMode = .none },
                DrawerButton(title: "2H",     xPt: 224, wPt: 60,  highlight: false) { [weak self] in self?.openURL("keeprun://timer/120", bg: true); self?.overlayMode = .none },
                DrawerButton(title: "4H",     xPt: 296, wPt: 60,  highlight: false) { [weak self] in self?.openURL("keeprun://timer/240", bg: true); self?.overlayMode = .none },
                DrawerButton(title: "LID",    xPt: 372, wPt: 76,  highlight: keepRunStatus?.clamshellActive == true) { [weak self] in self?.openURL("keeprun://clamshell/toggle", bg: false); self?.overlayMode = .none },
                DrawerButton(title: "THEME>", xPt: 468, wPt: 132, highlight: false) { [weak self] in self?.overlayMode = .theme },
                DrawerButton(title: "STUDIO", xPt: 618, wPt: 136, highlight: true)  { [weak self] in
                    self?.overlayMode = .none
                    PixelWorldStudioWindowController.shared.show()
                },
                DrawerButton(title: "PANEL",  xPt: 772, wPt: 112, highlight: false) { [weak self] in self?.openURL("keeprun://panel", bg: false); self?.overlayMode = .none },
            ]
        case .theme:
            var list: [DrawerButton] = [
                DrawerButton(title: "<",    xPt: 14,  wPt: 42, highlight: false) { [weak self] in self?.overlayMode = .timer },
                DrawerButton(title: "AUTO", xPt: 66,  wPt: 88, highlight: themeMode == "auto") { [weak self] in self?.setThemeMode("auto"); self?.overlayMode = .none },
            ]
            var curX = 162.0
            for th in PWTheme.allCases {
                let w = Double(max(68, th.shortLabel.count * 14 + 22))
                let isSelected = (themeMode == th.rawValue)
                list.append(DrawerButton(title: th.shortLabel, xPt: curX, wPt: w, highlight: isSelected) { [weak self] in
                    self?.setThemeMode(th.rawValue)
                    self?.overlayMode = .none
                })
                curX += w + 8
            }
            return list
        }
    }

    private func renderInlinePixelDrawer() {
        let buttons = activeDrawerButtons()
        let tint = uiBaseTint()
        let cy = pixH / 2
        for btn in buttons {
            let bx = Int(btn.xPt * 2.0)
            let bw = Int(btn.wPt * 2.0)
            if btn.highlight {
                // Crisp terracotta orange pixel pill highlight!
                canvas.fillRect(bx + 4, 10, bw - 8, 40, PWArt.body)
                canvas.fillRect(bx, 14, bw, 32, PWArt.body)
            }
            let tw = PWArt.textWidth(btn.title, scale: 3)
            let tx = bx + (bw - tw) / 2
            let col = btn.highlight ? PWArt.eye : tint
            PWArt.drawText(canvas, btn.title, x: tx, y: cy - 10, scale: 3, color: col)
        }
    }

    private func renderForegroundWeather() {
        renderForegroundParticles(weatherParticles, theme: activeTheme)
        if let over = weatherOverlay {
            renderForegroundParticles(overlayParticles, theme: over)
        }
        // Crisp 2-stage splashes on floor, robot head, and UI icon tops!
        for sp in splashes {
            let prog = sp.age / sp.maxAge
            let spread = Int(2.0 + prog * 8.0)
            let lift = Int(sin(prog * .pi) * 6.0)
            let alpha = Int((1.0 - prog) * 230.0)
            let sx = Int(sp.x), sy = Int(sp.y)
            canvas.blendRect(sx - spread, sy - lift, 2, 2, sp.color, alpha: alpha)
            canvas.blendRect(sx + spread, sy - lift, 2, 2, sp.color, alpha: alpha)
            if prog < 0.5 {
                canvas.blendRect(sx, sy - lift - 2, 2, 2, PWArt.white, alpha: alpha)
            }
        }

        // Render subtle finger-swipe wind streaks so you feel the breeze even in calm weather!
        for ws in windStreaks {
            let prog = ws.age / ws.maxAge
            let alpha = Int((1.0 - prog) * 155.0)
            let col = (activeTheme == .sakura) ? PWArt.pink : ((activeTheme == .rain || weatherOverlay == .rain) ? PWArt.rainLt : PWArt.cream)
            canvas.blendRect(Int(ws.x), Int(ws.y), ws.len, 2, col, alpha: alpha)
        }

        // Render REFINED 1:1 TRUE-CIRCLE FINE-PIXEL FIREWORKS (2px razor-sharp pixels, ZERO flattening, ZERO chunky blobs!)
        let fwDuration = 1.25
        for fw in fireworks {
            guard fw.age >= 0 && fw.age <= fwDuration else { continue }
            let prog = fw.age / fwDuration
            let ease = 1.0 - pow(1.0 - prog, 2.4)
            let rMax = fw.radius
            let droop = prog * prog * 9.0
            let fade = prog < 0.55 ? 1.0 : max(0.0, 1.0 - (prog - 0.55) / 0.45)

            // Crisp star flash core at initial pop
            if prog < 0.18 {
                let f = 1.0 - prog / 0.18
                let a = Int(f * 255.0)
                let ix = Int(fw.cx), iy = Int(fw.cy)
                canvas.blendRect(ix - 1, iy - 1, 2, 2, PWArt.white, alpha: a)
                canvas.blendRect(ix - 5, iy - 1, 10, 2, fw.colorA, alpha: a * 3 / 4)
                canvas.blendRect(ix - 1, iy - 5, 2, 10, fw.colorA, alpha: a * 3 / 4)
            }

            // 12 fine 2px rays in a PERFECT 1:1 CIRCLE (rx == ry == rMax!)
            let rays = 12
            for k in 0..<rays {
                let ang = Double(k) * (2.0 * Double.pi / Double(rays)) + Double(fw.seed % 5) * 0.15
                let cosA = cos(ang), sinA = sin(ang)
                let col = (k % 2 == 0) ? fw.colorA : fw.colorB

                // 3-step dotted spark trail (crisp 2x2 pixels!)
                for t in 1...3 {
                    let tf = max(0.0, ease - Double(t) * 0.12)
                    let td = max(0.0, prog - Double(t) * 0.08)
                    let tx = Int((fw.cx + cosA * rMax * tf).rounded())
                    let ty = Int((fw.cy + sinA * rMax * tf + td * td * 9.0).rounded())
                    let ta = Int(fade * Double(185 - t * 50))
                    canvas.blendRect(tx, ty, 2, 2, col, alpha: ta)
                }

                // Razor-sharp 2x2 spark head (twinkles white in fade-out!)
                let hx = Int((fw.cx + cosA * rMax * ease).rounded())
                let hy = Int((fw.cy + sinA * rMax * ease + droop).rounded())
                let twinkle = (prog > 0.45 && ((Int(fw.age * 20.0) + k + fw.seed) % 3 == 0))
                canvas.blendRect(hx, hy, 2, 2, twinkle ? PWArt.white : col, alpha: Int(fade * 255.0))
                if prog < 0.50 {
                    canvas.blendRect(hx, hy, 1, 1, PWArt.white, alpha: Int(fade * 220.0))
                }
            }

            // Delicate 6-ray inner 1:1 micro-ring
            for k in 0..<6 {
                let ang = Double(k) * (2.0 * Double.pi / 6.0) + 0.52
                let ix = Int((fw.cx + cos(ang) * rMax * 0.52 * ease).rounded())
                let iy = Int((fw.cy + sin(ang) * rMax * 0.52 * ease + droop * 0.7).rounded())
                canvas.blendRect(ix, iy, 2, 2, (k % 2 == 0) ? PWArt.white : fw.colorB, alpha: Int(fade * 215.0))
            }
        }

        // Render floating iridescent pixel bubbles!
        for b in bubbles {
            let fade = min(1.0, (b.maxAge - b.age) / 0.45)
            let alpha = Int(max(0.0, fade) * 215.0)
            PWArt.drawBubble(canvas, cx: Int(b.x), cy: Int(b.y), large: b.large, tint: b.tint, alpha: alpha)
        }

        // Render diagonal pixel shooting stars!
        for st in shootingStars {
            guard st.age >= 0 else { continue }
            let prog = st.age / st.maxAge
            let fade = prog < 0.65 ? 1.0 : max(0.0, 1.0 - (prog - 0.65) / 0.35)
            let hx = Int(st.x), hy = Int(st.y)
            let dirX = st.vx >= 0 ? 1 : -1
            for t in 1...14 {
                let tx = hx - dirX * t * 4
                let ty = hy - t * 2
                let a = Int(fade * Double(max(20, 225 - t * 15)))
                let col = (t % 3 == 0) ? PWArt.white : ((t < 6) ? st.color : PWArt.cream)
                canvas.blendRect(tx, ty, 2, 2, col, alpha: a)
            }
            let ha = Int(fade * 255.0)
            canvas.blendRect(hx - 2, hy, 6, 2, PWArt.white, alpha: ha)
            canvas.blendRect(hx, hy - 2, 2, 6, PWArt.white, alpha: ha)
            canvas.blendRect(hx - 4, hy, 2, 2, st.color, alpha: ha * 3 / 4)
            canvas.blendRect(hx + 4, hy, 2, 2, st.color, alpha: ha * 3 / 4)
            canvas.blendRect(hx, hy - 4, 2, 2, st.color, alpha: ha * 3 / 4)
            canvas.blendRect(hx, hy + 4, 2, 2, st.color, alpha: ha * 3 / 4)
        }
    }

    private func renderForegroundParticles(_ list: [WeatherParticle], theme: PWTheme) {
        switch theme {
        case .rain:
            for p in list {
                let ix = Int(p.x), iy = Int(p.y)
                let col = (p.kind == 0) ? PWArt.rain : PWArt.rainLt
                let len = (p.size == 2) ? 5 : 4
                for step in 0..<len {
                    let alpha = 230 - step * 42
                    canvas.blendRect(ix + step, iy - step * 2, 2, 2, col, alpha: max(50, alpha))
                }
            }

        case .snow, .christmas, .cny:
            for p in list {
                let ix = Int(p.x), iy = Int(p.y)
                switch p.size {
                case 0:
                    canvas.blendRect(ix, iy, 2, 2, PWArt.snow, alpha: 185)
                case 1:
                    canvas.blendRect(ix, iy, 3, 3, PWArt.white, alpha: 220)
                default:
                    canvas.blendRect(ix - 2, iy, 6, 2, PWArt.white, alpha: 220)
                    canvas.blendRect(ix, iy - 2, 2, 6, PWArt.white, alpha: 220)
                    canvas.blendRect(ix, iy, 2, 2, PWArt.snow, alpha: 255)
                }
            }

        case .sakura:
            let petalFrames: [[String]] = [
                [".XX.", "XXXX", ".XX."],
                ["XX..", ".XXX", "..XX"],
                [".X..", "XXX.", ".XX."],
                ["..XX", "XXX.", "XX.."]
            ]
            for p in list {
                let ix = Int(p.x), iy = Int(p.y)
                let frameIdx = (p.kind + Int(p.phase)) % petalFrames.count
                let shape = petalFrames[frameIdx]
                let mainCol = (p.size == 0) ? PWArt.pink : PWRGB(0xFFB5C8)
                for (gy, row) in shape.enumerated() {
                    for (gx, ch) in row.enumerated() where ch == "X" {
                        let c = (gx == 1 && gy == 1) ? PWArt.white : mainCol
                        canvas.blendRect(ix + gx * 2, iy + gy * 2, 2, 2, c, alpha: 225)
                    }
                }
            }

        case .halloween:
            for p in list {
                let ix = Int(p.x), iy = Int(p.y)
                let col = (p.kind == 0) ? PWArt.orange : PWArt.purple
                let glow = Int(150 + sin(p.phase) * 90)
                canvas.blendRect(ix, iy, p.size * 2, p.size * 2, col, alpha: min(255, max(60, glow)))
            }

        case .normal, .midAutumn, .nye:
            break
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext,
              let cg = canvas.makeCGImage() else { return }
        ctx.interpolationQuality = .none
        ctx.draw(cg, in: bounds)
    }

    // MARK: - Direct Touch Interaction (Tap, Long-Press, Hold-Repeat, Drag-to-Feed!)

    private func touchPoint(from event: NSEvent) -> NSPoint? {
        guard let touch = event.touches(matching: .any, in: self).first else { return nil }
        let p = touch.location(in: self)
        // `NSTouch.location(in:)` uses bottom-left Y even on flipped views; normalize to top-down 0..30
        return NSPoint(x: p.x, y: bounds.height - p.y)
    }

    override func touchesBegan(with event: NSEvent) {
        guard let pt = touchPoint(from: event) else { return }
        let now = CFAbsoluteTimeGetCurrent()
        activeTouchStart = pt
        activeTouchStartTime = now
        lastTouchPt = pt
        lastTouchTime = now
        didSwipeWind = false
        longPressFired = false
        isDraggingFromBasket = false
        longPressWorkItem?.cancel()
        holdRepeatTimer?.invalidate(); holdRepeatTimer = nil
        activeHoldRightIndex = nil

        if overlayMode != .none {
            return
        }

        let x = Double(pt.x)

        // 1. Touching the Left Pixel Snack Basket -> begin potential drag-to-feed!
        if x >= basketStartPt && x <= basketEndPt {
            isDraggingFromBasket = true
            HapticFeedback.instance.tap(type: .weak)
            return
        }

        // 2. Touching Right Controls -> instant trigger + smooth hold-to-repeat!
        if x >= rightStart {
            let idx = min(3, max(0, Int((x - rightStart) / rightBtnW)))
            activeHoldRightIndex = idx
            fireRightControl(idx)
            holdRepeatTimer = Timer.scheduledTimer(withTimeInterval: 0.14, repeats: true) { [weak self] _ in
                guard let self, let idx = self.activeHoldRightIndex else { return }
                self.fireRightControl(idx)
            }
            return
        }

        // 3. Long-press detection for Left KeepRun button, Load Gauge, & Robot!
        if x >= 0 && x <= statusEndPt {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.longPressFired = true
                HapticFeedback.instance.tap(type: .strong)
                self.openURL("keeprun://panel", bg: false)
            }
            longPressWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
        } else if gaugeZone.contains(x) {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.longPressFired = true
                HapticFeedback.instance.tap(type: .strong)
                self.toggleGaugeStyle()
            }
            longPressWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.48, execute: work)
        } else if abs(x - botX) <= 26.0 {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.longPressFired = true
                HapticFeedback.instance.tap(type: .strong)
                self.openApp("Antigravity")
            }
            longPressWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.50, execute: work)
        }
    }

    override func touchesMoved(with event: NSEvent) {
        guard let pt = touchPoint(from: event), let start = activeTouchStart else { return }

        if isDraggingFromBasket {
            let dist = abs(pt.x - start.x)
            if dist > 6.0 || draggingSnack != nil {
                draggingSnack = (snack: basketSnack, x: Double(pt.x), y: Double(pt.y))
            }
            return
        }

        if overlayMode != .none || activeHoldRightIndex != nil {
            return
        }

        if abs(pt.x - start.x) > 12.0 {
            longPressWorkItem?.cancel()
        }

        // Localized Finger Wind: ONLY swirls particles right around your fingertip (never scrolls the whole bar!)
        let now = CFAbsoluteTimeGetCurrent()
        let prev = lastTouchPt ?? start
        let dt = max(0.008, now - lastTouchTime)
        let dxPt = Double(pt.x - prev.x)
        lastTouchPt = pt
        lastTouchTime = now

        if bridge.settings.fingerWindEnabled && abs(pt.x - start.x) > 14.0 && abs(dxPt) > 0.5 {
            didSwipeWind = true
            let swipeVX = min(750.0, max(-750.0, (dxPt / dt) * 1.05))
            let fingerPx = Double(pt.x) * 2.0
            let brushRadius = 135.0

            func disturb(_ list: inout [WeatherParticle], theme: PWTheme) {
                for i in list.indices {
                    let dist = abs(list[i].x - fingerPx)
                    if dist < brushRadius {
                        let linear = 1.0 - (dist / brushRadius)
                        let falloff = linear * sqrt(linear)
                        let randH = Double.random(in: 0.55...1.45)
                        let newBoostX = list[i].boostVX + swipeVX * 0.42 * falloff * randH
                        list[i].boostVX = min(460.0, max(-460.0, newBoostX))

                        if theme == .sakura || theme == .snow || theme == .christmas || theme == .cny {
                            let lift = Double.random(in: -95.0...42.0) * falloff
                            list[i].boostVY = min(140.0, max(-150.0, list[i].boostVY + lift))
                            list[i].phase += Double.random(in: 0.5...1.6) * falloff
                        } else if theme == .rain {
                            list[i].boostVY += Double.random(in: -40.0...40.0) * falloff
                        } else if theme == .halloween {
                            list[i].boostVY += Double.random(in: -55.0...35.0) * falloff
                        }
                    }
                }
            }
            disturb(&weatherParticles, theme: activeTheme)
            if let over = weatherOverlay {
                disturb(&overlayParticles, theme: over)
            }

            // Also gently scatter nearby gauge steam puffs & floating bubbles if finger sweeps past!
            for i in steamPuffs.indices {
                let dist = abs(steamPuffs[i].x - fingerPx)
                if dist < 110.0 {
                    let falloff = 1.0 - (dist / 110.0)
                    steamPuffs[i].vx += swipeVX * 0.35 * falloff
                }
            }
            for i in bubbles.indices {
                let dist = abs(bubbles[i].x - fingerPx)
                if dist < 130.0 {
                    let falloff = 1.0 - (dist / 130.0)
                    bubbles[i].vx += swipeVX * 0.55 * falloff
                }
            }

            // Emit short localized breeze wisp right at the fingertip
            if abs(dxPt) > 2.6 && windStreaks.count < 10 {
                windStreaks.append(WindStreak(
                    x: fingerPx - (dxPt > 0 ? 14 : -2),
                    y: max(6.0, min(52.0, Double(pt.y) * 2.0 + Double.random(in: -6...6))),
                    vx: swipeVX * 0.42,
                    len: Int.random(in: 8...16),
                    age: 0,
                    maxAge: 0.20
                ))
            }
        }
    }

    override func touchesEnded(with event: NSEvent) {
        longPressWorkItem?.cancel()
        holdRepeatTimer?.invalidate(); holdRepeatTimer = nil
        let hadRightHold = (activeHoldRightIndex != nil)
        let wasWindSwipe = didSwipeWind
        activeHoldRightIndex = nil

        let endPt = touchPoint(from: event) ?? activeTouchStart
        defer {
            activeTouchStart = nil
            lastTouchPt = nil
            didSwipeWind = false
            isDraggingFromBasket = false
            draggingSnack = nil
        }

        guard !longPressFired, !hadRightHold, !wasWindSwipe, let pt = endPt else { return }
        let x = Double(pt.x)
        let now = CFAbsoluteTimeGetCurrent()

        // Handle inline pixel drawer tap
        if overlayMode != .none {
            for btn in activeDrawerButtons() {
                if x >= btn.xPt && x <= (btn.xPt + btn.wPt) {
                    HapticFeedback.instance.tap(type: .weak)
                    btn.action()
                    return
                }
            }
            overlayMode = .none
            return
        }

        // Handle snack drop (either dragged out to anywhere OR quick-tapped to toss!)
        if isDraggingFromBasket {
            let eatenSnack = basketSnack
            if let drag = draggingSnack {
                let dropX = min(stageMaxX, max(stageMinX, drag.x))
                droppedSnacks.append(DroppedSnack(
                    snack: eatenSnack,
                    x: dropX,
                    y: max(6.0, min(18.0, drag.y)),
                    vx: 0,
                    vy: 20.0,
                    grounded: false
                ))
            } else {
                // Quick tap on left basket: toss in a cheerful parabolic arc out onto the playground toward the robot!
                let startX = basketCenterPt
                let targetX = min(stageMaxX - 18, max(stageMinX + 24, botX + (botX > 360 ? -70.0 : 70.0)))
                let launchVX = min(400.0, max(-400.0, (targetX - startX) * 1.45))
                droppedSnacks.append(DroppedSnack(
                    snack: eatenSnack,
                    x: startX,
                    y: 12.0,
                    vx: launchVX,
                    vy: -78.0,
                    grounded: false
                ))
            }
            botAwakeUntil = now + 900
            refreshRandomBasketSnack(excluding: eatenSnack)
            HapticFeedback.instance.tap(type: .weak)
            return
        }

        // Handle Load Gauge Tap (Single tap: inspect live CPU/MEM; Double tap: redline steam-jump test!)
        if gaugeZone.contains(x) {
            if (now - lastGaugeTapTime) < 0.36 {
                lastGaugeTapTime = 0
                gaugeTestUntil = now + 3.6
                gaugeHintText = "STEAM!"
                gaugeHintUntil = now + 2.6
                spawnSteamBurst(count: 4)
                HapticFeedback.instance.tap(type: .strong)
            } else {
                lastGaugeTapTime = now
                let cPct = Int((latestMetrics.cpu * 100.0).rounded())
                let mPct = Int((latestMetrics.memRatio * 100.0).rounded())
                gaugeHintText = "C\(cPct)% M\(mPct)%"
                gaugeHintUntil = now + 2.6
                spawnSteamBurst(count: 2)
                HapticFeedback.instance.tap(type: .weak)
            }
            return
        }

        // Handle Left KeepRun tap
        if x >= 0 && x <= statusEndPt {
            HapticFeedback.instance.tap(type: .weak)
            openURL("keeprun://toggle", bg: true)
            return
        }

        // Handle Hourglass drawer toggle
        if x >= hourglassStartPt && x <= hourglassEndPt {
            HapticFeedback.instance.tap(type: .weak)
            overlayMode = .timer
            return
        }

        // Handle Tap on Visiting Guest (Purr / happy sparkle & hearts!)
        if (guestPhase == .visiting || guestPhase == .entering) && abs(x - guestX) <= 24.0 {
            guestHappyUntil = now + 3.8
            guestVisitDuration = max(guestVisitDuration, (simTime - guestPhaseStart) + 8.0)
            spawnHeartBurst(atPtX: guestX, count: 4)
            for _ in 0..<4 { spawnGuestSparkle(atPtX: guestX) }
            HapticFeedback.instance.tap(type: .weak)
            return
        }

        // Handle Tap on Robot (Pet!)
        if abs(x - botX) <= 28.0 {
            botAwakeUntil = now + 900
            petUntil = now + 4.0
            botVY = -70.0
            HapticFeedback.instance.tap(type: .weak)
            spawnHeartBurst(atPtX: botX, count: 4)
            return
        }

        // Handle Playground Floor Tap: Double-tap = Launch Toy Effect! Single-tap = Summon Robot!
        if x >= stageMinX && x <= stageMaxX {
            botAwakeUntil = now + 900
            if bridge.settings.doubleTapFireworksEnabled && (now - lastFloorTapTime) < 0.36 && abs(x - lastFloorTapX) < 34.0 {
                lastFloorTapTime = 0
                triggerDoubleTapToy(atPtX: x, ptY: Double(pt.y))
                watchFireworkX = x
                watchFireworkUntil = now + 1.8
                HapticFeedback.instance.tap(type: .weak)
            } else {
                lastFloorTapTime = now
                lastFloorTapX = x
                botTargetX = x
                botWalkTimer = 4.0
                floorTapRipple = (x: x, age: 0)
                HapticFeedback.instance.tap(type: .weak)
            }
        }
    }

    override func touchesCancelled(with event: NSEvent) {
        longPressWorkItem?.cancel()
        holdRepeatTimer?.invalidate(); holdRepeatTimer = nil
        activeHoldRightIndex = nil
        activeTouchStart = nil
        lastTouchPt = nil
        didSwipeWind = false
        isDraggingFromBasket = false
        draggingSnack = nil
    }

    // MARK: - Helper Actions

    private func fireRightControl(_ index: Int) {
        HapticFeedback.instance.tap(type: .weak)
        switch index {
        case 0: HIDPostAuxKey(NX_KEYTYPE_BRIGHTNESS_DOWN)
        case 1: HIDPostAuxKey(NX_KEYTYPE_BRIGHTNESS_UP)
        case 2: HIDPostAuxKey(NX_KEYTYPE_SOUND_DOWN)
        case 3: HIDPostAuxKey(NX_KEYTYPE_SOUND_UP)
        default: break
        }
    }

    private func openURL(_ urlString: String, bg: Bool) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = bg ? ["-g", urlString] : [urlString]
        try? task.run()
    }

    private func openApp(_ appName: String) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = ["-a", appName]
        try? task.run()
    }

    private func spawnCelebrationFireworks(aroundPtX x: Double) {
        let px = x * 2.0
        fireworks.append(FireworkBurst(cx: max(120, px - 56), cy: 26, age: 0, colorA: PWArt.gold, colorB: PWArt.pink, radius: 24.0, seed: Int.random(in: 0...99)))
        fireworks.append(FireworkBurst(cx: min(Double(pixW) - 120, px + 56), cy: 28, age: -0.18, colorA: PWArt.cyan, colorB: PWArt.cream, radius: 20.0, seed: Int.random(in: 0...99)))
    }

    private func triggerDoubleTapToy(atPtX x: Double, ptY: Double) {
        let chosen: String
        if bridge.settings.doubleTapEffect == "random" {
            chosen = ["firework", "bubbles", "meteor", "flower"].randomElement() ?? "firework"
        } else {
            chosen = bridge.settings.doubleTapEffect
        }
        switch chosen {
        case "bubbles":
            spawnBubbles(atPtX: x)
        case "meteor":
            spawnShootingStars(atPtX: x)
        case "flower":
            spawnFloorFlower(atPtX: x)
        default:
            spawnTapFirework(atPtX: x, ptY: ptY)
        }
    }

    private func spawnTapFirework(atPtX x: Double, ptY: Double) {
        let px = min(Double(pixW) - 70, max(70, x * 2.0))
        let py = Double.random(in: 24.0...29.0)
        let palettes: [(PWRGB, PWRGB)] = [
            (PWArt.gold, PWArt.pink),
            (PWArt.cyan, PWArt.cream),
            (PWArt.red, PWArt.gold),
            (PWArt.green, PWArt.gold),
            (PWArt.pink, PWArt.white)
        ]
        let p1 = palettes.randomElement() ?? (PWArt.gold, PWArt.pink)
        let p2 = palettes.randomElement() ?? (PWArt.cyan, PWArt.cream)
        fireworks.append(FireworkBurst(cx: px, cy: py, age: 0, colorA: p1.0, colorB: p1.1, radius: 24.0, seed: Int.random(in: 0...99)))
        // Delicate petite companion circle bloom!
        let offset = Bool.random() ? 42.0 : -42.0
        fireworks.append(FireworkBurst(cx: min(Double(pixW) - 70, max(70, px + offset)), cy: Double.random(in: 22.0...32.0), age: -0.18, colorA: p2.0, colorB: p2.1, radius: 17.0, seed: Int.random(in: 0...99)))
    }

    private func spawnBubbles(atPtX x: Double) {
        let px = x * 2.0
        let tints = [PWArt.cyan, PWArt.pink, PWArt.rainLt, PWArt.cream]
        for i in 0..<5 {
            bubbles.append(PWPixelBubble(
                x: px + Double.random(in: -32...32),
                y: Double.random(in: 42...55),
                vx: Double.random(in: -18...18),
                vy: -Double.random(in: 13...23),
                large: (i % 2 == 0),
                tint: tints.randomElement() ?? PWArt.cyan,
                age: 0,
                maxAge: Double.random(in: 2.0...3.2),
                phase: Double.random(in: 0..<6.28)
            ))
        }
    }

    private func spawnShootingStars(atPtX x: Double) {
        let px = x * 2.0
        let dir: Double = (px < Double(pixW) * 0.5) ? 1.0 : -1.0
        shootingStars.append(PWShootingStar(
            x: px - dir * 50.0,
            y: 6.0,
            vx: dir * 240.0,
            vy: 68.0,
            age: 0,
            maxAge: 0.78,
            color: PWArt.gold
        ))
        shootingStars.append(PWShootingStar(
            x: px - dir * 10.0,
            y: 4.0,
            vx: dir * 220.0,
            vy: 60.0,
            age: -0.14,
            maxAge: 0.72,
            color: PWArt.cyan
        ))
    }

    private func spawnFloorFlower(atPtX x: Double) {
        let px = min(stageMaxX * 2.0 - 16, max(stageMinX * 2.0 + 16, x * 2.0))
        let colors: [PWRGB] = (activeTheme == .sakura)
            ? [PWArt.pink, PWArt.cream, PWRGB(0xFFB5C8)]
            : [PWArt.pink, PWArt.cream, PWArt.cyan, PWArt.gold]
        floorFlowers.append(PWFloorFlower(
            x: px,
            age: 0,
            maxAge: 11.5,
            petalColor: colors.randomElement() ?? PWArt.pink,
            phase: Double.random(in: 0..<6.28)
        ))
        if floorFlowers.count > 10 {
            floorFlowers.removeFirst()
        }
    }

    private func spawnHeartBurst(atPtX x: Double, count: Int) {
        for i in 0..<count {
            hearts.append(HeartEffect(
                x: x + Double.random(in: -16...16),
                y: 8.0 + Double(i) * 2.0,
                vy: -Double.random(in: 14...24),
                age: 0,
                color: PWArt.pink,
                isCrumb: false
            ))
        }
    }

    private func spawnSnackCrumbs(atPtX x: Double, color: PWRGB) {
        for _ in 0..<6 {
            hearts.append(HeartEffect(
                x: x + Double.random(in: -12...12),
                y: 18.0,
                vy: -Double.random(in: 30...65),
                age: 0,
                color: color,
                isCrumb: true
            ))
        }
    }
}
