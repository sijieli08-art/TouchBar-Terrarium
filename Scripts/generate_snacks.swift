#!/usr/bin/env swift
// Generates all 12 pixel snacks (5 base snacks + 7 seasonal/weather/festival exclusive snacks)
// as 48x48 Retina PNGs (16x16 grid @ 3x) into ~/Library/Application Support/KeepRun/avatar/snacks/
//
// Usage: swift generate_snacks.swift <output_snacks_dir>
import AppKit
import Foundation

struct RGB { let r: UInt8, g: UInt8, b: UInt8 }
func hex(_ v: UInt32) -> RGB { RGB(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF)) }

let palette: [Character: RGB] = [
    "W": hex(0xF5F2EB),
    "S": hex(0xD8D2C8),
    "G": hex(0x52D681),
    "g": hex(0x2F9E58),
    "Y": hex(0xFFBA42),
    "y": hex(0xC98824),
    "O": hex(0xDC7856),
    "o": hex(0xCC6214),
    "P": hex(0xFF8FA8),
    "p": hex(0xD86682),
    "R": hex(0xE83E46),
    "r": hex(0xA82028),
    "M": hex(0x88D18A),
    "m": hex(0x589C5C),
    "C": hex(0x2B2F36),
    "c": hex(0x464C56),
    "K": hex(0x18161A),
    "T": hex(0xC49A6C),
    "B": hex(0x9A6238),
    "b": hex(0x6E4020),
    "H": hex(0x523420), // hot cocoa dark chocolate
    "N": hex(0xFF8C24), // bright pumpkin orange
]

