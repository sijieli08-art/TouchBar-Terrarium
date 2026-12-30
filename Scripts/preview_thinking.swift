#!/usr/bin/env swift
// Renders 4 distinct "THINKING" animation concepts for the orange pixel robot on a clean preview sheet
// (8x zoom + 1x actual 48x48 Touch Bar scale), pure procedural pixel art.
//
// Usage: swift preview_thinking.swift <output_png>
import AppKit
import Foundation

let grid = 24

struct RGB { let r: UInt8, g: UInt8, b: UInt8 }
func hex(_ v: UInt32) -> RGB { RGB(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF)) }

let colBody   = hex(0xDC7856)
let colHi     = hex(0xEB9070)
let colShade  = hex(0xAD5438)
let colEye    = hex(0x161110)
let colCream  = hex(0xF5F2EB)
let colAmber  = hex(0xFFBA42)
let colMuted  = hex(0x7A756E)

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
}

/// Draws a slightly compact centered robot (16x14 including legs, centered at (11.5, 11.5))
/// so rotating 360 degrees in the vertical screen plane NEVER clips at the 24x24 edges!
func drawCompactRobot(blink: Bool = false, gazeDX: Int = 0, gazeDY: Int = 0, mouth: Bool = false, fullSize: Bool = false) -> Canvas {
    var c = Canvas()
    if fullSize {
        // Full 24x24 upright robot (for non-rotating or small-tilt schemes)
        let x0 = 3, x1 = 20, t = 3, b = 17
        for pair in [(5,6),(8,9),(14,15),(17,18)] { c.rect(pair.0, b+1, pair.1, 22, colShade) }
        c.rect(x0, t, x1, b, colBody)
        c.rect(x0, t, x1, t, colHi)
        c.rect(x0, b-1, x1, b, colShade)
        c.rect(0, t+6, 2, t+9, colBody); c.rect(0, t+9, 2, t+9, colShade)
        c.rect(21, t+6, 23, t+9, colBody); c.rect(21, t+9, 23, t+9, colShade)
        let ey = t + 5
        if blink {
            c.rect(6, ey+2, 9, ey+3, colEye)
            c.rect(14, ey+2, 17, ey+3, colEye)
        } else {
            c.rect(7+gazeDX, ey+gazeDY, 8+gazeDX, ey+3+gazeDY, colEye)
            c.rect(15+gazeDX, ey+gazeDY, 16+gazeDX, ey+3+gazeDY, colEye)
        }
        if mouth {
            c.rect(11, ey+6, 12, ey+6, colEye)
        }
        return c
    }

    // Centered 16x16 footprint inside 24x24 so diagonal 45-degree rotation fits cleanly!
    // Body: x=5..18 (14 wide), y=5..15 (11 tall)
    // Arms: x=3..4 and x=19..20
    // Legs: y=16..19
    let x0 = 5, x1 = 18, t = 5, b = 15
    for pair in [(6,7),(9,10),(13,14),(16,17)] { c.rect(pair.0, b+1, pair.1, 19, colShade) }
    c.rect(x0, t, x1, b, colBody)
    c.rect(x0, t, x1, t, colHi)
    c.rect(x0, b, x1, b, colShade)
    c.rect(3, t+4, 4, t+6, colBody); c.rect(3, t+6, 4, t+6, colShade)
    c.rect(19, t+4, 20, t+6, colBody); c.rect(19, t+6, 20, t+6, colShade)

    let ey = t + 3
    if blink {
        c.rect(7, ey+1, 9, ey+2, colEye)
        c.rect(14, ey+1, 16, ey+2, colEye)
    } else {
        // Cute dazed blank dots/vertical eyes
        c.rect(8, ey, 9, ey+2, colEye)
        c.rect(14, ey, 15, ey+2, colEye)
    }
    if mouth {
        c.rect(11, ey+4, 12, ey+4, colEye)
    }
    return c
}

/// Nearest-neighbor pixel rotation in the 2D vertical plane + vertical bobbing `dy`
func transform(_ src: Canvas, angleDeg: Double, dy: Int = 0) -> Canvas {
    var out = Canvas()
    let rad = -angleDeg * .pi / 180.0
    let cosA = cos(rad), sinA = sin(rad)
    let cx = Double(grid - 1) / 2.0
    let cy = Double(grid - 1) / 2.0

    for y in 0..<grid {
        for x in 0..<grid {
            let dx = Double(x) - cx
            let dyy = Double(y - dy) - cy
            let sx = Int((dx * cosA - dyy * sinA + cx).rounded())
            let sy = Int((dx * sinA + dyy * cosA + cy).rounded())
            if sx >= 0, sx < grid, sy >= 0, sy < grid {
                out.px[y][x] = src.px[sy][sx]
            }
        }
    }
    return out
}

// Scheme 1: User's idea! Slow lazy 360-degree vertical-plane spin (8 angles) + gentle bob + occasional blink
let s1: [Canvas] = [
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 0,   dy:  0),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 45,  dy: -1),
    transform(drawCompactRobot(blink: true,  mouth: true), angleDeg: 90,  dy: -1),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 135, dy:  0),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 180, dy:  1),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 225, dy:  1),
    transform(drawCompactRobot(blink: true,  mouth: true), angleDeg: 270, dy:  0),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 315, dy: -1),
]

// Scheme 2: Crisp 90-degree slow tumble (zero pixel jaggies!) + gentle up/down float + blink on sides
let s2: [Canvas] = [
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 0,   dy:  1),
    transform(drawCompactRobot(blink: true,  mouth: true), angleDeg: 0,   dy: -1),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 90,  dy: -1),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 90,  dy:  1),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 180, dy:  1),
    transform(drawCompactRobot(blink: true,  mouth: true), angleDeg: 180, dy: -1),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 270, dy: -1),
    transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 270, dy:  1),
]

