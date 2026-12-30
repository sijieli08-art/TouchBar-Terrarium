#!/usr/bin/env swift
// Generates Showcase/TouchBar_Terrarium_Demo.gif and Showcase/TouchBar_Terrarium_Banner.png
// 100% original procedural pixel art matching our live Touch Bar engine!

import Cocoa
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct RGB {
    let r: UInt8, g: UInt8, b: UInt8
    init(_ hex: UInt32) {
        self.r = UInt8((hex >> 16) & 0xFF)
        self.g = UInt8((hex >> 8) & 0xFF)
        self.b = UInt8(hex & 0xFF)
    }
}

final class Canvas {
    let width: Int, height: Int
    var bytes: [UInt8]
    init(_ w: Int, _ h: Int) {
        width = w; height = h
        bytes = [UInt8](repeating: 0, count: w * h * 4)
        for i in stride(from: 3, to: bytes.count, by: 4) { bytes[i] = 255 }
    }
    func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB) {
        for yy in max(0, y)..<min(height, y + h) {
            for xx in max(0, x)..<min(width, x + w) {
                let o = (yy * width + xx) * 4
                bytes[o] = c.r; bytes[o + 1] = c.g; bytes[o + 2] = c.b
            }
        }
    }
    func blend(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB, _ a: Int) {
        guard a > 0 else { return }
        let ca = min(255, a)
        for yy in max(0, y)..<min(height, y + h) {
            for xx in max(0, x)..<min(width, x + w) {
                let o = (yy * width + xx) * 4
                let inv = 255 - ca
                bytes[o]     = UInt8((Int(c.r) * ca + Int(bytes[o]) * inv) / 255)
                bytes[o + 1] = UInt8((Int(c.g) * ca + Int(bytes[o + 1]) * inv) / 255)
                bytes[o + 2] = UInt8((Int(c.b) * ca + Int(bytes[o + 2]) * inv) / 255)
            }
        }
    }
    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, thickness: Int, _ c: RGB) {
        let steps = max(abs(x1 - x0), abs(y1 - y0), 1)
        let half = thickness / 2
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let x = Int((Double(x0) + Double(x1 - x0) * t).rounded())
            let y = Int((Double(y0) + Double(y1 - y0) * t).rounded())
            fill(x - half, y - half, thickness, thickness, c)
        }
    }
    func makeCGImage() -> CGImage {
        let data = Data(bytes)
        let provider = CGDataProvider(data: data as CFData)!
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
    }
}

let cBody = RGB(0xDC7856), cHi = RGB(0xEB9070), cShade = RGB(0xAD5438), cEye = RGB(0x161110)
let cCream = RGB(0xF5F2EB), cWhite = RGB(0xFFFFFF), cMuted = RGB(0x8A857E)
let cGold = RGB(0xFFBA42), cRed = RGB(0xFF4242), cRedDk = RGB(0xA82028)
let cPink = RGB(0xFF8FA8), cPinkDk = RGB(0xE06086), cSnow = RGB(0xCFE8FF)
let cCyan = RGB(0x7AD8FF), cGreen = RGB(0x52D681), cGreenDk = RGB(0x2F9E58)
let cTan = RGB(0xC49A6C), cTanDk = RGB(0x8C6742), cDarkMet = RGB(0x3D3A36)
let cHpDark = RGB(0x2B2D33), cHpBand = RGB(0xE8E2D8)

