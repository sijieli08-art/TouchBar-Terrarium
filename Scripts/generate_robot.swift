#!/usr/bin/env swift
// Generates ALL 8 modular themes x 6 moods for the no-mouth terracotta pixel robot (48x48 Retina PNGs).
// Output layout: <frames_root>/<theme_id>/<mood>_<index>.png
// Also generates full_moon.png in <icons_dir> if a second argument is provided!
//
// Usage: swift generate_robot.swift <frames_root_dir> [icons_dir] [rain_cny_preview_png]
import AppKit
import Foundation

let grid = 24
let cell = 2

struct RGB: Equatable { let r: UInt8, g: UInt8, b: UInt8 }
func hex(_ v: UInt32) -> RGB { RGB(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF)) }

let colBody   = hex(0xDC7856)
let colHi     = hex(0xEB9070)
let colShade  = hex(0xAD5438)
let colEye    = hex(0x161110)
let colBlush  = hex(0xFF9CAD)
let colCream  = hex(0xF5F2EB)
let colWhite  = hex(0xFFFFFF)
let colSnow   = hex(0xCFE8FF)
let colRain   = hex(0x6BB6FF)
let colRainLt = hex(0xB8DCFF)
let colRed    = hex(0xE83E46)
let colRedDk  = hex(0xA82028)
let colGold   = hex(0xFFBA42)
let colPink   = hex(0xFF94B2)
let colPinkDk = hex(0xE06086)
let colPurple = hex(0x6E42A8)
let colPurpDk = hex(0x492875)
let colGreen  = hex(0x52C472)
let colOrange = hex(0xFF8C24)

struct Canvas {
    var px = [[RGB?]](repeating: [RGB?](repeating: nil, count: grid), count: grid)
    mutating func set(_ x: Int, _ y: Int, _ c: RGB?) {
        guard x >= 0, x < grid, y >= 0, y < grid else { return }
        px[y][x] = c
    }
    mutating func rect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: RGB) {
        guard x0 <= x1, y0 <= y1 else { return }
        for y in y0...y1 { for x in x0...x1 { set(x, y, c) } }
    }
    mutating func glyph(_ rows: [String], at ox: Int, _ oy: Int, color: RGB) {
        for (dy, row) in rows.enumerated() {
            for (dx, ch) in row.enumerated() where ch == "X" {
                set(ox + dx, oy + dy, color)
            }
        }
    }
}

enum ThemeID: String, CaseIterable {
    case normal     = "default"
    case snow       = "snow"
    case sakura     = "sakura"
    case rain       = "rain"
    case cny        = "cny"
    case christmas  = "christmas"
    case halloween  = "halloween"
    case midAutumn  = "mid_autumn"

    /// Themes that wear a physical hat/flower on top of the head (body shifts slightly lower to give clean headroom).
    /// Rain uses the pure full-size Default robot getting rained on!
    var hasTopHat: Bool {
        switch self {
        case .snow, .sakura, .cny, .christmas, .halloween: return true
        case .normal, .rain, .midAutumn: return false
        }
    }
}

enum Eyes { case open, lookRight, closed, happy, wide }
enum Arms { case down, leftUp, rightUp, bothUp }
enum Extra { case none, zLow, zHigh, sparkleL, sparkleR }

struct Pose {
    var dx = 0
    var dy = 0
    var eyes: Eyes = .open
    var arms: Arms = .down
    var blush = false
    var legsTuck = false
    var squash = false
    var legPhase = 0
    var extra: Extra = .none
    var tick = 0 // particle animation phase (0..3)
}

