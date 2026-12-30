#!/usr/bin/env swift
// Generates TWO share-ready showcase assets straight from our authentic pixel-art engine:
// 1. KeepRun_TouchBar_Poster.png — High-craft dark OLED studio poster featuring 5 live Touch Bar scenes
// 2. KeepRun_TouchBar_Demo.gif   — Real looping animated GIF (Rain + Snack Feeding -> Snow -> Sakura -> Fireworks!)
//
// Usage: swift render_showcase.swift <out_dir> <artifact_dir>
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct RGB { let r: UInt8, g: UInt8, b: UInt8 }
func hex(_ v: UInt32) -> RGB { RGB(r: UInt8((v >> 16) & 0xFF), g: UInt8((v >> 8) & 0xFF), b: UInt8(v & 0xFF)) }

let colBody   = hex(0xDC7856)
let colHi     = hex(0xEB9070)
let colShade  = hex(0xAD5438)
let colEye    = hex(0x161110)
let colBlush  = hex(0xFF9CAD)
let colCream  = hex(0xF5F2EB)
let colWhite  = hex(0xFFFFFF)
let colSnow   = hex(0xCFE8FF)
let colRain   = hex(0x66B8FF)
let colRainLt = hex(0xBEE2FF)
let colRed    = hex(0xE83E46)
let colRedDk  = hex(0xA82028)
let colGold   = hex(0xFFBA42)
let colPink   = hex(0xFF8FA8)
let colPinkDk = hex(0xE06086)
let colGreen  = hex(0x52D681)
let colTan    = hex(0xC49A6C)
let colTanDk  = hex(0x8C6742)
let colMuted  = hex(0x8A857E)

final class Canvas {
    let w: Int, h: Int
    var bytes: [UInt8]
    private let cs = CGColorSpaceCreateDeviceRGB()

    init(_ w: Int, _ h: Int, fill: RGB = hex(0x000000)) {
        self.w = w; self.h = h
        self.bytes = [UInt8](repeating: 255, count: w * h * 4)
        clear(fill)
    }

    func clear(_ c: RGB) {
        for i in 0..<(w * h) {
            let o = i * 4
            bytes[o] = c.r; bytes[o + 1] = c.g; bytes[o + 2] = c.b; bytes[o + 3] = 255
        }
    }

