#!/usr/bin/env swift
// Hand-drawn 16x16 pixel-art snack sprites preview (rendered at both 8x zoom and actual 48x48 Touch Bar size):
// 1. Battery (像素电池)
// 2. AI Chip (像素芯片)
// 3. Caviar Tin (像素鱼子酱罐头 — in case user meant literal Caviar!)
// 4. Dango Skewer (像素三色小团子串)
// 5. White Mochi Dango (像素白糯米团子)
// 6. Strawberry Cake (像素草莓小蛋糕)
// 7. Pixel Snack Basket (像素零食小筐)
//
// Usage: swift preview_snacks.swift <output_png>
import AppKit
import Foundation

struct RGB { let r: UInt8, g: UInt8, b: UInt8 }
func hex(_ v: UInt32) -> RGB { RGB(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF)) }

let palette: [Character: RGB] = [
    "W": hex(0xF5F2EB), // warm cream white
    "S": hex(0xD8D2C8), // soft cream shadow
    "G": hex(0x52D681), // bright battery green
    "g": hex(0x2F9E58), // dark battery green
    "Y": hex(0xFFBA42), // amber gold
    "y": hex(0xC98824), // deep gold
    "O": hex(0xDC7856), // terracotta orange
    "o": hex(0xA65236), // dark terracotta
    "P": hex(0xFF8FA8), // sakura pink
    "p": hex(0xD86682), // deep pink
    "R": hex(0xFF4D5A), // strawberry red
    "r": hex(0xC22D3A), // dark strawberry
    "M": hex(0x88D18A), // matcha green
    "m": hex(0x589C5C), // dark matcha
    "B": hex(0x3B5998), // royal caviar blue
    "b": hex(0x223663), // dark caviar blue
    "C": hex(0x2B2F36), // silicon dark charcoal
    "c": hex(0x464C56), // silicon edge highlight
    "K": hex(0x18161A), // caviar pearl / outline
    "k": hex(0x56525C), // pearl glint
    "T": hex(0xC49A6C), // wooden skewer / basket tan
    "t": hex(0x8C6742), // basket dark brown
]

// All sprites hand-crafted on a crisp 16x16 pixel grid (3x = 48x48 Retina Touch Bar!)
let snacks: [(label: String, rows: [String])] = [
    ("BATTERY", [
        "................",
        "................",
        "................",
        "................",
        "..WWWWWWWWWWW...",
        ".WCCCCCCCCCCCW..",
        ".WCGG.GG.GG.CWW.",
        ".WCGG.GG.GG.CWW.",
        ".WCGg.Gg.Gg.CWW.",
        ".WCGg.Gg.Gg.CWW.",
        ".WCCCCCCCCCCCW..",
        "..WWWWWWWWWWW...",
        "................",
        "................",
        "................",
        "................",
    ]),
    ("AI CHIP", [
        "................",
        "....Y..Y..Y.....",
        "....Y..Y..Y.....",
        "...ccccccccc....",
        ".YYcCCCCCCCcYY..",
        "...cCYYYYYCc....",
        "...cCYOOOYCc....",
        ".YYcCYOWOYCcYY..",
        "...cCYOOOYCc....",
        "...cCYYYYYCc....",
        ".YYcCCCCCCCcYY..",
        "...ccccccccc....",
        "....Y..Y..Y.....",
        "....Y..Y..Y.....",
        "................",
        "................",
    ]),
    ("CAVIAR", [
        "................",
        "................",
        "................",
        "....KKKKKKKK....",
        "..KKkKKkKKkKKK..",
        ".KKkKKKkkKKkKKK.",
        ".YYYYYYYYYYYYYY.",
        ".YBBBBBBBBBBBBY.",
        ".YBbbYYYYYYbbBY.",
        ".YBbbYWWWWYbbBY.",
        ".YBbbYYYYYYbbBY.",
        ".YbbbbbbbbbbbbY.",
        "..YYYYYYYYYYYY..",
        "................",
        "................",
        "................",
    ]),
    ("DANGO 3", [
        "................",
        "............T...",
        "..........PPP...",
        ".........PPPPP..",
        ".........PPPPP..",
        "........WWWWp...",
        ".......WWWWW....",
        ".......WWWWW....",
        "......MMMWS.....",
        ".....MMMMM......",
        ".....MMMMM......",
        "....T.mmm.......",
        "...T............",
        "..T.............",
        "................",
        "................",
    ]),
    ("MOCHI", [
        "................",
        "................",
        "................",
        "......WWWW......",
        "....WWWWWWWW....",
        "...WWWWWWWWWW...",
        "..WWWWWWWWWWWW..",
        "..WWWKWWWWKWWW..",
        "..WWPKWWWWKPWW..",
        "..WWWWWWWWWWWW..",
        "..SWWWWWWWWWWS..",
        "...SSWWWWWWSS...",
        "....SSSSSSSS....",
        "................",
        "................",
        "................",
    ]),
    ("CAKE", [
        "................",
        ".......G........",
        "......RRR.......",
        ".....RRRRr......",
        "....WWWWWWW.....",
        "...WWWWWWWWW....",
        "..WWWWWWWWWWW...",
        "..WWSSWWWSSWW...",
        "..YYYYYYYYYYY...",
        "..RRRRRRRRRRR...",
        "..YYYYYYYYYYY...",
        "..yyyyyyyyyyy...",
        "..TTTTTTTTTTT...",
        "................",
        "................",
        "................",
    ]),
    ("BASKET", [
        "................",
        "................",
        "................",
        ".....TTTTTT.....",
        "....T......T....",
        "...T........T...",
        "..TTTTTTTTTTTT..",
        "..TttTttTttTtT..",
        "..TtTTtTTtTTtT..",
        "...TttTttTttT...",
        "...TtTTtTTtTT...",
        "....TttTttTt....",
        "....tttttttt....",
        "................",
        "................",
        "................",
    ]),
]

