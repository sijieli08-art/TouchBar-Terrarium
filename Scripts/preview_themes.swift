#!/usr/bin/env swift
// Renders a preview sheet of 8 modular pixel themes for the no-mouth terracotta pixel robot:
// Each theme shows: Robot with hat/weather particles (6x zoom + 1:1 48x48 Touch Bar) + Exclusive Theme Snack (6x zoom + 1:1 48x48)!
//
// Usage: swift preview_themes.swift <output_png>
import AppKit
import Foundation

struct RGB { let r: UInt8, g: UInt8, b: UInt8 }
func hex(_ v: UInt32) -> RGB { RGB(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF)) }

let colBody   = hex(0xDC7856)
let colHi     = hex(0xEB9070)
let colShade  = hex(0xAD5438)
let colEye    = hex(0x161110)
let colCream  = hex(0xF5F2EB)
let colWhite  = hex(0xFFFFFF)
let colSnow   = hex(0xCFE8FF)
let colRain   = hex(0x6BB6FF)
let colRed    = hex(0xE83E46)
let colRedDk  = hex(0xA82028)
let colGold   = hex(0xFFBA42)
let colGoldDk = hex(0xC98824)
let colPink   = hex(0xFF94B2)
let colPinkDk = hex(0xE06086)
let colPurple = hex(0x6E42A8)
let colPurpDk = hex(0x492875)
let colUmbr   = hex(0x4FA3E3)
let colUmbrDk = hex(0x2F74AD)
let colGreen  = hex(0x52C472)
let colBrown  = hex(0x9A6238)
let colBrnDk  = hex(0x6E4020)
let colOrange = hex(0xFF8C24)

struct Canvas24 {
    var px = [[RGB?]](repeating: [RGB?](repeating: nil, count: 24), count: 24)
    mutating func set(_ x: Int, _ y: Int, _ c: RGB?) {
        guard x >= 0, x < 24, y >= 0, y < 24 else { return }
        px[y][x] = c
    }
    mutating func rect(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: RGB) {
        guard x0 <= x1, y0 <= y1 else { return }
        for y in y0...y1 { for x in x0...x1 { set(x, y, c) } }
    }
}

enum ThemeID: String, CaseIterable {
    case normal     = "DEFAULT"
    case snow       = "SNOW"
    case sakura     = "SAKURA"
    case rain       = "RAIN"
    case cny        = "CNY"
    case christmas  = "XMAS"
    case halloween  = "HALLOWEEN"
    case midAutumn  = "MIDAUTUMN"
}