    func fillRect(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int, _ c: RGB) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(w, x + rw), y1 = min(h, y + rh)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            var o = (yy * w + x0) * 4
            for _ in x0..<x1 {
                bytes[o] = c.r; bytes[o + 1] = c.g; bytes[o + 2] = c.b
                o += 4
            }
        }
    }

    func blendRect(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int, _ c: RGB, alpha a: Int) {
        guard a > 0 else { return }
        let x0 = max(0, x), y0 = max(0, y), x1 = min(w, x + rw), y1 = min(h, y + rh)
        guard x0 < x1, y0 < y1 else { return }
        let inv = 255 - min(255, a)
        let al = min(255, a)
        for yy in y0..<y1 {
            var o = (yy * w + x0) * 4
            for _ in x0..<x1 {
                bytes[o]     = UInt8((Int(c.r) * al + Int(bytes[o]) * inv) / 255)
                bytes[o + 1] = UInt8((Int(c.g) * al + Int(bytes[o + 1]) * inv) / 255)
                bytes[o + 2] = UInt8((Int(c.b) * al + Int(bytes[o + 2]) * inv) / 255)
                o += 4
            }
        }
    }

    func blit(_ src: Canvas, toX dx: Int, toY dy: Int, scale: Int = 1) {
        for sy in 0..<src.h {
            for sx in 0..<src.w {
                let so = (sy * src.w + sx) * 4
                let c = RGB(r: src.bytes[so], g: src.bytes[so + 1], b: src.bytes[so + 2])
                fillRect(dx + sx * scale, dy + sy * scale, scale, scale, c)
            }
        }
    }

    func makeCGImage() -> CGImage {
        let data = Data(bytes)
        let provider = CGDataProvider(data: data as CFData)!
        return CGImage(
            width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: w * 4, space: cs,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
    }

    func savePNG(_ path: String) {
        let rep = NSBitmapImageRep(cgImage: makeCGImage())
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}

// 5x7 Pixel Font
let font: [Character: [String]] = [
    "A": [".XXX.","X...X","X...X","XXXXX","X...X","X...X","X...X"],
    "B": ["XXXX.","X...X","X...X","XXXX.","X...X","X...X","XXXX."],
    "C": [".XXX.","X...X","X....","X....","X....","X...X",".XXX."],
    "D": ["XXXX.","X...X","X...X","X...X","X...X","X...X","XXXX."],
    "E": ["XXXXX","X....","X....","XXXX.","X....","X....","XXXXX"],
    "F": ["XXXXX","X....","X....","XXXX.","X....","X....","X...."],
    "G": [".XXX.","X...X","X....","X.XXX","X...X","X...X",".XXXX"],
    "H": ["X...X","X...X","X...X","XXXXX","X...X","X...X","X...X"],
    "I": ["XXXXX","..X..","..X..","..X..","..X..","..X..","XXXXX"],
    "K": ["X...X","X..X.","X.X..","XX...","X.X..","X..X.","X...X"],
    "L": ["X....","X....","X....","X....","X....","X....","XXXXX"],
    "M": ["X...X","XX.XX","X.X.X","X.X.X","X...X","X...X","X...X"],
    "N": ["X...X","XX..X","X.X.X","X..XX","X...X","X...X","X...X"],
    "O": [".XXX.","X...X","X...X","X...X","X...X","X...X",".XXX."],
    "P": ["XXXX.","X...X","X...X","XXXX.","X....","X....","X...."],
    "R": ["XXXX.","X...X","X...X","XXXX.","X.X..","X..X.","X...X"],
    "S": [".XXXX","X....","X....",".XXX.","....X","....X","XXXX."],
    "T": ["XXXXX","..X..","..X..","..X..","..X..","..X..","..X.."],
    "U": ["X...X","X...X","X...X","X...X","X...X","X...X",".XXX."],
    "V": ["X...X","X...X","X...X","X...X","X...X",".X.X.","..X.."],
    "W": ["X...X","X...X","X...X","X.X.X","X.X.X","XX.XX","X...X"],
    "X": ["X...X","X...X",".X.X.","..X..",".X.X.","X...X","X...X"],
    "Y": ["X...X","X...X",".X.X.","..X..","..X..","..X..","..X.."],
    "Z": ["XXXXX","....X","...X.","..X..",".X...","X....","XXXXX"],
    "0": [".XXX.","X...X","X..XX","X.X.X","XX..X","X...X",".XXX."],
    "1": ["..X..",".XX..","..X..","..X..","..X..","..X..",".XXX."],
    "2": [".XXX.","X...X","....X","...X.","..X..",".X...","XXXXX"],
    "3": ["XXXXX","...X.","..X..","...X.","....X","X...X",".XXX."],
    "4": ["...X.","..XX.",".X.X.","X..X.","XXXXX","...X.","...X."],
    "5": ["XXXXX","X....","XXXX.","....X","....X","X...X",".XXX."],
    "6": ["..XX.",".X...","X....","XXXX.","X...X","X...X",".XXX."],
    "7": ["XXXXX","....X","...X.","..X..",".X...",".X...",".X..."],
    "8": [".XXX.","X...X","X...X",".XXX.","X...X","X...X",".XXX."],
    "9": [".XXX.","X...X","X...X",".XXXX","....X","...X.",".XX.."],
    ":": [".....",".XX..",".XX..",".....",".XX..",".XX..","....."],
    ".": [".....",".....",".....",".....",".....",".XX..",".XX.."],
    "!": ["..X..","..X..","..X..","..X..","..X..",".....","..X.."],
    "+": [".....","..X..","..X..","XXXXX","..X..","..X..","....."],
    "-": [".....",".....",".....","XXXXX",".....",".....","....."],
    "/": ["....X","...X.","...X.","..X..",".X...",".X...","X...."],
    " ": [".....",".....",".....",".....",".....",".....","....."],
]

func textW(_ s: String, sc: Int) -> Int { max(0, s.count * 6 - 1) * sc }
func drawText(_ c: Canvas, _ s: String, x: Int, y: Int, sc: Int, col: RGB) {
    var cx = x
    for ch in s.uppercased() {
        if let g = font[ch] {
            for (gy, row) in g.enumerated() {
                for (gx, p) in row.enumerated() where p == "X" {
                    c.fillRect(cx + gx * sc, y + gy * sc, sc, sc, col)
                }
            }
        }
        cx += 6 * sc
    }
}

let icons11: [String: [String]] = [
    "moon": ["...XXXX....",".XXXX......",".XXX.......","XXX........","XXX........","XXX........","XXX........","XXXX.....X.",".XXXX..XXX.","..XXXXXXX..","....XXXX..."],
    "bolt": ["......XXX..",".....XXX...","....XXX....","...XXX.....","..XXXXXXX..",".....XXX...","....XXX....","...XXX.....","..XXX......","..XX.......","..X........"],
    "hourglass": ["XXXXXXXXXXX",".X.......X.",".XX.....XX.","..XX...XX..","...XX.XX...","....XXX....","...XX.XX...","..XX.X.XX..",".XX.XXX.XX.",".X.XXXXX.X.","XXXXXXXXXXX"],
    "sunLow": [".....X.....","...........","..X.....X..","....XXX....","...XXXXX...","X..XXXXX..X","...XXXXX...","....XXX....","..X.....X..","...........",".....X....."],
    "sunHigh": [".....X.....",".X...X...X.","..X.....X..","....XXX....","...XXXXX...","XX.XXXXX.XX","...XXXXX...","....XXX....","..X.....X..",".X...X...X.",".....X....."],
    "volLow": [".....X.....","....XX.....","...XXX.....","XXXXXX.....","XXXXXX..X..","XXXXXX..X..","XXXXXX..X..","XXXXXX.....","...XXX.....","....XX.....",".....X....."],
    "volHigh": [".....X.....","....XX..X..","...XXX...X.","XXXXXX.X..X","XXXXXX..X.X","XXXXXX..X.X","XXXXXX..X.X","XXXXXX.X..X","...XXX...X.","....XX..X..",".....X....."],
]

func drawIcon(_ c: Canvas, _ name: String, x: Int, y: Int, sc: Int, col: RGB) {
    guard let rows = icons11[name] else { return }
    for (gy, row) in rows.enumerated() {
        for (gx, ch) in row.enumerated() where ch == "X" {
            c.fillRect(x + gx * sc, y + gy * sc, sc, sc, col)
        }
    }
}

let snackPal: [Character: RGB] = [
    "W": colCream, "S": hex(0xD8D2C8), "G": colGreen, "g": hex(0x2F9E58),
    "Y": colGold, "y": hex(0xC98824), "O": colBody, "P": colPink, "p": colPinkDk,
    "R": colRed, "r": colRedDk, "C": hex(0x2B2F36), "H": hex(0x523420), "T": colTan
]

let snacks: [String: [String]] = [
    "battery": ["................","................","................","................","..WWWWWWWWWWW...",".WCCCCCCCCCCCW..",".WCGG.GG.GG.CWW.",".WCGG.GG.GG.CWW.",".WCGg.Gg.Gg.CWW.",".WCGg.Gg.Gg.CWW.",".WCCCCCCCCCCCW..","..WWWWWWWWWWW...","................","................","................","................"],
    "cake": ["................",".......G........","......RRR.......",".....RRRRr......","....WWWWWWW.....","...WWWWWWWWW....","..WWWWWWWWWWW...","..WWSSWWWSSWW...","..YYYYYYYYYYY...","..RRRRRRRRRRR...","..YYYYYYYYYYY...","..yyyyyyyyyyy...","..TTTTTTTTTTT...","................","................","................"],
    "cocoa": ["................",".....W...W......","......W...W.....",".....W...W......","................","...RRRRRRRRR....","...RWWWWWWWRR...","...RHHHHHHHR.R..","...RRRRRRRRR.R..","...RRRRRRRRRR...","...RWWWWWWWR....","...RRRRRRRRR....","...rrrrrrrrr....","....rrrrrrr.....","................","................"],
    "daifuku": ["................","................","................","......PPPP......","....PPPPPPPP....","...PPPPPPPPPP...","..PPPPPPPPPPPP..","..PPPPWPPWPPPP..","..PPPPPPPPPPPP..","..pPPPPPPPPPPp..","..GGGGGGGGGGGG..","...gGGGGGGGGg...","....gggggggg....","................","................","................"],
    "dumpling": ["................","................","................","................",".....WWWWWW.....","...WWSSSSSSWW...","..WSSWWWWWWSSW..",".WSWWWWWWWWWWWS.",".WWWWWWWWWWWWWW.",".WWWWWWWWWWWWWW.","..SSSSSSSSSSSS..","...SSSSSSSSSS...","................","................","................","................"],
]

func drawSnack(_ c: Canvas, _ name: String, x: Int, y: Int, sc: Int) {
    guard let rows = snacks[name] else { return }
    for (gy, row) in rows.enumerated() {
        for (gx, ch) in row.enumerated() {
            if let col = snackPal[ch] { c.fillRect(x + gx * sc, y + gy * sc, sc, sc, col) }
        }
    }
}

func drawHeart(_ c: Canvas, x: Int, y: Int, sc: Int) {
    let rows = [".X.X.", "XXXXX", ".XXX.", "..X.."]
    for (gy, row) in rows.enumerated() {
        for (gx, ch) in row.enumerated() where ch == "X" {
            c.fillRect(x + gx * sc, y + gy * sc, sc, sc, colPink)
        }
    }
}

enum DemoTheme: String { case rain, snow, sakura, cny, nye }

func drawRobot(_ c: Canvas, x ox: Int, y oy: Int, sc: Int, theme: DemoTheme, facing: Int, happy: Bool, arms: Int, legPhase: Int) {
    let hatSpace = (theme == .snow || theme == .sakura || theme == .cny)
    let t = hatSpace ? 6 : 2
    let b = hatSpace ? 19 : 17
    let floorY = 23
    func r(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ col: RGB) {
        c.fillRect(ox + x0 * sc, oy + y0 * sc, (x1 - x0 + 1) * sc, (y1 - y0 + 1) * sc, col)
    }
    for (i, p) in [(5,6),(8,9),(14,15),(17,18)].enumerated() {
        let lift = (legPhase == 1 && i % 2 == 0) || (legPhase == 2 && i % 2 == 1)
        let ey = legPhase == 3 ? min(floorY, b + 3) : floorY - (lift ? 2 : 0)
        r(p.0, b + 1, p.1, ey, colShade)
    }
    r(3, t, 20, b, colBody); r(3, t, 20, t, colHi); r(3, b - 1, 20, b, colShade)
    let ay = t + (hatSpace ? 5 : 7)
    let la = (arms == 1 || arms == 3) ? max(0, ay - 4) : ay
    let ra = (arms == 2 || arms == 3) ? max(0, ay - 4) : ay
    r(0, la, 2, la + 3, colBody); r(0, la + 3, 2, la + 3, colShade)
    r(21, ra, 23, ra + 3, colBody); r(21, ra + 3, 23, ra + 3, colShade)
    let ey = t + (hatSpace ? 4 : 5)
    let g = happy ? 0 : facing
    if happy {
        r(6, ey+2, 6, ey+3, colEye); r(7, ey+1, 8, ey+1, colEye); r(9, ey+2, 9, ey+3, colEye)
        r(14, ey+2, 14, ey+3, colEye); r(15, ey+1, 16, ey+1, colEye); r(17, ey+2, 17, ey+3, colEye)
        r(5, ey+5, 6, ey+5, colBlush); r(17, ey+5, 18, ey+5, colBlush)
    } else {
        r(7 + g, ey, 8 + g, ey + 3, colEye)
        r(15 + g, ey, 16 + g, ey + 3, colEye)
    }
    let ht = t - 6
    switch theme {
    case .snow:
        r(5, ht+4, 18, ht+5, colCream); r(6, ht+2, 17, ht+3, colRed); r(8, ht+1, 15, ht+2, colRed); r(6, ht+3, 17, ht+3, colRedDk); r(11, ht, 12, ht+1, colCream)
    case .sakura:
        r(14, ht+1, 16, ht+2, colPink); r(12, ht+3, 14, ht+4, colPink); r(16, ht+3, 18, ht+4, colPink)
        r(13, ht+5, 14, ht+5, colPinkDk); r(16, ht+5, 17, ht+5, colPinkDk); r(14, ht+3, 16, ht+4, colCream); r(15, ht+3, 15, ht+3, colGold)
        r(18, ht+5, 19, ht+5, colGreen); r(19, ht+4, 19, ht+4, colGreen)
    case .cny:
        r(5, ht+4, 18, ht+5, colGold); r(6, ht+2, 17, ht+3, colRed); r(8, ht+1, 15, ht+2, colRed); r(10, ht+3, 13, ht+4, colGold); r(11, ht, 12, ht+1, colRedDk)
    case .rain, .nye:
        break
    }
}

/// Renders one authentic 1004x30 logical (= 1004x30 @1x or 2008x60 @2x; here 1004x30 scaled cleanly!)
/// Actually let's render at exact 1004x30? No — render at exact 1004x30? Better: exact 1004x30 is 1px=1pt,
/// and 2008x60 is exact Retina! For GIF we render crisp 1004x30 scaled 1:1? No, 1004x60? Let's render 1004x30? Wait:
/// `2008x60` -> downsampled 2x to `1004x30` is tiny, while `1004x60`? No, aspect ratio MUST be 1004:30 = 2008:60!
/// For the GIF, let's render `1004x60`? No, `1004x30` scaled 1.5x or exact `1200x36` — OR exact `1004x30` inside a sleek `1044x110` dark card with crisp title banner!
/// YES!! A `1044 x 120` dark sleek card GIF showing the FULL 1004x30 Touch Bar (drawn at 1004x30? No, 2008x60 -> half = 1004x30 is 1px, whereas 1400x... Wait: 2008x60 is 2008px wide! Let's render the Touch Bar at exact 1004x30? NO: render at `2008x60` for Poster and `1004x30`? Wait — in our engine robot is 48x48 on 2008x60, which is 24x24 on 1004x30! On 1004x30 (aspect 33.4:1), every 2px in 2008x60 = 1px in 1004x30, so scaling `1004x30` by 1x gives razor sharp pixels, or rendering `1004x30`? Let's render `2008x60` natively so ALL 3x icons & 3x font are 100% IDENTICAL to real Touch Bar, and for the GIF crop/frame at `1004x160`? Actually a `1004x60`? Wait: if we draw a `1004x30` Touch Bar at `1:1` (Wait: `1004` wide x `30` tall is super thin in chat previews!).
/// PRO TIP FOR WECHAT / XIAOHONGSHU / GROUP CHAT GIFs:
/// Put the Touch Bar inside a **sleek MacBook Pro dark keyboard-top frame (`1040 x 180` px)** — top label (`KEEPRUN x TOUCH BAR PIXEL WORLD` + live scene tag like `GUANGZHOU RAIN + DRAG FEEDING` / `WINTER SNOW` / `SAKURA BREEZE` / `NEW YEAR FIREWORKS`), middle **1004 x 60**? Wait: 1004x30 doubled vertically? No, keep exact aspect ratio! At `1004` wide, `30` tall is thin, whereas **zoomed 2x (`2008x60`)** or **showing the center 1200x60 at full 2x Retina inside a `1260 x 210` card** makes every pixel HUGE, crisp, and super legible in WeChat without even zooming in!!
/// EVEN BETTER: Show the FULL `2008x60` scaled cleanly or `1280x220`? Wait: `1004 x 30` has aspect `33.5 : 1`. In a `1080 x 300` GIF, we can show **TWO stacked crisp Touch Bar strips** OR **1 full-width `1004x30` (scaled cleanly to `1004x30`? Too small!)** — wait: at `1600` wide, `1600 / 33.5 = 48px` tall, which is STILL crisp! Let's render the **exact `2008x60` buffer** and for the GIF crop/scale? No — at **`1004` wide**, wait: what if the GIF is **`1080 x 240`**, showing:
/// - Top: Clean dark header + live scene caption (`01 / RAIN + DRAG-TO-FEED`, `02 / SNOW CAPS ON UI`, `03 / SAKURA BREEZE`, `04 / NEW YEAR FIREWORKS`)
/// - Middle: **Zoomed 1:1 Retina (`1004 x 60` window panning or showing Left UI + Robot + Snack + Right UI cleanly condensed to `1004 x 60` = exact 2x Retina height `60px`!)**!!
/// WAIT A SECOND!! `1004 x 60` AT FULL `60px` RETINA HEIGHT (keeping the exact same 48px robot, 33px pixel icons, 21px pixel font, just slightly tighter horizontal spacing so the entire bar fits in `1004 x 60` = `16.7 : 1`!) looks **TWICE AS BIG AND CRISP** in WeChat / 小红书 / 朋友圈 previews!!

func renderCompactRetinaBar(
    width barW: Int,
    theme: DemoTheme,
    t: Double,
    statusText: String,
    statusIcon: String,
    statusCol: RGB,
    botX: Int,
    botYOff: Int,
    botFacing: Int,
    botHappy: Bool,
    botArms: Int,
    botLeg: Int,
    botLabel: String?,
    botLabelCol: RGB,
    basketSnack: String,
    droppedSnack: (name: String, x: Int, y: Int)?,
    hearts: [(x: Int, y: Int)]
) -> Canvas {
    let c = Canvas(barW, 60, fill: hex(0x000000))
    let cy = 30
    let tint: RGB = {
        switch theme {
        case .rain: return hex(0xDCEEFF)
        case .snow: return hex(0xEEF6FF)
        case .sakura: return hex(0xFFF0F4)
        case .cny, .nye: return hex(0xFFF0CE)
        }
    }()

    // Background snow edge / sakura edge / stars
    if theme == .snow {
        var x = 14
        while x < barW - 14 {
            let pw = ((x * 7) % 16) + 8
            c.blendRect(x, 58, pw, 2, colSnow, alpha: 100)
            x += pw + 36
        }
    } else if theme == .sakura {
        var x = 32
        while x < barW - 32 {
            c.blendRect(x, 57, 4, 2, colPink, alpha: 145)
            x += 84
        }
    } else if theme == .nye {
        for i in 0..<20 {
            let sx = (i * 97 + 31) % barW
            let sy = (i * 19 + 5) % 34
            let a = Int(80 + (sin(t * 3.0 + Double(i)) + 1.0) * 85.0)
            c.blendRect(sx, sy, 2, 2, i % 2 == 0 ? colGold : colCream, alpha: a)
        }
    }

    func deco(_ x: Int, _ y: Int, _ w: Int) {
        if theme == .snow {
            c.fillRect(x + 4, max(0, y - 3), w - 8, 3, colWhite)
            c.fillRect(x + 2, max(0, y - 1), w - 4, 2, colSnow)
        } else if theme == .sakura {
            c.fillRect(x + w - 7, max(0, y - 2), 5, 3, colPink)
            c.fillRect(x + w - 5, max(0, y - 3), 3, 2, colWhite)
        }
    }

    // Left KeepRun + Hourglass tightly packed
    drawIcon(c, statusIcon, x: 16, y: cy - 16, sc: 3, col: statusCol)
    drawText(c, statusText, x: 58, y: cy - 10, sc: 3, col: statusText == "IDLE" ? tint : colCream)
    deco(16, cy - 16, 33)
    let hgX = 58 + textW(statusText, sc: 3) + 22
    drawIcon(c, "hourglass", x: hgX, y: cy - 16, sc: 3, col: tint)
    deco(hgX, cy - 16, 33)

    // Dropped snack
    if let ds = droppedSnack {
        drawSnack(c, ds.name, x: ds.x - 16, y: ds.y - 16, sc: 2)
    }

    // Robot
    drawRobot(c, x: botX - 24, y: 10 + botYOff, sc: 2, theme: theme, facing: botFacing, happy: botHappy, arms: botArms, legPhase: botLeg)

    if let lbl = botLabel {
        drawText(c, lbl, x: botX + 34, y: cy - 10, sc: 3, col: botLabelCol)
    }

    // Hearts
    for h in hearts {
        drawHeart(c, x: h.x, y: h.y, sc: 2)
    }

    // Basket
    let bx = barW - 340
    c.fillRect(bx - 4, 46, 40, 4, colTan)
    c.fillRect(bx - 2, 50, 36, 6, colTanDk)
    c.fillRect(bx + 2, 52, 6, 2, colTan); c.fillRect(bx + 14, 52, 6, 2, colTan); c.fillRect(bx + 26, 52, 6, 2, colTan)
    drawSnack(c, basketSnack, x: bx, y: 12 + Int(sin(t * 2.5) * 1.5), sc: 2)
    deco(bx, 12, 32)

    // Right 4 controls
    let rightStart = barW - 260
    for (i, nm) in ["sunLow", "sunHigh", "volLow", "volHigh"].enumerated() {
        let rx = rightStart + i * 62
        drawIcon(c, nm, x: rx, y: cy - 16, sc: 3, col: tint)
        deco(rx, cy - 16, 33)
    }

    // Full-width foreground weather (over UI & robot!)
    switch theme {
    case .rain:
        for i in 0..<32 {
            let speed = 190.0 + Double((i * 23) % 70)
            let rawY = (Double((i * 37) % 60) + t * speed).truncatingRemainder(dividingBy: 68.0) - 6.0
            let rawX = (Double((i * 89) % barW) - t * speed * 0.28).truncatingRemainder(dividingBy: Double(barW))
            let ix = Int(rawX < 0 ? rawX + Double(barW) : rawX)
            let iy = Int(rawY)
            let col = i % 2 == 0 ? colRain : colRainLt
            for s in 0..<4 {
                c.blendRect(ix + s, iy - s * 2, 2, 2, col, alpha: 230 - s * 45)
            }
            if iy >= 54 {
                c.blendRect(ix - 4, 55, 2, 2, colRainLt, alpha: 200)
                c.blendRect(ix + 4, 55, 2, 2, colRainLt, alpha: 200)
            }
        }
        // Splash on robot head
        let sp = Int(t * 6.0) % 2
        c.blendRect(botX - 6 + sp * 10, 8, 2, 2, colRainLt, alpha: 220)
        c.blendRect(botX - 2 + sp * 10, 6, 2, 2, colWhite, alpha: 210)

    case .snow:
        for i in 0..<36 {
            let sp = 18.0 + Double((i * 11) % 22)
            let ry = (Double((i * 29) % 60) + t * sp).truncatingRemainder(dividingBy: 64.0) - 2.0
            let rx = (Double((i * 73) % barW) - t * 10.0 + sin(t * 2.0 + Double(i)) * 12.0).truncatingRemainder(dividingBy: Double(barW))
            let ix = Int(rx < 0 ? rx + Double(barW) : rx), iy = Int(ry)
            if i % 4 == 0 {
                c.blendRect(ix - 2, iy, 6, 2, colWhite, alpha: 220)
                c.blendRect(ix, iy - 2, 2, 6, colWhite, alpha: 220)
            } else {
                c.blendRect(ix, iy, 3, 3, i % 2 == 0 ? colWhite : colSnow, alpha: 215)
            }
        }

    case .sakura:
        let shapes = [[".XX.","XXXX",".XX."], ["XX..",".XXX","..XX"], [".X..","XXX.",".XX."], ["..XX","XXX.","XX.."]]
        for i in 0..<26 {
            let vy = 18.0 + Double((i * 7) % 14)
            let vx = 30.0 + Double((i * 13) % 18)
            let ry = (Double((i * 31) % 60) + t * vy).truncatingRemainder(dividingBy: 66.0) - 4.0
            let rx = (Double((i * 97) % barW) - t * vx + sin(t * 2.5 + Double(i)) * 14.0).truncatingRemainder(dividingBy: Double(barW))
            let ix = Int(rx < 0 ? rx + Double(barW) : rx), iy = Int(ry)
            let sh = shapes[(i + Int(t * 3.0)) % 4]
            for (gy, row) in sh.enumerated() {
                for (gx, ch) in row.enumerated() where ch == "X" {
                    c.blendRect(ix + gx * 2, iy + gy * 2, 2, 2, (gx == 1 && gy == 1) ? colWhite : colPink, alpha: 225)
                }
            }
        }

    case .cny, .nye:
        if theme == .cny {
            for i in 0..<26 {
                let ry = (Double((i * 29) % 60) + t * 22.0).truncatingRemainder(dividingBy: 64.0) - 2.0
                let rx = (Double((i * 71) % barW) - t * 8.0).truncatingRemainder(dividingBy: Double(barW))
                c.blendRect(Int(rx < 0 ? rx + Double(barW) : rx), Int(ry), 2, 2, colWhite, alpha: 200)
            }
        }
        let bursts: [(cx: Double, cy: Double, offset: Double, cA: RGB, cB: RGB)] = [
            (Double(barW) * 0.28, 22, 0.0, colGold, colRed),
            (Double(barW) * 0.58, 18, 0.35, colPink, colCream),
            (Double(barW) * 0.72, 24, 0.65, colRainLt, colGold),
            (Double(barW) * 0.42, 16, 0.85, colRed, colGold),
        ]
        for b in bursts {
            let prog = (t * 0.9 + b.offset).truncatingRemainder(dividingBy: 1.0)
            if prog < 0.78 {
                let p = prog / 0.78
                let rad = p * 26.0
                let al = Int((1.0 - p) * 245.0)
                for k in 0..<8 {
                    let ang = Double(k) * (.pi / 4.0)
                    let sx = Int(b.cx + cos(ang) * rad), sy = Int(b.cy + sin(ang) * rad * 0.72)
                    c.blendRect(sx, sy, 3, 3, k % 2 == 0 ? b.cA : b.cB, alpha: al)
                    let tx = Int(b.cx + cos(ang) * rad * 0.58), ty = Int(b.cy + sin(ang) * rad * 0.42)
                    c.blendRect(tx, ty, 2, 2, b.cA, alpha: al / 2)
                }
            }
        }
    }

    return c
}

// MARK: - Main: Generate Showcase Poster PNG + Animated Demo GIF

let args = CommandLine.arguments
guard args.count >= 3 else { fputs("usage: <out_dir> <artifact_dir>\n", stderr); exit(1) }
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
let artDir = URL(fileURLWithPath: args[2], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

// 1) HIGH-RES STUDIO POSTER PNG (1440 x 880, crisp 5-scene showcase!)
let barW = 1320
let pW = 1440, pH = 920
let poster = Canvas(pW, pH, fill: hex(0x0D0D0F))

// Subtle accent header
drawText(poster, "KEEPRUN  X  TOUCH BAR PIXEL WORLD", x: 60, y: 42, sc: 4, col: colCream)
drawText(poster, "60FPS OLED PET + AI AGENT + LIVE WEATHER + ANTI-SLEEP", x: 60, y: 84, sc: 2, col: colBody)
poster.fillRect(60, 112, pW - 120, 2, hex(0x262422))

let posterScenes: [(tag: String, desc: String, bar: Canvas)] = [
    ("01  NEW YEAR FIREWORKS  +  AI THINKING", "ANTIGRAVITY HOOKS SYNCED IN REAL TIME",
     renderCompactRetinaBar(width: barW, theme: .nye, t: 0.25, statusText: "GUARD 59:42", statusIcon: "bolt", statusCol: colGold,
                            botX: 540, botYOff: 0, botFacing: 1, botHappy: false, botArms: 1, botLeg: 1,
                            botLabel: "THINKING...", botLabelCol: colCream, basketSnack: "cake", droppedSnack: nil, hearts: [])),
    ("02  LIVE GUANGZHOU RAIN  +  DRAG-TO-FEED", "REAL RAIN SPLASHES ON UI ICONS + TOSS SNACKS TO FEED",
     renderCompactRetinaBar(width: barW, theme: .rain, t: 0.6, statusText: "IDLE", statusIcon: "moon", statusCol: hex(0xDCEEFF),
                            botX: 560, botYOff: -6, botFacing: 1, botHappy: true, botArms: 3, botLeg: 3,
                            botLabel: "SWEET", botLabelCol: colPink, basketSnack: "battery", droppedSnack: ("cake", 760, 40), hearts: [(548, 8), (576, 12)])),
    ("03  WINTER SNOW  +  SNOW-CAPPED UI", "PIXEL SNOW CAPS RESTING DIRECTLY ON TOUCH BAR ICONS",
     renderCompactRetinaBar(width: barW, theme: .snow, t: 1.1, statusText: "IDLE", statusIcon: "moon", statusCol: hex(0xEEF6FF),
                            botX: 620, botYOff: 0, botFacing: 0, botHappy: false, botArms: 0, botLeg: 0,
                            botLabel: nil, botLabelCol: colCream, basketSnack: "cocoa", droppedSnack: nil, hearts: [])),
    ("04  SPRING SAKURA BREEZE", "TUMBLING PINK PETALS DRIFTING ACROSS THE ENTIRE BAR",
     renderCompactRetinaBar(width: barW, theme: .sakura, t: 1.4, statusText: "IDLE", statusIcon: "moon", statusCol: hex(0xFFF0F4),
                            botX: 480, botYOff: -2, botFacing: -1, botHappy: false, botArms: 0, botLeg: 2,
                            botLabel: nil, botLabelCol: colCream, basketSnack: "daifuku", droppedSnack: nil, hearts: [])),
    ("05  CHINESE NEW YEAR  +  SNOW + FIREWORKS", "FESTIVE MELON CAP + SNOWFLAKES + CRIMSON GOLD FIREWORKS",
     renderCompactRetinaBar(width: barW, theme: .cny, t: 0.45, statusText: "GUARD", statusIcon: "bolt", statusCol: colGold,
                            botX: 600, botYOff: -4, botFacing: 0, botHappy: true, botArms: 3, botLeg: 3,
                            botLabel: "FORTUNE!", botLabelCol: colGold, basketSnack: "dumpling", droppedSnack: nil, hearts: [(588, 10)])),
]

var curY = 144
for sc in posterScenes {
    drawText(poster, sc.tag, x: 60, y: curY, sc: 2, col: colCream)
    let dw = textW(sc.desc, sc: 2)
    drawText(poster, sc.desc, x: pW - 60 - dw, y: curY, sc: 2, col: colMuted)
    curY += 26
    // Sleek metallic MacBook bezel around the OLED Touch Bar
    poster.fillRect(54, curY - 6, barW + 12, 72, hex(0x28282C))
    poster.fillRect(56, curY - 4, barW + 8, 68, hex(0x121214))
    poster.blit(sc.bar, toX: 60, toY: curY)
    curY += 116
}

// Footer signature
poster.fillRect(60, pH - 64, pW - 120, 2, hex(0x262422))
drawText(poster, "NATIVE SWIFT + CUSTOM MTMR  /  ZERO DOCK  /  DRAG SNACKS  /  AUTO WEATHER", x: 60, y: pH - 42, sc: 2, col: colMuted)

let posterPath = outDir.appendingPathComponent("KeepRun_TouchBar_Poster.png").path
let artPosterPath = artDir.appendingPathComponent("KeepRun_TouchBar_Poster.png").path
poster.savePNG(posterPath)
poster.savePNG(artPosterPath)
print("Saved poster to \(posterPath)")

// 2) REAL LOOPING ANIMATED GIF (1140 x 176, 12fps x 8 seconds = 96 frames, cycling Rain+Feed -> Snow -> Sakura -> Fireworks!)
let gBarW = 1080
let gW = 1140, gH = 176
let gifURL = outDir.appendingPathComponent("KeepRun_TouchBar_Demo.gif")
let artGifURL = artDir.appendingPathComponent("KeepRun_TouchBar_Demo.gif")

let totalFrames = 96 // 24 frames (2s) per scene x 4 scenes = 8s seamless loop!
let frameDelay = 0.085

guard let dest = CGImageDestinationCreateWithURL(gifURL as CFURL, UTType.gif.identifier as CFString, totalFrames, nil) else {
    fatalError("Failed to create GIF destination")
}
let gifProps: [CFString: Any] = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]]
CGImageDestinationSetProperties(dest, gifProps as CFDictionary)