let font: [Character: [String]] = [
    "A": [".XXX.", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
    "B": ["XXXX.", "X...X", "X...X", "XXXX.", "X...X", "X...X", "XXXX."],
    "C": [".XXX.", "X...X", "X....", "X....", "X....", "X...X", ".XXX."],
    "D": ["XXXX.", "X...X", "X...X", "X...X", "X...X", "X...X", "XXXX."],
    "E": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "XXXXX"],
    "F": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "X...."],
    "G": [".XXX.", "X...X", "X....", "X.XXX", "X...X", "X...X", ".XXXX"],
    "H": ["X...X", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
    "I": ["XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "XXXXX"],
    "K": ["X...X", "X..X.", "X.X..", "XX...", "X.X..", "X..X.", "X...X"],
    "L": ["X....", "X....", "X....", "X....", "X....", "X....", "XXXXX"],
    "M": ["X...X", "XX.XX", "X.X.X", "X.X.X", "X...X", "X...X", "X...X"],
    "N": ["X...X", "XX..X", "X.X.X", "X..XX", "X...X", "X...X", "X...X"],
    "O": [".XXX.", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
    "P": ["XXXX.", "X...X", "X...X", "XXXX.", "X....", "X....", "X...."],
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
    ",": [".....", ".....", ".....", ".....", ".....", "..X..", ".X..."],
    ":": [".....", ".XX..", ".XX..", ".....", ".XX..", ".XX..", "....."],
    ".": [".....", ".....", ".....", ".....", ".....", ".XX..", ".XX.."],
    "!": ["..X..", "..X..", "..X..", "..X..", "..X..", ".....", "..X.."],
    "+": [".....", "..X..", "..X..", "XXXXX", "..X..", "..X..", "....."],
    "-": [".....", ".....", ".....", "XXXXX", ".....", ".....", "....."],
    "/": ["....X", "...X.", "...X.", "..X..", ".X...", ".X...", "X...."],
    " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
]

let icons: [String: [String]] = [
    "moon": ["...XXXX....",".XXXX......",".XXX.......","XXX........","XXX........","XXX........","XXX........","XXXX.....X.",".XXXX..XXX.","..XXXXXXX..","....XXXX..."],
    "bolt": ["......XXX..",".....XXX...","....XXX....","...XXX.....","..XXXXXXX..",".....XXX...","....XXX....","...XXX.....","..XXX......","..XX.......","..X........"],
    "hourglass": ["XXXXXXXXXXX",".X.......X.",".XX.....XX.","..XX...XX..","...XX.XX...","....XXX....","...XX.XX...","..XX.X.XX..",".XX.XXX.XX.",".X.XXXXX.X.","XXXXXXXXXXX"],
    "sunLow": [".....X.....","...........","..X.....X..","....XXX....","...XXXXX...","X..XXXXX..X","...XXXXX...","....XXX....","..X.....X..","...........",".....X....."],
    "sunHigh": [".....X.....",".X...X...X.","..X.....X..","....XXX....","...XXXXX...","XX.XXXXX.XX","...XXXXX...","....XXX....","..X.....X..",".X...X...X.",".....X....."],
    "volLow": [".....X.....","....XX.....","...XXX.....","XXXXXX.....","XXXXXX..X..","XXXXXX..X..","XXXXXX..X..","XXXXXX.....","...XXX.....","....XX.....",".....X....."],
    "volHigh": [".....X.....","....XX..X..","...XXX...X.","XXXXXX.X..X","XXXXXX..X.X","XXXXXX..X.X","XXXXXX..X.X","XXXXXX.X..X","...XXX...X.","....XX..X..",".....X....."]
]

func drawText(_ c: Canvas, _ s: String, x: Int, y: Int, scale: Int, col: RGB) {
    var cx = x
    for ch in s.uppercased() {
        if let g = font[ch] {
            for (gy, row) in g.enumerated() {
                for (gx, p) in row.enumerated() where p == "X" {
                    c.fill(cx + gx * scale, y + gy * scale, scale, scale, col)
                }
            }
        }
        cx += 6 * scale
    }
}

func drawIcon(_ c: Canvas, _ name: String, x: Int, y: Int, scale: Int, col: RGB) {
    guard let rows = icons[name] else { return }
    for (gy, row) in rows.enumerated() {
        for (gx, p) in row.enumerated() where p == "X" {
            c.fill(x + gx * scale, y + gy * scale, scale, scale, col)
        }
    }
}

func drawHeart(_ c: Canvas, x: Int, y: Int, scale: Int, col: RGB) {
    for (gy, row) in [".X.X.", "XXXXX", ".XXX.", "..X.."].enumerated() {
        for (gx, ch) in row.enumerated() where ch == "X" {
            c.fill(x + gx * scale, y + gy * scale, scale, scale, col)
        }
    }
}

func drawRobot(_ c: Canvas, ox: Int, oy: Int, hat: String, swayX: Int = 0, bobY: Int = 0, happy: Bool = false, headphones: Bool = false, armsUp: Int = 0, faceDir: Int = 0) {
    let s = 2
    let hatSpace = (hat == "sakura" || hat == "snow")
    let bodyTop = hatSpace ? 6 : 2
    let bodyBottom = hatSpace ? 19 : 17
    func rLeg(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ col: RGB) {
        c.fill(ox + x0*s, oy + y0*s, (x1-x0+1)*s, (y1-y0+1)*s, col)
    }
    func r(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ col: RGB) {
        c.fill(ox + (x0+swayX)*s, oy + (y0+bobY)*s, (x1-x0+1)*s, (y1-y0+1)*s, col)
    }
    for p in [(5,6),(8,9),(14,15),(17,18)] { rLeg(p.0, bodyBottom+1, p.1, 23, cShade) }
    r(3, bodyTop, 20, bodyBottom, cBody); r(3, bodyTop, 20, bodyTop, cHi); r(3, bodyBottom-1, 20, bodyBottom, cShade)
    let armBase = headphones ? (hatSpace ? bodyTop + 7 : bodyTop + 8) : (hatSpace ? bodyTop + 5 : bodyTop + 7)
    let lA = (armsUp == 1 || armsUp == 3) ? max(0, armBase - 4) : armBase
    let rA = (armsUp == 2 || armsUp == 3) ? max(0, armBase - 4) : armBase
    r(0, lA, 2, lA+3, cBody); r(0, lA+3, 2, lA+3, cShade)
    r(21, rA, 23, rA+3, cBody); r(21, rA+3, 23, rA+3, cShade)
    let ey = bodyTop + (hatSpace ? 4 : 5)
    let lx = 7 + (happy ? 0 : faceDir), rx = 15 + (happy ? 0 : faceDir)
    if happy {
        r(lx-1, ey+2, lx-1, ey+3, cEye); r(lx, ey+1, lx+1, ey+1, cEye); r(lx+2, ey+2, lx+2, ey+3, cEye)
        r(rx-1, ey+2, rx-1, ey+3, cEye); r(rx, ey+1, rx+1, ey+1, cEye); r(rx+2, ey+2, rx+2, ey+3, cEye)
        r(lx-2, ey+5, lx-1, ey+5, RGB(0xFF9CAD)); r(rx+2, ey+5, rx+3, ey+5, RGB(0xFF9CAD))
    } else {
        r(lx, ey, lx+1, ey+3, cEye); r(rx, ey, rx+1, ey+3, cEye)
    }
    if headphones {
        let cy0 = bodyTop + 2, cy1 = bodyTop + 6
        r(2, bodyTop-1, 21, bodyTop-1, cHpBand)
        r(1, bodyTop, 2, cy0, cHpBand); r(21, bodyTop, 22, cy0, cHpBand)
        r(0, cy0, 2, cy1, cHpDark); r(1, cy0+1, 1, cy1-1, cGold)
        r(21, cy0, 23, cy1, cHpDark); r(22, cy0+1, 22, cy1-1, cGold)
    }
    let ht = bodyTop - 6
    if hat == "sakura" {
        r(14, ht+1, 16, ht+2, cPink); r(12, ht+3, 14, ht+4, cPink); r(16, ht+3, 18, ht+4, cPink)
        r(13, ht+5, 14, ht+5, cPinkDk); r(16, ht+5, 17, ht+5, cPinkDk)
        r(14, ht+3, 16, ht+4, cCream); r(15, ht+3, 15, ht+3, cGold)
        r(18, ht+5, 19, ht+5, cGreen); r(19, ht+4, 19, ht+4, cGreen)
    } else if hat == "snow" {
        r(5, ht+4, 18, ht+5, cCream); r(6, ht+2, 17, ht+3, cRed); r(8, ht+1, 15, ht+2, cRed)
        r(6, ht+3, 17, ht+3, cRedDk); r(11, ht+0, 12, ht+1, cCream)
    }
}

func drawPixelCat(_ c: Canvas, ox: Int, oy: Int, flipX: Bool, happy: Bool, tailPhase: Int) {
    let s = 2, gridW = 20
    let cb = RGB(0x2B2C34), ch = RGB(0x474957), cd = RGB(0x1D1E24), cr = RGB(0x636678), ep = RGB(0xFF9CAD), eg = RGB(0xFFCA4A)
    func px(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ col: RGB) {
        let ax0 = flipX ? (gridW-1-x1) : x0
        let ax1 = flipX ? (gridW-1-x0) : x1
        c.fill(ox + ax0*s, oy + y0*s, (ax1-ax0+1)*s, (y1-y0+1)*s, col)
    }
    let tl = (tailPhase == 0) ? 0 : (tailPhase == 1 ? -1 : 1)
    px(1, 10+tl, 2, 13, ch); px(0, 7+tl, 1, 10+tl, cr); px(1, 6+tl, 2, 7+tl, ch); px(2, 12, 4, 14, cb)
    px(4, 9, 14, 15, cb); px(5, 8, 13, 9, ch); px(4, 14, 14, 15, cd)
    px(5, 16, 7, 17, ch); px(11, 16, 12, 17, cCream); px(14, 16, 15, 17, cCream)
    px(9, 10, 15, 10, cBody); px(13, 11, 14, 11, cGold)
    px(8, 3, 18, 9, cb); px(9, 2, 17, 3, ch); px(8, 2, 18, 2, cr)
    px(8, 0, 10, 2, ch); px(9, 1, 9, 2, ep); px(16, 0, 18, 2, ch); px(17, 1, 17, 2, ep)
    if happy {
        px(10, 5, 10, 5, eg); px(11, 4, 11, 4, eg); px(12, 5, 12, 5, eg)
        px(15, 5, 15, 5, eg); px(16, 4, 16, 4, eg); px(17, 5, 17, 5, eg)
    } else {
        px(10, 4, 11, 6, eg); px(11, 5, 11, 6, RGB(0x141214))
        px(15, 4, 16, 6, eg); px(16, 5, 16, 6, RGB(0x141214))
    }
    px(13, 6, 14, 6, ep); px(18, 6, 19, 6, cr); px(18, 8, 19, 8, cr)
}

func drawGauge(_ c: Canvas, cx: Int, baseY: Int, load: Double, bounceY: Int, steam: Bool, tint: RGB) {
    let isRed = load >= 0.72
    let cy = baseY + bounceY
    if steam {
        c.blend(cx - 28, max(2, cy - 42), 10, 6, cWhite, 225)
        c.blend(cx - 12, max(1, cy - 46), 10, 6, cCream, 190)
        c.blend(cx + 12, max(1, cy - 44), 10, 6, cWhite, 215)
        c.blend(cx + 24, max(3, cy - 38), 8, 5, cCream, 170)
    }
    for i in 0...20 {
        let frac = Double(i) / 20.0
        let ang = Double.pi + frac * Double.pi
        let rx = cx + Int((cos(ang) * 34.0).rounded())
        let ry = cy + Int((sin(ang) * 31.0).rounded())
        let col: RGB = frac >= 0.72 ? (isRed ? cRed : cRedDk) : (frac >= 0.50 ? (frac <= load ? cGold : RGB(0x5A4B2A)) : (frac <= load ? tint : RGB(0x4A4742)))
        c.fill(rx - 2, ry - 2, 4, 4, col)
    }
    c.fill(cx - 36, cy + 1, 72, 3, isRed ? cRedDk : cDarkMet)
    let ang = Double.pi + load * Double.pi
    let nx = cx + Int((cos(ang) * 25.0).rounded())
    let ny = cy + Int((sin(ang) * 23.0).rounded())
    c.line(cx, cy, nx, ny, thickness: 3, isRed ? cRed : (load >= 0.50 ? cGold : cBody))
    c.fill(cx - 4, cy - 4, 8, 8, tint); c.fill(cx - 2, cy - 2, 4, 4, cEye)
}

func drawRoundFirework(_ c: Canvas, cx: Double, cy: Double, age: Double, colA: RGB, colB: RGB, rMax: Double) {
    let prog = min(1.0, max(0.0, age / 1.25))
    let ease = 1.0 - pow(1.0 - prog, 2.4)
    let droop = prog * prog * 8.0
    let fade = prog < 0.55 ? 1.0 : max(0.0, 1.0 - (prog - 0.55) / 0.45)
    for k in 0..<12 {
        let ang = Double(k) * (2.0 * Double.pi / 12.0) + 0.15
        let col = (k % 2 == 0) ? colA : colB
        for t in 1...3 {
            let tf = max(0.0, ease - Double(t) * 0.12)
            let tx = Int((cx + cos(ang) * rMax * tf).rounded())
            let ty = Int((cy + sin(ang) * rMax * tf + droop * 0.5).rounded())
            c.blend(tx, ty, 2, 2, col, Int(fade * Double(180 - t * 50)))
        }
        let hx = Int((cx + cos(ang) * rMax * ease).rounded())
        let hy = Int((cy + sin(ang) * rMax * ease + droop).rounded())
        c.blend(hx, hy, 2, 2, col, Int(fade * 255))
    }
}

func drawBubble(_ c: Canvas, cx: Int, cy: Int, tint: RGB) {
    let art = ["..XXXX..",".XWW..X.","XW.....X","X......X","X......X","X.....PX",".X...PX.","..XXXX.."]
    for (gy, row) in art.enumerated() {
        for (gx, ch) in row.enumerated() {
            if ch == "X" { c.blend(cx - 8 + gx*2, cy - 8 + gy*2, 2, 2, tint, 210) }
            else if ch == "W" { c.blend(cx - 8 + gx*2, cy - 8 + gy*2, 2, 2, cWhite, 240) }
            else if ch == "P" { c.blend(cx - 8 + gx*2, cy - 8 + gy*2, 2, 2, cPink, 170) }
        }
    }
}

func drawFlower(_ c: Canvas, cx: Int, floorY: Int, col: RGB) {
    let art = ["...PP...","..PPPP..",".PPYYPP.","..PPPP..","...GG...",".g.GG.g.","..gGGg..","...GG..."]
    for (gy, row) in art.enumerated() {
        for (gx, ch) in row.enumerated() {
            if ch == "P" { c.fill(cx-8+gx*2, floorY-16+gy*2, 2, 2, col) }
            else if ch == "Y" { c.fill(cx-8+gx*2, floorY-16+gy*2, 2, 2, cGold) }
            else if ch == "G" { c.fill(cx-8+gx*2, floorY-16+gy*2, 2, 2, cGreen) }
            else if ch == "g" { c.fill(cx-8+gx*2, floorY-16+gy*2, 2, 2, cGreenDk) }
        }
    }
}

func renderTouchBarScene(_ c: Canvas, barX: Int, barY: Int, barW: Int, scene: Int, t: Double) {
    // Sleek black glass Touch Bar slot with aluminum frame
    c.fill(barX - 4, barY - 4, barW + 8, 68, RGB(0x2A2A2E))
    c.fill(barX - 2, barY - 2, barW + 4, 64, RGB(0x141416))
    c.fill(barX, barY, barW, 60, RGB(0x000000))

    let tint: RGB = (scene == 0) ? RGB(0xFFF0F4) : (scene == 4 ? RGB(0xEEF6FF) : cCream)
    let cy = barY + 30

    // Left KeepRun + Hourglass + Snack Basket
    if scene == 2 {
        drawIcon(c, "bolt", x: barX + 14, y: cy - 12, scale: 2, col: cGold)
        drawText(c, "59:42", x: barX + 42, y: cy - 7, scale: 2, col: tint)
    } else {
        drawIcon(c, "moon", x: barX + 14, y: cy - 12, scale: 2, col: tint)
        drawText(c, "IDLE", x: barX + 42, y: cy - 7, scale: 2, col: tint)
    }
    let hgX = barX + 114
    drawIcon(c, "hourglass", x: hgX, y: cy - 12, scale: 2, col: tint)
    // Snack basket right next to hourglass
    let bx = hgX + 36
    c.fill(bx, barY + 46, 26, 4, cTan); c.fill(bx + 2, barY + 50, 22, 5, cTanDk)
    c.fill(bx + 5, barY + 28, 16, 12, cGreen); c.fill(bx + 7, barY + 30, 12, 8, cWhite) // cute mini snack

    // Scene-specific background & playground content
    switch scene {
    case 0: // Sakura + Pixel Black Cat Cameo!
        let botX = barX + 345
        let catX = barX + 278 + Int(sin(t * 2.0) * 4.0)
        drawPixelCat(c, ox: catX, oy: barY + 22, flipX: false, happy: Int(t * 2) % 2 == 0, tailPhase: Int(t * 3) % 3)
        drawRobot(c, ox: botX, oy: barY + 10, hat: "sakura", happy: true, faceDir: -1)
        drawText(c, "MEOW!", x: barX + 310, y: barY + 5, scale: 2, col: cGold)
        drawHeart(c, x: botX + 16, y: barY + 4 + Int(sin(t * 4) * 3), scale: 2, col: cPink)
        // Drifting sakura petals over ENTIRE bar!
        for i in 0..<24 {
            let px = barX + ((i * 53 + 700 - Int(t * 58) - (i % 3) * 14) % barW)
            let py = barY + ((i * 29 + Int(t * 28)) % 56)
            c.blend(px, py, 6, 4, i % 2 == 0 ? cPink : RGB(0xFFB5C8), 220)
            c.blend(px + 2, py + 1, 2, 2, cWhite, 210)
        }
        drawGauge(c, cx: barX + barW - 210, baseY: barY + 49, load: 0.34, bounceY: 0, steam: false, tint: tint)

    case 1: // Music Mode: Headphones + Head Sway + Bottom Spectrum Bars!
        for i in 0..<26 {
            let bx2 = barX + 195 + i * 14
            let h = 4 + Int((sin(t * 5.2 + Double(i) * 0.6) + 1.0) * 5.5)
            c.blend(bx2, barY + 58 - h, 6, h, i % 4 == 0 ? cBody : cCream, 125)
        }
        let sway = [-1, 0, 1, 0][Int(t * 4.0) % 4]
        let bob = [0, 1, 0, 1][Int(t * 4.0) % 4]
        let botX = barX + 355
        drawRobot(c, ox: botX, oy: barY + 10, hat: "none", swayX: sway, bobY: bob, happy: true, headphones: true)
        // Floating golden music note
        let nx = botX + 54 + sway * 2, ny = barY + 12 + Int(sin(t * 4.5) * 4)
        c.fill(nx, ny + 6, 4, 4, cGold); c.fill(nx + 2, ny, 2, 8, cGold); c.fill(nx + 4, ny, 4, 2, cGold)
        drawGauge(c, cx: barX + barW - 210, baseY: barY + 49, load: 0.42, bounceY: 0, steam: false, tint: tint)

    case 2: // Heavy Load: Antigravity THINKING... + Overheated RED Jumping Steam Gauge!
        let step = Int(t * 3.0) % 2
        drawRobot(c, ox: barX + 265, oy: barY + 10 + (step == 0 ? 2 : 0), hat: "none", armsUp: step + 1, faceDir: 1)
        let dots = String(repeating: ".", count: (Int(t * 2.5) % 3) + 1)
        drawText(c, "THINKING\(dots)", x: barX + 328, y: cy - 7, scale: 2, col: cCream)
        let bounce = -Int(abs(sin(t * 11.0)) * 6.0)
        drawGauge(c, cx: barX + barW - 210, baseY: barY + 49, load: 0.92, bounceY: bounce, steam: true, tint: tint)

    case 3: // Double-Tap Toys: Crisp 1:1 Round Fireworks + Floating Bubbles + Floor Flowers!
        drawFlower(c, cx: barX + 230, floorY: barY + 59, col: cPink)
        drawFlower(c, cx: barX + 495, floorY: barY + 59, col: cCyan)
        drawRobot(c, ox: barX + 350, oy: barY + 10, hat: "none", happy: true)
        drawRoundFirework(c, cx: Double(barX + 285), cy: Double(barY + 28), age: (t.truncatingRemainder(dividingBy: 1.25)), colA: cGold, colB: cPink, rMax: 23)
        drawRoundFirework(c, cx: Double(barX + 455), cy: Double(barY + 26), age: ((t + 0.55).truncatingRemainder(dividingBy: 1.25)), colA: cCyan, colB: cGold, rMax: 20)
        drawBubble(c, cx: barX + 530 + Int(sin(t * 3) * 6), cy: barY + 28 - Int(t * 8) % 16, tint: cCyan)
        drawGauge(c, cx: barX + barW - 210, baseY: barY + 49, load: 0.28, bounceY: 0, steam: false, tint: tint)

    default: // Winter Snow Night + Snow Caps on UI Icons!
        drawRobot(c, ox: barX + 340 + Int(sin(t * 1.4) * 28), oy: barY + 10, hat: "snow", faceDir: cos(t * 1.4) >= 0 ? 1 : -1)
        // Snow caps on icons
        c.fill(barX + 16, barY + 15, 18, 3, cWhite)
        c.fill(hgX + 2, barY + 15, 18, 3, cWhite)
        for i in 0..<32 {
            let sx = barX + ((i * 47 + 900 - Int(t * 22)) % barW)
            let sy = barY + ((i * 19 + Int(t * 30)) % 58)
            c.blend(sx, sy, i % 3 == 0 ? 4 : 2, i % 3 == 0 ? 4 : 2, i % 2 == 0 ? cWhite : cSnow, 220)
        }
        drawGauge(c, cx: barX + barW - 210, baseY: barY + 49, load: 0.30, bounceY: 0, steam: false, tint: tint)
    }

    // Right 4 pixel controls (Brightness & Volume)
    let rNames = ["sunLow", "sunHigh", "volLow", "volHigh"]
    for (i, name) in rNames.enumerated() {
        let rx = barX + barW - 142 + i * 34
        drawIcon(c, name, x: rx, y: cy - 12, scale: 2, col: tint)
        if scene == 4 {
            c.fill(rx + 2, barY + 15, 18, 3, cWhite)
        }
    }
}

let outDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
    .appendingPathComponent("Showcase", isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

// 1. Render Animated Showcase GIF (860x132, 40 frames across all 5 scenes!)
let gifURL = outDir.appendingPathComponent("TouchBar_Terrarium_Demo.gif")
let gifW = 860, gifH = 132
let sceneLabels = [
    "SAKURA WEATHER + PIXEL BLACK CAT CAMEO",
    "MUSIC MODE: HEADPHONES + HEAD SWAY + SPECTRUM",
    "AI AGENT THINKING + OVERHEATED STEAM LOAD GAUGE",
    "DOUBLE-TAP TOYS: ROUND FIREWORKS, BUBBLES & FLOWERS",
    "WINTER SNOWFALL + ICON SNOW CAPS"
]
let totalFrames = 40
guard let dest = CGImageDestinationCreateWithURL(gifURL as CFURL, UTType.gif.identifier as CFString, totalFrames, nil) else {
    fatalError("Failed to create GIF destination")
}
CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)

for f in 0..<totalFrames {
    let scene = f / 8
    let localT = Double(f % 8) * 0.22
    let c = Canvas(gifW, gifH)
    c.fill(0, 0, gifW, gifH, RGB(0x0E0E10))
    drawText(c, "TOUCHBAR TERRARIUM", x: 24, y: 14, scale: 2, col: cBody)
    drawText(c, sceneLabels[scene], x: 280, y: 16, scale: 1, col: cMuted)
    renderTouchBarScene(c, barX: 20, barY: 48, barW: 820, scene: scene, t: localT)
    let props = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.16]] as CFDictionary
    CGImageDestinationAddImage(dest, c.makeCGImage(), props)
}
CGImageDestinationFinalize(dest)
print("Saved \(gifURL.path)")