// Scheme 3: Dazed gentle tilt sway (-15° / 0° / +15°) + up/down float + blink + floating dots
func addDots(_ c: Canvas, count: Int) -> Canvas {
    var out = c
    if count >= 1 { out.rect(18, 1, 19, 2, colAmber) }
    if count >= 2 { out.rect(21, 0, 22, 1, colCream) }
    return out
}
let s3: [Canvas] = [
    addDots(transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 0,   dy:  1), count: 0),
    addDots(transform(drawCompactRobot(blink: false, mouth: true), angleDeg: -15, dy:  0), count: 1),
    addDots(transform(drawCompactRobot(blink: true,  mouth: true), angleDeg: -15, dy: -1), count: 2),
    addDots(transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 0,   dy: -1), count: 2),
    addDots(transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 15,  dy:  0), count: 1),
    addDots(transform(drawCompactRobot(blink: true,  mouth: true), angleDeg: 15,  dy:  1), count: 0),
    addDots(transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 0,   dy:  1), count: 1),
    addDots(transform(drawCompactRobot(blink: false, mouth: true), angleDeg: 0,   dy:  0), count: 0),
]

// Scheme 4: Full-size upright dazed bob + wandering eyes (up-left -> up-right -> down-right -> blink)
let s4: [Canvas] = [
    transform(drawCompactRobot(blink: false, gazeDX: -1, gazeDY: -1, mouth: true, fullSize: true), angleDeg: 0, dy:  1),
    transform(drawCompactRobot(blink: false, gazeDX: -1, gazeDY: -1, mouth: true, fullSize: true), angleDeg: 0, dy: -1),
    transform(drawCompactRobot(blink: false, gazeDX:  1, gazeDY: -1, mouth: true, fullSize: true), angleDeg: 0, dy: -1),
    transform(drawCompactRobot(blink: false, gazeDX:  1, gazeDY: -1, mouth: true, fullSize: true), angleDeg: 0, dy:  1),
    transform(drawCompactRobot(blink: true,  gazeDX:  0, gazeDY:  0, mouth: true, fullSize: true), angleDeg: 0, dy:  1),
    transform(drawCompactRobot(blink: false, gazeDX:  0, gazeDY:  0, mouth: true, fullSize: true), angleDeg: 0, dy: -1),
    transform(drawCompactRobot(blink: false, gazeDX:  1, gazeDY:  1, mouth: true, fullSize: true), angleDeg: 0, dy: -1),
    transform(drawCompactRobot(blink: false, gazeDX: -1, gazeDY:  1, mouth: true, fullSize: true), angleDeg: 0, dy:  1),
]

// Minimal 5x7 font for clean labels
let font: [Character: [String]] = [
    "1": ["..X..",".XX..","..X..","..X..","..X..","..X..",".XXX."],
    "2": [".XXX.","X...X","....X","...X.","..X..",".X...","XXXXX"],
    "3": ["XXXXX","...X.","..X..","...X.","....X","X...X",".XXX."],
    "4": ["...X.","..XX.",".X.X.","X..X.","XXXXX","...X.","...X."],
    "0": [".XXX.","X...X","X..XX","X.X.X","XX..X","X...X",".XXX."],
    "6": ["..XX.",".X...","X....","XXXX.","X...X","X...X",".XXX."],
    "9": [".XXX.","X...X","X...X",".XXXX","....X","...X.",".XX.."],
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
    "Y": ["X...X","X...X",".X.X.","..X..","..X..","..X..","..X.."],
    "Z": ["XXXXX","....X","...X.","..X..",".X...","X....","XXXXX"],
    "+": [".....","..X..","..X..","XXXXX","..X..","..X..","....."],
    "-": [".....",".....",".....","XXXXX",".....",".....","....."],
    " ": [".....",".....",".....",".....",".....",".....","....."],
]

let rows: [(String, [Canvas])] = [
    ("1 SLOW 360 SPIN + BOB + BLINK", s1),
    ("2 CRISP 90 TUMBLE + BOB + BLINK", s2),
    ("3 DAZED TILT SWAY + BOB + BLINK", s3),
    ("4 FULL-SIZE DAZED GAZE + BOB", s4),
]

let scale = 6 // 24*6 = 144px per zoomed frame
let tile = grid * scale + 16
let pad = 28
let labelH = 26
let rowH = labelH + tile + 12
let W = pad * 2 + 8 * tile + 72
let H = pad * 2 + rows.count * rowH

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

for (rIdx, (title, frames)) in rows.enumerated() {
    let baseY = pad + rIdx * rowH
    drawLabel(title, x: pad, y: baseY, scale: 2, color: colCream)
    let frameY = baseY + labelH
    for (cIdx, frame) in frames.enumerated() {
        let fx = pad + cIdx * tile
        // Subtle dark OLED slot frame
        fillRect(fx, frameY, tile - 8, tile - 8, hex(0x000000))
        for gy in 0..<grid {
            for gx in 0..<grid {
                if let col = frame.px[gy][gx] {
                    fillRect(fx + 4 + gx * scale, frameY + 4 + gy * scale, scale, scale, col)
                }
            }
        }
    }
    // Actual 48x48 Touch Bar 1:1 preview on the far right!
    let ax = pad + 8 * tile + 12
    let ay = frameY + (tile - 8 - 48) / 2
    fillRect(ax - 4, ay - 4, 56, 56, hex(0x000000))
    let sample = frames[1]
    for gy in 0..<grid {
        for gx in 0..<grid {
            if let col = sample.px[gy][gx] {
                fillRect(ax + gx * 2, ay + gy * 2, 2, 2, col)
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
print("Wrote thinking preview to \(outPath)")