func drawThemedRobot(_ theme: ThemeID) -> Canvas24 {
    var c = Canvas24()
    let hasTopHat = (theme != .normal && theme != .midAutumn)
    let x0 = 3, x1 = 20
    let t = hasTopHat ? 6 : 2
    let b = hasTopHat ? 19 : 17
    let floorY = 23

    // 4 chunky legs
    for pair in [(5,6),(8,9),(14,15),(17,18)] {
        c.rect(pair.0, b + 1, pair.1, floorY, colShade)
    }

    // Body (full width x=3..20, no mouth!)
    c.rect(x0, t, x1, b, colBody)
    c.rect(x0, t, x1, t, colHi)
    c.rect(x0, b - 1, x1, b, colShade)

    // Arms
    let ay = t + (hasTopHat ? 5 : 7)
    c.rect(0, ay, 2, ay + 3, colBody); c.rect(0, ay + 3, 2, ay + 3, colShade)
    c.rect(21, ay, 23, ay + 3, colBody); c.rect(21, ay + 3, 23, ay + 3, colShade)

    // Iconic no-mouth eyes
    let ey = t + (hasTopHat ? 4 : 5)
    c.rect(7, ey, 8, ey + 3, colEye)
    c.rect(15, ey, 16, ey + 3, colEye)

    // Theme hat / weather / festival overlay!
    switch theme {
    case .normal:
        break

    case .snow:
        // Cozy red knit beanie with cream ribbed cuff & pom-pom + falling snow pixels
        c.rect(5, 4, 18, 5, colCream) // fluffy cuff
        c.rect(6, 2, 17, 3, colRed)
        c.rect(8, 1, 15, 2, colRed)
        c.rect(6, 3, 17, 3, colRedDk)
        c.rect(11, 0, 12, 1, colCream) // pom-pom
        // Snowflakes
        c.set(1, 2, colSnow); c.set(22, 4, colWhite); c.set(2, 19, colSnow); c.set(22, 17, colSnow)

    case .sakura:
        // Delicate 5-petal sakura blossom perched slightly tilted on top-right of head + falling petals
        // Flower centered around (15, 3)
        c.rect(14, 1, 16, 2, colPink)   // top petal
        c.rect(12, 3, 14, 4, colPink)   // left petal
        c.rect(16, 3, 18, 4, colPink)   // right petal
        c.rect(13, 5, 14, 5, colPinkDk) // bottom-left petal
        c.rect(16, 5, 17, 5, colPinkDk) // bottom-right petal
        c.rect(14, 3, 16, 4, colCream)  // soft center
        c.set(15, 3, colGold)           // stamen dot
        // Tiny green leaf beside blossom
        c.rect(18, 5, 19, 5, colGreen); c.set(19, 4, colGreen)
        // Floating petals
        c.rect(1, 3, 2, 3, colPink); c.set(2, 4, colPinkDk)
        c.rect(21, 17, 22, 17, colPink)

    case .rain:
        // Cute mini pixel blue umbrella held overhead + diagonal rain drops
        c.rect(7, 1, 16, 1, colUmbr)
        c.rect(5, 2, 18, 3, colUmbr)
        c.rect(4, 3, 19, 4, colUmbrDk)
        c.rect(6, 2, 10, 2, colSnow) // umbrella highlight
        c.rect(11, 0, 12, 0, colCream) // tip
        c.rect(11, 5, 12, 5, colCream) // handle stem
        // Rain streaks
        c.set(1, 1, colRain); c.set(0, 2, colRain)
        c.set(22, 2, colRain); c.set(21, 3, colRain)
        c.set(2, 17, colRain); c.set(1, 18, colRain)
        c.set(22, 18, colRain); c.set(21, 19, colRain)

    case .cny:
        // Festive Chinese New Year red-and-gold melon cap with gold emblem & top knot + spark
        c.rect(5, 4, 18, 5, colGold)   // gold trim band
        c.rect(6, 2, 17, 3, colRed)    // crimson dome
        c.rect(8, 1, 15, 2, colRed)
        c.rect(10, 3, 13, 4, colGold)  // center gold badge
        c.rect(11, 0, 12, 1, colRedDk) // top button knot
        // Festive gold sparks
        c.set(1, 2, colGold); c.set(22, 3, colGold); c.set(2, 18, colRed)

    case .christmas:
        // Classic Santa hat sloping playfully to the right with fluffy white trim & dangling pom-pom
        c.rect(4, 4, 19, 5, colCream)  // white fur brim
        c.rect(6, 2, 17, 3, colRed)
        c.rect(8, 1, 16, 2, colRed)
        c.rect(12, 0, 18, 1, colRed)
        c.rect(17, 1, 20, 3, colRedDk) // drooping tip
        c.rect(19, 3, 21, 5, colCream) // pom-pom
        // Snow
        c.set(1, 3, colSnow); c.set(22, 17, colSnow)

    case .halloween:
        // Classic purple witch hat with gold buckle band & crooked pointy tip
        c.rect(2, 4, 21, 5, colPurpDk) // wide brim
        c.rect(6, 3, 17, 3, colGold)   // gold band
        c.rect(10, 3, 13, 3, colOrange)// buckle highlight
        c.rect(7, 2, 16, 2, colPurple)
        c.rect(9, 1, 15, 1, colPurple)
        c.rect(11, 0, 14, 0, colPurple) // crooked tip
        c.set(1, 18, colOrange); c.set(22, 2, colGold)

    case .midAutumn:
        // Glowing golden harvest moon orb floating beside head + subtle gold stars
        c.rect(19, 0, 22, 3, colGold)
        c.set(19, 0, nil); c.set(22, 0, nil); c.set(19, 3, nil); c.set(22, 3, nil)
        c.rect(20, 1, 21, 2, colCream) // bright moon core
        c.set(1, 1, colGold); c.set(2, 18, colGold)
    }

    return c
}