for f in 0..<totalFrames {
    let sceneIdx = f / 24
    let localF = f % 24
    let t = Double(f) * frameDelay
    let localT = Double(localF) * frameDelay

    let frame = Canvas(gW, gH, fill: hex(0x0D0D0F))
    let headerText: String
    let subText: String
    let bar: Canvas

    switch sceneIdx {
    case 0:
        headerText = "01  LIVE RAIN  +  DRAG-TO-FEED"
        subText = "GUANGZHOU WEATHER"
        // Robot sprints right toward dropped cake, chomps at frame 13, jumps happily!
        let eating = localF >= 13
        let rx = eating ? 580 : 380 + localF * 16
        let hop = eating ? ((localF % 3 == 0) ? -10 : -2) : 0
        let dropped: (String, Int, Int)? = eating ? nil : ("cake", 600, localF < 4 ? 14 + localF * 7 : 42)
        let hrs: [(Int, Int)] = eating ? [(rx - 14, 14 - (localF - 13) * 2), (rx + 18, 18 - (localF - 13) * 2)] : []
        bar = renderCompactRetinaBar(
            width: gBarW, theme: .rain, t: t,
            statusText: "IDLE", statusIcon: "moon", statusCol: hex(0xDCEEFF),
            botX: rx, botYOff: hop, botFacing: eating ? 0 : 1, botHappy: eating,
            botArms: eating ? 3 : 0, botLeg: eating ? 3 : ((localF % 2) + 1),
            botLabel: eating ? "SWEET" : nil, botLabelCol: colPink,
            basketSnack: eating ? "battery" : "cake", droppedSnack: dropped, hearts: hrs
        )
    case 1:
        headerText = "02  WINTER SNOW  +  SNOW-CAPPED UI"
        subText = "FREE ROAMING"
        let rx = 560 - localF * 5
        bar = renderCompactRetinaBar(
            width: gBarW, theme: .snow, t: t,
            statusText: "IDLE", statusIcon: "moon", statusCol: hex(0xEEF6FF),
            botX: rx, botYOff: (localF == 10 || localF == 11) ? -8 : 0,
            botFacing: -1, botHappy: false, botArms: 0, botLeg: (localF % 2) + 1,
            botLabel: nil, botLabelCol: colCream, basketSnack: "cocoa", droppedSnack: nil, hearts: []
        )
    case 2:
        headerText = "03  SAKURA BREEZE"
        subText = "SPRING THEME"
        let rx = 440 + localF * 4
        bar = renderCompactRetinaBar(
            width: gBarW, theme: .sakura, t: t,
            statusText: "IDLE", statusIcon: "moon", statusCol: hex(0xFFF0F4),
            botX: rx, botYOff: 0, botFacing: 1, botHappy: false, botArms: 0, botLeg: (localF % 2) + 1,
            botLabel: nil, botLabelCol: colCream, basketSnack: "daifuku", droppedSnack: nil, hearts: []
        )
    default:
        headerText = "04  NEW YEAR FIREWORKS  +  AI AGENT"
        subText = "ANTIGRAVITY SYNC"
        let done = localF >= 15
        let dots = String(repeating: ".", count: (localF / 3) % 3 + 1)
        let hrs: [(Int, Int)] = done ? [(440, 12 - (localF - 15) * 2), (484, 16 - (localF - 15) * 2)] : []
        bar = renderCompactRetinaBar(
            width: gBarW, theme: .nye, t: localT,
            statusText: "GUARD 59:42", statusIcon: "bolt", statusCol: colGold,
            botX: 460, botYOff: done ? ((localF % 3 == 0) ? -10 : 0) : ((localF % 2) * 2),
            botFacing: done ? 0 : 1, botHappy: done,
            botArms: done ? 3 : ((localF % 2) + 1), botLeg: done ? 3 : ((localF % 2) + 1),
            botLabel: done ? "DONE!" : "THINKING\(dots)", botLabelCol: done ? colPink : colCream,
            basketSnack: "cake", droppedSnack: nil, hearts: hrs
        )
    }

    drawText(frame, headerText, x: 30, y: 20, sc: 2, col: colCream)
    let sw = textW(subText, sc: 2)
    drawText(frame, subText, x: gW - 30 - sw, y: 20, sc: 2, col: colBody)

    // MacBook bezel + OLED Touch Bar
    frame.fillRect(24, 54, gBarW + 12, 72, hex(0x2A2A2E))
    frame.fillRect(26, 56, gBarW + 8, 68, hex(0x111113))
    frame.blit(bar, toX: 30, toY: 60)

    drawText(frame, "KEEPRUN  X  TOUCH BAR PIXEL WORLD", x: 30, y: 144, sc: 2, col: colMuted)

    let frameProps: [CFString: Any] = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: frameDelay]]
    CGImageDestinationAddImage(dest, frame.makeCGImage(), frameProps as CFDictionary)
}

CGImageDestinationFinalize(dest)
try? FileManager.default.removeItem(at: artGifURL)
try FileManager.default.copyItem(at: gifURL, to: artGifURL)
print("Saved animated GIF to \(gifURL.path)")