let font: [Character: [String]] = [
    "3": ["XXXXX","...X.","..X..","...X.","....X","X...X",".XXX."],
    "A": [".XXX.","X...X","X...X","XXXXX","X...X","X...X","X...X"],
    "B": ["XXXX.","X...X","X...X","XXXX.","X...X","X...X","XXXX."],
    "C": [".XXX.","X...X","X....","X....","X....","X...X",".XXX."],
    "D": ["XXXX.","X...X","X...X","X...X","X...X","X...X","XXXX."],
    "E": ["XXXXX","X....","X....","XXXX.","X....","X....","XXXXX"],
    "G": [".XXX.","X...X","X....","X.XXX","X...X","X...X",".XXXX"],
    "H": ["X...X","X...X","X...X","XXXXX","X...X","X...X","X...X"],
    "I": ["XXXXX","..X..","..X..","..X..","..X..","..X..","XXXXX"],
    "K": ["X...X","X..X.","X.X..","XX...","X.X..","X..X.","X...X"],
    "M": ["X...X","XX.XX","X.X.X","X.X.X","X...X","X...X","X...X"],
    "N": ["X...X","XX..X","X.X.X","X..XX","X...X","X...X","X...X"],
    "O": [".XXX.","X...X","X...X","X...X","X...X","X...X",".XXX."],
    "P": ["XXXX.","X...X","X...X","XXXX.","X....","X....","X...."],
    "R": ["XXXX.","X...X","X...X","XXXX.","X.X..","X..X.","X...X"],
    "S": [".XXXX","X....","X....",".XXX.","....X","....X","XXXX."],
    "T": ["XXXXX","..X..","..X..","..X..","..X..","..X..","..X.."],
    "V": ["X...X","X...X","X...X","X...X","X...X",".X.X.","..X.."],
    "Y": ["X...X","X...X",".X.X.","..X..","..X..","..X..","..X.."],
    " ": [".....",".....",".....",".....",".....",".....","....."],
]

let zoom = 8 // 16*8 = 128px zoomed
let tile = 16 * zoom + 28
let pad = 28
let W = pad * 2 + snacks.count * tile
let H = pad * 2 + 28 + tile + 16 + 64

var buf = [UInt8](repeating: 0, count: W * H * 4)
for i in 0..<(W * H) { buf[i*4] = 10; buf[i*4+1] = 10; buf[i*4+2] = 12; buf[i*4+3] = 255 }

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

let cream = hex(0xF5F2EB)
for (idx, item) in snacks.enumerated() {
    let tx = pad + idx * tile
    let tw = item.label.count * 12 - 2
    drawLabel(item.label, x: tx + (tile - 12 - tw) / 2, y: pad, scale: 2, color: cream)

    // 8x zoomed preview
    let zy = pad + 26
    fillRect(tx, zy, tile - 12, tile - 12, hex(0x000000))
    for (gy, row) in item.rows.enumerated() {
        for (gx, ch) in row.enumerated() {
            if let col = palette[ch] {
                fillRect(tx + 8 + gx * zoom, zy + 8 + gy * zoom, zoom, zoom, col)
            }
        }
    }

    // Actual 48x48 Touch Bar 1:1 size below
    let ay = zy + tile + 6
    let ax = tx + (tile - 12 - 48) / 2
    fillRect(ax - 6, ay - 6, 60, 60, hex(0x000000))
    for (gy, row) in item.rows.enumerated() {
        for (gx, ch) in row.enumerated() {
            if let col = palette[ch] {
                fillRect(ax + gx * 3, ay + gy * 3, 3, 3, col)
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
print("Wrote snacks preview to \(outPath)")