func drawRobot(pose: Pose, theme: ThemeID) -> Canvas {
    var c = Canvas()
    let floorY = 23
    let hatSpace = theme.hasTopHat && !pose.squash

    let bodyTop = pose.squash ? 10 : (hatSpace ? 6 : 2)
    let bodyBottom = pose.squash ? 22 : (hatSpace ? 19 : 17)
    let x0 = 3 + pose.dx
    let x1 = 20 + pose.dx
    let t = bodyTop + pose.dy
    let b = bodyBottom + pose.dy

    // Legs
    if !pose.squash {
        let legRanges = [(5, 6), (8, 9), (14, 15), (17, 18)]
        for (i, pair) in legRanges.enumerated() {
            let lifted = (pose.legPhase == 1 && i % 2 == 0) || (pose.legPhase == 2 && i % 2 == 1)
            let legEnd = pose.legsTuck ? min(floorY, b + 3) : floorY - (lifted ? 2 : 0)
            c.rect(pair.0 + pose.dx, b + 1, pair.1 + pose.dx, legEnd, colShade)
        }
    } else {
        c.rect(5 + pose.dx, b + 1, 7 + pose.dx, floorY, colShade)
        c.rect(16 + pose.dx, b + 1, 18 + pose.dx, floorY, colShade)
    }

    // Main square body (no mouth!)
    c.rect(x0, t, x1, b, colBody)
    c.rect(x0, t, x1, t, colHi)
    c.rect(x0, b - 1, x1, b, colShade)

    // Arms
    let armBaseY = pose.squash ? (t + 5) : (hatSpace ? (t + 5) : (t + 7))
    let leftArmY = (pose.arms == .leftUp || pose.arms == .bothUp) ? max(0, armBaseY - 4) : armBaseY
    let rightArmY = (pose.arms == .rightUp || pose.arms == .bothUp) ? max(0, armBaseY - 4) : armBaseY

    c.rect(x0 - 3, leftArmY, x0 - 1, leftArmY + 3, colBody)
    c.rect(x0 - 3, leftArmY + 3, x0 - 1, leftArmY + 3, colShade)
    c.rect(x1 + 1, rightArmY, x1 + 3, rightArmY + 3, colBody)
    c.rect(x1 + 1, rightArmY + 3, x1 + 3, rightArmY + 3, colShade)

    // Eyes
    let ey = t + (hatSpace ? 4 : 5)
    let lx = x0 + 4
    let rx = x1 - 5

    switch pose.eyes {
    case .open:
        c.rect(lx, ey, lx + 1, ey + 3, colEye)
        c.rect(rx, ey, rx + 1, ey + 3, colEye)
    case .lookRight:
        c.rect(lx + 2, ey, lx + 3, ey + 3, colEye)
        c.rect(rx + 2, ey, rx + 3, ey + 3, colEye)
    case .closed:
        c.rect(lx - 1, ey + 2, lx + 2, ey + 3, colEye)
        c.rect(rx - 1, ey + 2, rx + 2, ey + 3, colEye)
    case .happy:
        c.rect(lx - 1, ey + 2, lx - 1, ey + 3, colEye)
        c.rect(lx, ey + 1, lx + 1, ey + 1, colEye)
        c.rect(lx + 2, ey + 2, lx + 2, ey + 3, colEye)
        c.rect(rx - 1, ey + 2, rx - 1, ey + 3, colEye)
        c.rect(rx, ey + 1, rx + 1, ey + 1, colEye)
        c.rect(rx + 2, ey + 2, rx + 2, ey + 3, colEye)
    case .wide:
        c.rect(lx - 1, ey, lx + 1, ey + 3, colEye)
        c.rect(rx, ey, rx + 2, ey + 3, colEye)
    }

    if pose.blush {
        c.rect(lx - 2, ey + 5, lx - 1, ey + 5, colBlush)
        c.rect(rx + 2, ey + 5, rx + 3, ey + 5, colBlush)
    }

    // Apply Hat / Weather / Festival Overlay anchored to head top `t` and `pose.dx`
    let ht = t - 6 // hat origin Y (0 when t==6, 4 when squashed sleeping!)
    let hx = pose.dx
    let p = pose.tick % 4

    switch theme {
    case .normal:
        break

    case .snow:
        // Red winter knit beanie + animated falling snow
        c.rect(5+hx, ht+4, 18+hx, ht+5, colCream)
        c.rect(6+hx, ht+2, 17+hx, ht+3, colRed)
        c.rect(8+hx, ht+1, 15+hx, ht+2, colRed)
        c.rect(6+hx, ht+3, 17+hx, ht+3, colRedDk)
        c.rect(11+hx, ht+0, 12+hx, ht+1, colCream)
        drawSnowParticles(&c, phase: p)

    case .sakura:
        // Delicate 5-petal sakura blossom + animated falling pink petals
        c.rect(14+hx, ht+1, 16+hx, ht+2, colPink)
        c.rect(12+hx, ht+3, 14+hx, ht+4, colPink)
        c.rect(16+hx, ht+3, 18+hx, ht+4, colPink)
        c.rect(13+hx, ht+5, 14+hx, ht+5, colPinkDk)
        c.rect(16+hx, ht+5, 17+hx, ht+5, colPinkDk)
        c.rect(14+hx, ht+3, 16+hx, ht+4, colCream)
        c.set(15+hx, ht+3, colGold)
        c.rect(18+hx, ht+5, 19+hx, ht+5, colGreen); c.set(19+hx, ht+4, colGreen)
        let py1 = (2 + p * 5) % 22
        let py2 = (11 + p * 5) % 22
        c.set(1 + (p % 2), py1, colPink); c.set(2 + (p % 2), py1 + 1, colPinkDk)
        c.set(22 - (p % 2), py2, colPink)

    case .rain:
        // Default full-size robot standing in the rain (NO umbrella — getting rained on!)
        // Animated diagonal falling rain streaks + cute tiny water splash on top of head!
        let r1 = (p * 5) % 20
        let r2 = (3 + p * 5) % 20
        let r3 = (10 + p * 5) % 20
        // Left & right falling streaks
        c.set(1, r1, colRain);     c.set(0, r1 + 1, colRain)
        c.set(22, r2, colRain);    c.set(21, r2 + 1, colRain)
        c.set(2, r3, colRainLt);   c.set(1, r3 + 1, colRain)
        c.set(23, (r3 + 4) % 21, colRainLt); c.set(22, (r3 + 5) % 21, colRain)
        // Falling drop above head + alternating tiny crown splash on head top!
        if p % 2 == 0 {
            c.set(8, max(0, t - 2), colRain)
            c.set(7, max(0, t - 1), colRainLt)
            // Tiny splash on right side of head
            c.set(15, max(0, t - 1), colRainLt)
            c.set(17, max(0, t - 1), colRainLt)
        } else {
            c.set(16, max(0, t - 2), colRain)
            c.set(15, max(0, t - 1), colRainLt)
            // Tiny splash on left side of head
            c.set(6, max(0, t - 1), colRainLt)
            c.set(8, max(0, t - 1), colRainLt)
        }
        // Subtle water droplet sliding down forehead edge
        c.set(x1 - 1, t + 1 + (p % 3), colRainLt)

    case .cny:
        // Festive CNY red-gold melon cap + gold sparks + FALLING SNOW!
        c.rect(5+hx, ht+4, 18+hx, ht+5, colGold)
        c.rect(6+hx, ht+2, 17+hx, ht+3, colRed)
        c.rect(8+hx, ht+1, 15+hx, ht+2, colRed)
        c.rect(10+hx, ht+3, 13+hx, ht+4, colGold)
        c.rect(11+hx, ht+0, 12+hx, ht+1, colRedDk)
        // Falling snow + festive gold sparkles
        drawSnowParticles(&c, phase: p)
        if p % 2 == 0 {
            c.set(2, 1, colGold); c.set(22, 18, colGold)
        } else {
            c.set(21, 2, colGold); c.set(1, 18, colRed)
        }

    case .christmas:
        // Classic Santa hat + falling snow
        c.rect(4+hx, ht+4, 19+hx, ht+5, colCream)
        c.rect(6+hx, ht+2, 17+hx, ht+3, colRed)
        c.rect(8+hx, ht+1, 16+hx, ht+2, colRed)
        c.rect(12+hx, ht+0, 18+hx, ht+1, colRed)
        c.rect(17+hx, ht+1, 20+hx, ht+3, colRedDk)
        c.rect(19+hx, ht+3, 21+hx, ht+5, colCream)
        drawSnowParticles(&c, phase: p)

    case .halloween:
        // Purple witch hat with gold buckle + spooky amber sparks
        c.rect(2+hx, ht+4, 21+hx, ht+5, colPurpDk)
        c.rect(6+hx, ht+3, 17+hx, ht+3, colGold)
        c.rect(10+hx, ht+3, 13+hx, ht+3, colOrange)
        c.rect(7+hx, ht+2, 16+hx, ht+2, colPurple)
        c.rect(9+hx, ht+1, 15+hx, ht+1, colPurple)
        c.rect(11+hx, ht+0, 14+hx, ht+0, colPurple)
        c.set(1, (4 + p * 4) % 20, colOrange)
        c.set(22, (12 + p * 4) % 20, colGold)

    case .midAutumn:
        // Warm golden full moon orb + twinkling stars
        c.rect(19, 0, 22, 3, colGold)
        c.set(19, 0, nil); c.set(22, 0, nil); c.set(19, 3, nil); c.set(22, 3, nil)
        c.rect(20, 1, 21, 2, colCream)
        if p % 2 == 0 {
            c.set(1, 1, colGold); c.set(2, 19, colGold)
        } else {
            c.set(2, 2, colCream); c.set(1, 18, colGold)
        }
    }

    // Mood-specific overlays (sleep Z's or working corner sparkles)
    let bigZ = ["XXXXX", "...X.", "..X..", ".X...", "XXXXX"]
    switch pose.extra {
    case .none: break
    case .zLow:
        c.glyph(bigZ, at: 17, 2, color: colCream)
    case .zHigh:
        c.glyph(bigZ, at: 18, 0, color: colCream)
        c.glyph(["XXXX", "..X.", ".X..", "XXXX"], at: 12, 4, color: colCream)
    case .sparkleL:
        if theme == .normal {
            c.glyph([".X.", "XXX", ".X."], at: 0, 0, color: colGold)
        }
    case .sparkleR:
        if theme == .normal {
            c.glyph([".X.", "XXX", ".X."], at: 21, 0, color: colCream)
        }
    }

    return c
}