// 2. Render Static High-Impact Editorial Banner PNG (900x480)
let bannerURL = outDir.appendingPathComponent("TouchBar_Terrarium_Banner.png")
let b = Canvas(900, 480)
b.fill(0, 0, 900, 480, RGB(0x0E0E10))
drawText(b, "TOUCHBAR TERRARIUM", x: 36, y: 24, scale: 3, col: cCream)
drawText(b, "30FPS PIXEL-ART WORLD + AI PET + STEAM GAUGE + KEEPRUN", x: 38, y: 54, scale: 1, col: cBody)

let stripRows: [(Int, String, Double)] = [
    (0, "SAKURA + PIXEL BLACK CAT CAMEO", 0.5),
    (1, "MUSIC HEADPHONES + SPECTRUM STAGE", 0.4),
    (2, "AI THINKING + RED STEAM LOAD GAUGE", 0.7),
    (3, "ROUND FIREWORKS + BUBBLES + FLOOR FLOWERS", 0.55)
]
for (idx, item) in stripRows.enumerated() {
    let baseY = 82 + idx * 98
    drawText(b, item.1, x: 40, y: baseY, scale: 1, col: cMuted)
    renderTouchBarScene(b, barX: 36, barY: baseY + 14, barW: 828, scene: item.0, t: item.2)
}

let rep = NSBitmapImageRep(cgImage: b.makeCGImage())
try rep.representation(using: .png, properties: [:])!.write(to: bannerURL)
print("Saved \(bannerURL.path)")