// Exclusive seasonal/festival pixel snacks (16x16 grid!)
let snackPalette: [Character: RGB] = [
    "W": colCream, "S": hex(0xD8D2C8), "R": colRed, "r": colRedDk,
    "Y": colGold,  "y": colGoldDk,     "P": colPink, "p": colPinkDk,
    "G": colGreen, "g": hex(0x368A4E), "B": colBrown, "b": colBrnDk,
    "O": colOrange,"o": hex(0xCC6214), "K": colEye, "C": hex(0x523420),
    "U": colSnow,
]

let themeSnacks: [ThemeID: (name: String, rows: [String])] = [
    .normal: ("BATTERY", [
        "................","................","................","................",
        "..WWWWWWWWWWW...",".WKKKKKKKKKKKW..",".WKGG.GG.GG.KWW.",".WKGG.GG.GG.KWW.",
        ".WKGg.Gg.Gg.KWW.",".WKGg.Gg.Gg.KWW.",".WKKKKKKKKKKKW..","..WWWWWWWWWWW...",
        "................","................","................","................",
    ]),
    .snow: ("COCOA", [
        "................",".....W...W......","......W...W.....",".....W...W......",
        "................","...RRRRRRRRR....","...RWWWWWWWRR...", "...RCCCCCCCR.R..",
        "...RRRRRRRRR.R..","...RRRRRRRRRR...","...RWWWWWWWR....","...RRRRRRRRR....",
        "...rrrrrrrrr....","....rrrrrrr.....","................","................",
    ]),
    .sakura: ("DAIFUKU", [
        "................","................","................","......PPPP......",
        "....PPPPPPPP....","...PPPPPPPPPP...","..PPPPPPPPPPPP..","..PPPPWPPWPPPP..",
        "..PPPPPPPPPPPP..","..pPPPPPPPPPPp..","..GGGGGGGGGGGG..","...gGGGGGGGGg...",
        "....gggggggg....","................","................","................",
    ]),
    .rain: ("TEA", [
        "................","......W..W......",".....W..W.......","................",
        "...GGGGGGGGGG...","..GWWWWWWWWWWG..","..GggggggggggG..","..GGGGGGGGGGGG..",
        "..GGGGWWWWGGGG..","..GGGGGGGGGGGG..","...GggggggggG...","....GGGGGGGG....",
        "....gggggggg....","................","................","................",
    ]),
    .cny: ("DUMPLING", [
        "................","................","................","................",
        ".....WWWWWW.....","...WWSSSSSSWW...","..WSSWWWWWWSSW..",".WSWWWWWWWWWWWS.",
        ".WWWWWWWWWWWWWW.",".WWWWWWWWWWWWWW.","..SSSSSSSSSSSS..","...SSSSSSSSSS...",
        "................","................","................","................",
    ]),
    .christmas: ("GINGER", [
        "................",".....BBBBBB.....","....BBBBBBBB....","....BBWBBWBB....",
        "....BBBBBBBB....",".....BBBBBB.....","..BBBBBBBBBBBB..","..BBBBBRRBBBBB..",
        ".....BBGGBB.....",".....BBBBBB.....","....BBBBBBBB....","....BBB..BBB....",
        "....bbb..bbb....","................","................","................",
    ]),
    .halloween: ("PUMPKIN", [
        "................",".......GG.......","......GGG.......","....OOOOOOOO....",
        "...OoooOOoooO...","..OOoOOOOOOoOO..","..OOYOOOOOOYOO..","..OYYYOOOOYYYO..",
        "..OOOOOOOOOOOO..","..OOYOYOOYOYOO..","..OOOYYYYYYOOO..","...OOooooooOO...",
        "....oooooooo....","................","................","................",
    ]),
    .midAutumn: ("MOONCAKE", [
        "................","................","....YYYYYYYY....","...YyyyyyyyyY...",
        "..YyYYYYYYYYyY..","..YyYyyYYyyYyY..","..YyYyYYYYyYyY..","..YyYYYYYYYYyY..",
        "..YyYyYYYYyYyY..","..YyYyyYYyyYyY..","..YyYYYYYYYYyY..","...YyyyyyyyyY...",
        "....yyyyyyyy....","................","................","................",
    ]),
]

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
    "W": ["X...X","X...X","X...X","X.X.X","X.X.X","XX.XX","X...X"],
    "X": ["X...X","X...X",".X.X.","..X..",".X.X.","X...X","X...X"],
    "Y": ["X...X","X...X",".X.X.","..X..","..X..","..X..","..X.."],
    " ": [".....",".....",".....",".....",".....",".....","....."],
]