func drawSnowParticles(_ c: inout Canvas, phase p: Int) {
    let y1 = (1 + p * 5) % 22
    let y2 = (7 + p * 5) % 22
    let y3 = (14 + p * 5) % 22
    c.set(1 + (p % 2), y1, colWhite)
    c.set(22 - (p % 2), y2, colSnow)
    c.set(2 - (p % 2), y3, colSnow)
    c.set(21 + (p % 2), (y1 + 9) % 22, colWhite)
}

func pngData(_ c: Canvas) -> Data {
    let size = grid * cell
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: size * 4,
        bitsPerPixel: 32
    )!
    let buf = rep.bitmapData!
    for y in 0..<size {
        for x in 0..<size {
            let o = (y * size + x) * 4
            if let col = c.px[y / cell][x / cell] {
                buf[o] = col.r; buf[o + 1] = col.g; buf[o + 2] = col.b; buf[o + 3] = 255
            } else {
                buf[o] = 0; buf[o + 1] = 0; buf[o + 2] = 0; buf[o + 3] = 0
            }
        }
    }
    rep.size = NSSize(width: size / 2, height: size / 2)
    return rep.representation(using: .png, properties: [:])!
}

let poses: [(String, Pose)] = [
    ("idle_0",    Pose(dy: 1, tick: 0)),
    ("idle_1",    Pose(dy: 0, tick: 1)),
    ("idle_2",    Pose(dy: 1, tick: 2)),
    ("idle_3",    Pose(dy: 0, tick: 3)),
    ("idle_4",    Pose(dy: 1, tick: 0)),
    ("idle_5",    Pose(dy: 0, tick: 1)),
    ("idle_6",    Pose(dy: 1, eyes: .closed, tick: 2)),
    ("idle_7",    Pose(dy: 1, tick: 3)),

    ("working_0", Pose(dy: 1, eyes: .lookRight, arms: .leftUp,  legPhase: 1, extra: .sparkleR, tick: 0)),
    ("working_1", Pose(dy: 0, eyes: .lookRight, arms: .rightUp, legPhase: 2, extra: .none,     tick: 1)),
    ("working_2", Pose(dy: 1, eyes: .lookRight, arms: .leftUp,  legPhase: 1, extra: .sparkleL, tick: 2)),
    ("working_3", Pose(dy: 0, eyes: .open,      arms: .rightUp, legPhase: 2, extra: .none,     tick: 3)),

    ("eating_0",  Pose(dy: 1,  eyes: .happy, arms: .leftUp,  blush: true, tick: 0)),
    ("eating_1",  Pose(dy: -1, eyes: .happy, arms: .rightUp, blush: true, legsTuck: true, tick: 1)),
    ("eating_2",  Pose(dy: 1,  eyes: .happy, arms: .leftUp,  blush: true, tick: 2)),
    ("eating_3",  Pose(dy: -2, eyes: .happy, arms: .bothUp,  blush: true, legsTuck: true, tick: 3)),

    ("sleep_0",   Pose(dy: 0, eyes: .closed, squash: true, extra: .zLow,  tick: 0)),
    ("sleep_1",   Pose(dy: 1, eyes: .closed, squash: true, extra: .zHigh, tick: 1)),
    ("sleep_2",   Pose(dy: 0, eyes: .closed, squash: true, extra: .zHigh, tick: 2)),
    ("sleep_3",   Pose(dy: 1, eyes: .closed, squash: true, extra: .none,  tick: 3)),

    ("happy_0",   Pose(dy: 1,  eyes: .happy, arms: .bothUp, blush: true, tick: 0)),
    ("happy_1",   Pose(dy: -2, eyes: .happy, arms: .bothUp, blush: true, legsTuck: true, tick: 1)),
    ("happy_2",   Pose(dy: 0,  eyes: .happy, arms: .down,   blush: true, tick: 2)),
    ("happy_3",   Pose(dy: -1, eyes: .happy, arms: .bothUp, blush: true, legsTuck: true, tick: 3)),

    ("alert_0",   Pose(dx: -1, dy: 0, eyes: .wide, arms: .bothUp, tick: 0)),
    ("alert_1",   Pose(dx:  1, dy: 0, eyes: .wide, arms: .bothUp, tick: 1)),
]

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate_robot.swift <frames_root_dir> [icons_dir] [verify_preview_png]\n", stderr)
    exit(1)
}
let rootDir = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: rootDir, withIntermediateDirectories: true)

