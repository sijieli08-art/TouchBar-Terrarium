#!/usr/bin/env swift
// Generates unified Minimal Cream (Style A) pixel-art UI icons for the entire Touch Bar,
// matching the exact pixel aesthetic and palette of the orange pixel robot.
// Each icon is centered on a 48x48 transparent PNG (24pt @2x Retina) using crisp 3x3 pixel blocks.
//
// Usage: swift generate_pixel_icons.swift <output_icons_dir> [contact_sheet_png]
import AppKit
import Foundation

struct RGB { let r: UInt8, g: UInt8, b: UInt8 }
func hex(_ v: UInt32) -> RGB { RGB(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF)) }

let cream  = hex(0xF5F2EB)
let muted  = hex(0x8A857E)
let amber  = hex(0xFFBA42)
let orange = hex(0xDC7856)
let red    = hex(0xFF5A5A)

// 11x11 crisp pixel glyphs
let glyphs: [String: [String]] = [
    "moon": [
        "...XXXX....",
        ".XXXX......",
        ".XXX.......",
        "XXX........",
        "XXX........",
        "XXX........",
        "XXX........",
        "XXXX.....X.",
        ".XXXX..XXX.",
        "..XXXXXXX..",
        "....XXXX..."
    ],
    "bolt": [
        "......XXX..",
        ".....XXX...",
        "....XXX....",
        "...XXX.....",
        "..XXXXXXX..",
        ".....XXX...",
        "....XXX....",
        "...XXX.....",
        "..XXX......",
        "..XX.......",
        "..X........"
    ],
    "lock": [
        "...XXXXX...",
        "..XX...XX..",
        "..X.....X..",
        "..X.....X..",
        "XXXXXXXXXXX",
        "XXXXXXXXXXX",
        "XXXXX.XXXXX",
        "XXXXX.XXXXX",
        "XXXXXXXXXXX",
        "XXXXXXXXXXX",
        "..........."
    ],
    "alert": [
        "....XXX....",
        "....XXX....",
        "....XXX....",
        "....XXX....",
        "....XXX....",
        "....XXX....",
        ".....X.....",
        "...........",
        "....XXX....",
        "....XXX....",
        "..........."
    ],
    "hourglass": [
        "XXXXXXXXXXX",
        ".X.......X.",
        ".XX.....XX.",
        "..XX...XX..",
        "...XX.XX...",
        "....XXX....",
        "...XX.XX...",
        "..XX.X.XX..",
        ".XX.XXX.XX.",
        ".X.XXXXX.X.",
        "XXXXXXXXXXX"
    ],
    "sunLow": [
        ".....X.....",
        "...........",
        "..X.....X..",
        "....XXX....",
        "...XXXXX...",
        "X..XXXXX..X",
        "...XXXXX...",
        "....XXX....",
        "..X.....X..",
        "...........",
        ".....X....."
    ],
    "sunHigh": [
        ".....X.....",
        ".X...X...X.",
        "..X.....X..",
        "....XXX....",
        "...XXXXX...",
        "XX.XXXXX.XX",
        "...XXXXX...",
        "....XXX....",
        "..X.....X..",
        ".X...X...X.",
        ".....X....."
    ],
    "volLow": [
        ".....X.....",
        "....XX.....",
        "...XXX.....",
        "XXXXXX.....",
        "XXXXXX..X..",
        "XXXXXX..X..",
        "XXXXXX..X..",
        "XXXXXX.....",
        "...XXX.....",
        "....XX.....",
        ".....X....."
    ],
    "volHigh": [
        ".....X.....",
        "....XX..X..",
        "...XXX...X.",
        "XXXXXX.X..X",
        "XXXXXX..X.X",
        "XXXXXX..X.X",
        "XXXXXX..X.X",
        "XXXXXX.X..X",
        "...XXX...X.",
        "....XX..X..",
        ".....X....."
    ]
]

let iconSpecs: [(filename: String, glyph: String, color: RGB)] = [
    ("moon_muted.png",  "moon",      cream),
    ("bolt_amber.png",  "bolt",      amber),
    ("lock_orange.png", "lock",      orange),
    ("alert_red.png",   "alert",     red),
    ("hourglass.png",   "hourglass", cream),
    ("sun_low.png",     "sunLow",    cream),
    ("sun_high.png",    "sunHigh",   cream),
    ("vol_low.png",     "volLow",    cream),
    ("vol_high.png",    "volHigh",   cream)
]

func renderIcon(rows: [String], color: RGB, canvasSize: Int = 48, pixelScale: Int = 3) -> [UInt8] {
    var data = [UInt8](repeating: 0, count: canvasSize * canvasSize * 4)
    let gw = rows.first?.count ?? 11
    let gh = rows.count
    let ox = (canvasSize - gw * pixelScale) / 2
    let oy = (canvasSize - gh * pixelScale) / 2

    for (gy, row) in rows.enumerated() {
        for (gx, ch) in row.enumerated() where ch == "X" {
            for sy in 0..<pixelScale {
                for sx in 0..<pixelScale {
                    let px = ox + gx * pixelScale + sx
                    let py = oy + gy * pixelScale + sy
                    if px >= 0 && px < canvasSize && py >= 0 && py < canvasSize {
                        let o = (py * canvasSize + px) * 4
                        data[o]     = color.r
                        data[o + 1] = color.g
                        data[o + 2] = color.b
                        data[o + 3] = 255
                    }
                }
            }
        }
    }
    return data
}

func savePNG(_ rgba: [UInt8], width: Int, height: Int, to path: String) {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: width * 4,
        bitsPerPixel: 32
    )!
    memcpy(rep.bitmapData!, rgba, rgba.count)
    rep.size = NSSize(width: width / 2, height: height / 2)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate_pixel_icons.swift <output_icons_dir> [contact_sheet_png]\n", stderr)
    exit(1)
}
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

var renderedList: [[UInt8]] = []
for spec in iconSpecs {
    guard let rows = glyphs[spec.glyph] else { continue }
    let rgba = renderIcon(rows: rows, color: spec.color)
    savePNG(rgba, width: 48, height: 48, to: outDir.appendingPathComponent(spec.filename).path)
    renderedList.append(rgba)
}
print("Wrote \(iconSpecs.count) pixel UI icons to \(outDir.path)")

if args.count >= 3 {
    let scale = 3
    let tile = 48 * scale + 16
    let W = iconSpecs.count * tile
    let H = tile
    var sheet = [UInt8](repeating: 0, count: W * H * 4)
    for i in 0..<(W * H) {
        sheet[i * 4] = 8; sheet[i * 4 + 1] = 8; sheet[i * 4 + 2] = 10; sheet[i * 4 + 3] = 255
    }
    for (idx, rgba) in renderedList.enumerated() {
        for y in 0..<48 {
            for x in 0..<48 {
                let so = (y * 48 + x) * 4
                guard rgba[so + 3] > 0 else { continue }
                for sy in 0..<scale {
                    for sx in 0..<scale {
                        let dx = idx * tile + 8 + x * scale + sx
                        let dy = 8 + y * scale + sy
                        let doff = (dy * W + dx) * 4
                        sheet[doff]     = rgba[so]
                        sheet[doff + 1] = rgba[so + 1]
                        sheet[doff + 2] = rgba[so + 2]
                        sheet[doff + 3] = 255
                    }
                }
            }
        }
    }
    savePNG(sheet, width: W, height: H, to: args[2])
    print("Wrote icon contact sheet to \(args[2])")
}