// 4 columns x 2 rows layout
let cols = 4, rowsCount = 2
let cardW = 300, cardH = 260, gap = 20, pad = 28
let W = pad * 2 + cols * cardW + (cols - 1) * gap
let H = pad * 2 + rowsCount * cardH + (rowsCount - 1) * gap

var buf = [UInt8](repeating: 0, count: W * H * 4)
for i in 0..<(W * H) { buf[i*4] = 12; buf[i*4+1] = 12; buf[i*4+2] = 14; buf[i*4+3] = 255 }

func fillRect(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int, _ c: RGB) {
    for yy in y..<(y + rh) where yy >= 0 && yy < H {
        for xx in x..<(x + rw) where xx >= 0 && xx < W {
            let o = (yy * W + xx) * 4
            buf[o] = c.r; buf[o+1] = c.g; buf[o+2] = c.b; buf[o+3] = 255
        }
    }
}

func drawLabel(_ s: String, x: Int, y: Int, scale sc: Int, color: RGB) {
    var cx = x
    for ch in s {
        if let g = font[ch] {
            for (gy, row) in g.enumerated() {
                for (gx, p) in row.enumerated() where p == "X" {
                    fillRect(cx + gx * sc, y + gy * sc, sc, sc, color)
                }
            }
        }
        cx += 6 * sc
    }
}

for (idx, theme) in ThemeID.allCases.enumerated() {
    let col = idx % cols
    let row = idx / cols
    let cx = pad + col * (cardW + gap)
    let cy = pad + row * (cardH + gap)

    // Pitch-black OLED card
    fillRect(cx, cy, cardW, cardH, hex(0x000000))
    drawLabel(theme.rawValue, x: cx + 14, y: cy + 12, scale: 2, color: colCream)

    // 5x zoomed Robot (24*5 = 120px)
    let robot = drawThemedRobot(theme)
    let rx = cx + 18, ry = cy + 44
    for gy in 0..<24 {
        for gx in 0..<24 {
            if let col = robot.px[gy][gx] {
                fillRect(rx + gx * 5, ry + gy * 5, 5, 5, col)
            }
        }
    }

    // 6x zoomed Exclusive Snack (16*6 = 96px)
    if let snack = themeSnacks[theme] {
        let sx = cx + 174, sy = cy + 56
        for (gy, srow) in snack.rows.enumerated() {
            for (gx, ch) in srow.enumerated() {
                if let col = snackPalette[ch] {
                    fillRect(sx + gx * 6, sy + gy * 6, 6, 6, col)
                }
            }
        }
        drawLabel(snack.name, x: cx + 174, y: cy + 162, scale: 2, color: colGold)
    }

    // Bottom bar: actual 1:1 Touch Bar 48x48px side-by-side preview!
    let barY = cy + 194
    fillRect(cx + 14, barY, cardW - 28, 56, hex(0x0A0A0C))
    let bx1 = cx + 82, by1 = barY + 4
    for gy in 0..<24 {
        for gx in 0..<24 {
            if let col = robot.px[gy][gx] {
                fillRect(bx1 + gx * 2, by1 + gy * 2, 2, 2, col)
            }
        }
    }
    if let snack = themeSnacks[theme] {
        let bx2 = cx + 158, by2 = barY + 4
        for (gy, srow) in snack.rows.enumerated() {
            for (gx, ch) in srow.enumerated() {
                if let col = snackPalette[ch] {
                    fillRect(bx2 + gx * 3, by2 + gy * 3, 3, 3, col)
                }
            }
        }
    }
}

let outPath = CommandLine.arguments[1]
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: W * 4, bitsPerPixel: 32)!
memcpy(rep.bitmapData!, buf, buf.count)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: outPath))
print("Wrote 8-theme preview sheet to \(outPath)")