let snacks: [(id: String, rows: [String])] = [
    // 5 Core Base Snacks
    ("battery", [
        "................","................","................","................",
        "..WWWWWWWWWWW...",".WCCCCCCCCCCCW..",".WCGG.GG.GG.CWW.",".WCGG.GG.GG.CWW.",
        ".WCGg.Gg.Gg.CWW.",".WCGg.Gg.Gg.CWW.",".WCCCCCCCCCCCW..","..WWWWWWWWWWW...",
        "................","................","................","................",
    ]),
    ("chip", [
        "................","....Y..Y..Y.....","....Y..Y..Y.....","...ccccccccc....",
        ".YYcCCCCCCCcYY..","...cCYYYYYCc....","...cCYOOOYCc....",".YYcCYOWOYCcYY..",
        "...cCYOOOYCc....","...cCYYYYYCc....",".YYcCCCCCCCcYY..","...ccccccccc....",
        "....Y..Y..Y.....","....Y..Y..Y.....","................","................",
    ]),
    ("dango", [
        "................","............T...","..........PPP...",".........PPPPP..",
        ".........PPPPP..","........WWWWp...",".......WWWWW....",".......WWWWW....",
        "......MMMWS.....",".....MMMMM......",".....MMMMM......","....T.mmm.......",
        "...T............","..T.............","................","................",
    ]),
    ("mochi", [
        "................","................","................","......WWWW......",
        "....WWWWWWWW....","...WWWWWWWWWW...","..WWWWWWWWWWWW..","..WWWKWWWWKWWW..",
        "..WWPKWWWWKPWW..","..WWWWWWWWWWWW..","..SWWWWWWWWWWS..","...SSWWWWWWSS...",
        "....SSSSSSSS....","................","................","................",
    ]),
    ("cake", [
        "................",".......G........","......RRR.......",".....RRRRr......",
        "....WWWWWWW.....","...WWWWWWWWW....","..WWWWWWWWWWW...","..WWSSWWWSSWW...",
        "..YYYYYYYYYYY...","..RRRRRRRRRRR...","..YYYYYYYYYYY...","..yyyyyyyyyyy...",
        "..TTTTTTTTTTT...","................","................","................",
    ]),

    // 7 Seasonal / Weather / Festival Exclusive Snacks
    ("cocoa", [
        "................",".....W...W......","......W...W.....",".....W...W......",
        "................","...RRRRRRRRR....","...RWWWWWWWRR...","...RHHHHHHHR.R..",
        "...RRRRRRRRR.R..","...RRRRRRRRRR...","...RWWWWWWWR....","...RRRRRRRRR....",
        "...rrrrrrrrr....","....rrrrrrr.....","................","................",
    ]),
    ("daifuku", [
        "................","................","................","......PPPP......",
        "....PPPPPPPP....","...PPPPPPPPPP...","..PPPPPPPPPPPP..","..PPPPWPPWPPPP..",
        "..PPPPPPPPPPPP..","..pPPPPPPPPPPp..","..GGGGGGGGGGGG..","...gGGGGGGGGg...",
        "....gggggggg....","................","................","................",
    ]),
    ("tea", [
        "................","......W..W......",".....W..W.......","................",
        "...GGGGGGGGGG...","..GWWWWWWWWWWG..","..GggggggggggG..","..GGGGGGGGGGGG..",
        "..GGGGWWWWGGGG..","..GGGGGGGGGGGG..","...GggggggggG...","....GGGGGGGG....",
        "....gggggggg....","................","................","................",
    ]),
    ("dumpling", [
        "................","................","................","................",
        ".....WWWWWW.....","...WWSSSSSSWW...","..WSSWWWWWWSSW..",".WSWWWWWWWWWWWS.",
        ".WWWWWWWWWWWWWW.",".WWWWWWWWWWWWWW.","..SSSSSSSSSSSS..","...SSSSSSSSSS...",
        "................","................","................","................",
    ]),
    ("ginger", [
        "................",".....BBBBBB.....","....BBBBBBBB....","....BBWBBWBB....",
        "....BBBBBBBB....",".....BBBBBB.....","..BBBBBBBBBBBB..","..BBBBBRRBBBBB..",
        ".....BBGGBB.....",".....BBBBBB.....","....BBBBBBBB....","....BBB..BBB....",
        "....bbb..bbb....","................","................","................",
    ]),
    ("pumpkin", [
        "................",".......GG.......","......GGG.......","....NNNNNNNN....",
        "...NoooNNoooN...","..NNoNNNNNNoNN..","..NNYNNNNNNYNN..","..NYYYNNNNYYYN..",
        "..NNNNNNNNNNNN..","..NNYNYNNYNYNN..","..NNNYYYYYYNNN..","...NNooooooNN...",
        "....oooooooo....","................","................","................",
    ]),
    ("mooncake", [
        "................","................","....YYYYYYYY....","...YyyyyyyyyY...",
        "..YyYYYYYYYYyY..","..YyYyyYYyyYyY..","..YyYyYYYYyYyY..","..YyYYYYYYYYyY..",
        "..YyYyYYYYyYyY..","..YyYyyYYyyYyY..","..YyYYYYYYYYyY..","...YyyyyyyyyY...",
        "....yyyyyyyy....","................","................","................",
    ]),
]

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate_snacks.swift <output_snacks_dir>\n", stderr)
    exit(1)
}
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let scale = 3
let size = 16 * scale

for snack in snacks {
    var rgba = [UInt8](repeating: 0, count: size * size * 4)
    for (gy, row) in snack.rows.enumerated() {
        for (gx, ch) in row.enumerated() {
            guard let col = palette[ch] else { continue }
            for sy in 0..<scale {
                for sx in 0..<scale {
                    let o = ((gy * scale + sy) * size + (gx * scale + sx)) * 4
                    rgba[o] = col.r; rgba[o + 1] = col.g; rgba[o + 2] = col.b; rgba[o + 3] = 255
                }
            }
        }
    }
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
    memcpy(rep.bitmapData!, rgba, rgba.count)
    rep.size = NSSize(width: size / 2, height: size / 2)
    try rep.representation(using: .png, properties: [:])!.write(to: outDir.appendingPathComponent("\(snack.id).png"))
}
print("Wrote \(snacks.count) pixel snacks to \(outDir.path)")