var totalWritten = 0
for theme in ThemeID.allCases {
    let themeDir = rootDir.appendingPathComponent(theme.rawValue, isDirectory: true)
    try FileManager.default.createDirectory(at: themeDir, withIntermediateDirectories: true)
    for (name, pose) in poses {
        let img = pngData(drawRobot(pose: pose, theme: theme))
        try img.write(to: themeDir.appendingPathComponent(name + ".png"))
        // Keep root-level default fallback frames updated too
        if theme == .normal {
            try img.write(to: rootDir.appendingPathComponent(name + ".png"))
        }
        totalWritten += 1
    }
}
print("Wrote \(totalWritten) themed frames across \(ThemeID.allCases.count) themes to \(rootDir.path)")

// Optional: generate warm golden pixel full_moon.png for Mid-Autumn left status icon!
if args.count >= 3 && !args[2].isEmpty {
    let iconsDir = URL(fileURLWithPath: args[2], isDirectory: true)
    try FileManager.default.createDirectory(at: iconsDir, withIntermediateDirectories: true)
    let fullMoonRows = [
        "...XXXXX...",
        ".XXXXXXXXX.",
        ".XXXXXXXXX.",
        "XXXXXXXXXXX",
        "XXXXYXXXXXX",
        "XXXXXXXXXXX",
        "XXXXXXYXXXX",
        "XXXXXXXXXXX",
        ".XXXXXXXXX.",
        ".XXXXXXXXX.",
        "...XXXXX..."
    ]
    var rgba = [UInt8](repeating: 0, count: 48 * 48 * 4)
    let ox = (48 - 33) / 2, oy = (48 - 33) / 2
    for (gy, row) in fullMoonRows.enumerated() {
        for (gx, ch) in row.enumerated() where ch == "X" || ch == "Y" {
            let c = (ch == "Y") ? colCream : colGold
            for sy in 0..<3 { for sx in 0..<3 {
                let o = ((oy + gy * 3 + sy) * 48 + (ox + gx * 3 + sx)) * 4
                rgba[o] = c.r; rgba[o + 1] = c.g; rgba[o + 2] = c.b; rgba[o + 3] = 255
            }}
        }
    }
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 48, pixelsHigh: 48, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 48 * 4, bitsPerPixel: 32)!
    memcpy(rep.bitmapData!, rgba, rgba.count)
    rep.size = NSSize(width: 24, height: 24)
    try rep.representation(using: .png, properties: [:])!.write(to: iconsDir.appendingPathComponent("full_moon.png"))
    print("Wrote full_moon.png to \(iconsDir.path)")
}

// Optional quick visual verification strip for updated Rain (no umbrella!) & CNY (with snow!)
if args.count >= 4 {
    let sampleFrames = [
        drawRobot(pose: poses[0].1, theme: .rain),
        drawRobot(pose: poses[1].1, theme: .rain),
        drawRobot(pose: poses[2].1, theme: .rain),
        drawRobot(pose: poses[3].1, theme: .rain),
        drawRobot(pose: poses[0].1, theme: .cny),
        drawRobot(pose: poses[1].1, theme: .cny),
        drawRobot(pose: poses[2].1, theme: .cny),
        drawRobot(pose: poses[3].1, theme: .cny),
    ]
    let sc = 6, tile = 24 * sc + 12, pad = 16
    let W = pad * 2 + 4 * tile, H = pad * 2 + 2 * tile
    var buf = [UInt8](repeating: 0, count: W * H * 4)
    for i in 0..<(W * H) { buf[i*4] = 8; buf[i*4+1] = 8; buf[i*4+2] = 10; buf[i*4+3] = 255 }
    for (idx, f) in sampleFrames.enumerated() {
        let bx = pad + (idx % 4) * tile
        let by = pad + (idx / 4) * tile
        for gy in 0..<24 { for gx in 0..<24 {
            if let col = f.px[gy][gx] {
                for sy in 0..<sc { for sx in 0..<sc {
                    let o = ((by + gy * sc + sy) * W + (bx + gx * sc + sx)) * 4
                    buf[o] = col.r; buf[o+1] = col.g; buf[o+2] = col.b; buf[o+3] = 255
                }}
            }
        }}
    }
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: W * 4, bitsPerPixel: 32)!
    memcpy(rep.bitmapData!, buf, buf.count)
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[3]))
    print("Wrote rain & CNY verify strip to \(args[3])")
}
