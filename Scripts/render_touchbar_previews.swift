#!/usr/bin/env swift
// Renders full Touch Bar mockups (2008x60 px, MacBookPro17,1) in several unified pixel-art UI styles,
// using real robot frames + hand-drawn pixel icons + a 5x7 pixel font. Pure code, no AI images.
//
// Usage: swift render_touchbar_previews.swift <robot_frames_dir> <output_dir>
import AppKit
import Foundation

let barW = 2008, barH = 60

// MARK: - RGBA buffer

struct RGB { var r: UInt8, g: UInt8, b: UInt8 }
func hex(_ v: UInt32) -> RGB { RGB(r: UInt8(v >> 16 & 0xFF), g: UInt8(v >> 8 & 0xFF), b: UInt8(v & 0xFF)) }

final class Buffer {
    let w: Int, h: Int
    var data: [UInt8]
    init(_ w: Int, _ h: Int, fill: RGB) {
        self.w = w; self.h = h
        data = [UInt8](repeating: 255, count: w * h * 4)
        for i in 0..<(w * h) { data[i * 4] = fill.r; data[i * 4 + 1] = fill.g; data[i * 4 + 2] = fill.b }
    }
    func set(_ x: Int, _ y: Int, _ c: RGB) {
        guard x >= 0, x < w, y >= 0, y < h else { return }
        let o = (y * w + x) * 4
        data[o] = c.r; data[o + 1] = c.g; data[o + 2] = c.b; data[o + 3] = 255
    }
    func get(_ x: Int, _ y: Int) -> RGB {
        let o = (y * w + x) * 4
        return RGB(r: data[o], g: data[o + 1], b: data[o + 2])
    }
    func rect(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int, _ c: RGB) {
        guard rw > 0, rh > 0 else { return }
        for yy in y..<(y + rh) { for xx in x..<(x + rw) { set(xx, yy, c) } }
    }
    /// Pixel-style rounded rect: corners notched by `notch` px in a stepped way.
    func pixelCapsule(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int, _ c: RGB, step: Int = 2) {
        rect(x + step * 2, y, rw - step * 4, rh, c)
        rect(x + step, y + step, rw - step * 2, rh - step * 2, c)
        rect(x, y + step * 2, rw, rh - step * 4, c)
    }
    func save(_ path: String) {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: w * 4, bitsPerPixel: 32)!
        memcpy(rep.bitmapData!, data, data.count)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}

// MARK: - Pixel font (5x7)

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
    ">": [".X...", "..X..", "...X.", "....X", "...X.", "..X..", ".X..."],
    "_": [".....", ".....", ".....", ".....", ".....", ".....", "XXXXX"],
    "-": [".....", ".....", ".....", "XXXXX", ".....", ".....", "....."],
    " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
]

func textWidth(_ s: String, scale: Int) -> Int { max(0, s.count * 6 - 1) * scale }

func drawText(_ b: Buffer, _ s: String, x: Int, y: Int, scale: Int, color: RGB) {
    var cx = x
    for ch in s {
        if let g = font[ch] {
            for (gy, row) in g.enumerated() {
                for (gx, p) in row.enumerated() where p == "X" {
                    b.rect(cx + gx * scale, y + gy * scale, scale, scale, color)
                }
            }
        }
        cx += 6 * scale
    }
}

// MARK: - Pixel icons (11x11)

let icons: [String: [String]] = [
    "moon": ["...XXXX....", ".XXXX......", ".XXX.......", "XXX........", "XXX........", "XXX........",
             "XXX........", "XXXX.....X.", ".XXXX..XXX.", "..XXXXXXX..", "....XXXX..."],
    "bolt": ["......XXX..", ".....XXX...", "....XXX....", "...XXX.....", "..XXXXXXX..", ".....XXX...",
             "....XXX....", "...XXX.....", "..XXX......", "..XX.......", "..X........"],
    "lock": ["...XXXXX...", "..XX...XX..", "..X.....X..", "..X.....X..", "XXXXXXXXXXX", "XXXXXXXXXXX",
             "XXXXX.XXXXX", "XXXXX.XXXXX", "XXXXXXXXXXX", "XXXXXXXXXXX", "..........."],
    "hourglass": ["XXXXXXXXXXX", ".X.......X.", ".XX.....XX.", "..XX...XX..", "...XX.XX...", "....XXX....",
                  "...XX.XX...", "..XX.X.XX..", ".XX.XXX.XX.", ".X.XXXXX.X.", "XXXXXXXXXXX"],
    "sunLow": [".....X.....", "...........", "..X.....X..", "....XXX....", "...XXXXX...", "X..XXXXX..X",
               "...XXXXX...", "....XXX....", "..X.....X..", "...........", ".....X....."],
    "sunHigh": [".....X.....", ".X...X...X.", "..X.....X..", "....XXX....", "...XXXXX...", "XX.XXXXX.XX",
                "...XXXXX...", "....XXX....", "..X.....X..", ".X...X...X.", ".....X....."],
    "volLow": [".....X.....", "....XX.....", "...XXX.....", "XXXXXX.....", "XXXXXX..X..", "XXXXXX..X..",
               "XXXXXX..X..", "XXXXXX.....", "...XXX.....", "....XX.....", ".....X....."],
    "volHigh": [".....X.....", "....XX..X..", "...XXX...X.", "XXXXXX.X..X", "XXXXXX..X.X", "XXXXXX..X.X",
                "XXXXXX..X.X", "XXXXXX.X..X", "...XXX...X.", "....XX..X..", ".....X....."],
    "battery": ["...........", "...........", "XXXXXXXXX..", "X.......XX.", "X.XX.XX..X.", "X.XX.XX..X.",
                "X.......XX.", "XXXXXXXXX..", "...........", "...........", "..........."],
]

func iconSize(scale: Int) -> Int { 11 * scale }

func drawIcon(_ b: Buffer, _ name: String, x: Int, y: Int, scale: Int, color: RGB) {
    guard let g = icons[name] else { return }
    for (gy, row) in g.enumerated() {
        for (gx, p) in row.enumerated() where p == "X" {
            b.rect(x + gx * scale, y + gy * scale, scale, scale, color)
        }
    }
}

// MARK: - Robot frames

struct Sprite { let w: Int, h: Int; let px: [UInt8] }
func loadSprite(_ path: String) -> Sprite {
    let img = NSImage(contentsOfFile: path)!
    let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
    let w = rep.pixelsWide, h = rep.pixelsHigh
    var px = [UInt8](repeating: 0, count: w * h * 4)
    for y in 0..<h { for x in 0..<w {
        let c = rep.colorAt(x: x, y: y)!.usingColorSpace(.deviceRGB)!
        let o = (y * w + x) * 4
        px[o] = UInt8(c.redComponent * 255); px[o + 1] = UInt8(c.greenComponent * 255)
        px[o + 2] = UInt8(c.blueComponent * 255); px[o + 3] = UInt8(c.alphaComponent * 255)
    }}
    return Sprite(w: w, h: h, px: px)
}
func drawSprite(_ b: Buffer, _ s: Sprite, x: Int, y: Int) {
    for yy in 0..<s.h { for xx in 0..<s.w {
        let o = (yy * s.w + xx) * 4
        if s.px[o + 3] > 128 { b.set(x + xx, y + yy, RGB(r: s.px[o], g: s.px[o + 1], b: s.px[o + 2])) }
    }}
}

// MARK: - Styles

struct Style {
    let id: String
    let title: String
    var text = hex(0xF5F2EB)
    var icon = hex(0xF5F2EB)
    var muted = hex(0x8A857E)
    var accent = hex(0xFFBA42)
    var capsule: RGB? = nil        // pixel capsule behind every control
    var activeFill: RGB? = nil     // filled pill for the active status button
    var activeText = hex(0x1A1412)
    var prompt = false             // "> TEXT_" terminal style
    var dividers = false           // dotted pixel dividers between groups
    var ground = false             // pixel floor line across the center stage
    var textScale = 3
    var iconScale = 2
}

let styles: [Style] = [
    Style(id: "A", title: "A MINIMAL CREAM"),
    Style(id: "B", title: "B PIXEL CAPSULES", capsule: hex(0x2A2522)),
    Style(id: "C", title: "C AMBER TERMINAL", text: hex(0xFFBA42), icon: hex(0xFFBA42), muted: hex(0x8C6420),
          accent: hex(0xFFD27A), prompt: true),
    Style(id: "D", title: "D CLAUDE ORANGE ACCENT", capsule: hex(0x1E1B19), activeFill: hex(0xDC7856), dividers: true),
    Style(id: "E", title: "E GROUND STAGE", icon: hex(0x8A857E), ground: true),
]

// MARK: - Bar rendering

enum Scene { case idle, working }

func renderBar(_ st: Style, _ scene: Scene, robotIdle: Sprite, robotWork: Sprite) -> Buffer {
    let b = Buffer(barW, barH, fill: hex(0x000000))
    let cy = barH / 2
    let ts = st.textScale, isc = st.iconScale
    let textH = 7 * ts, iconH = iconSize(scale: isc)

    // Slots: left status (16..244), timer (252..340), right 4 x 72px ending at 1992
    let statusX = 16, statusW = 228
    let timerX = 252, timerW = 88
    let rightXs = [1704, 1776, 1848, 1920], rightW = 68

    if let cap = st.capsule {
        let statusFill = (scene == .working ? st.activeFill : nil) ?? cap
        b.pixelCapsule(statusX, 6, statusW, 48, statusFill)
        b.pixelCapsule(timerX, 6, timerW, 48, cap)
        for x in rightXs { b.pixelCapsule(x, 6, rightW, 48, cap) }
    }

    // Left status button
    let isActive = scene == .working
    var statusText = isActive ? "GUARD 59:42" : "IDLE"
    if st.prompt { statusText = isActive ? ">59:42" : ">IDLE" }
    let statusIcon = isActive ? "bolt" : "moon"
    let onFill = isActive && st.activeFill != nil
    let statusIconColor = onFill ? st.activeText : (isActive ? st.accent : st.muted)
    let statusTextColor = onFill ? st.activeText : (isActive ? st.text : st.muted)
    let contentW = iconH + 10 + textWidth(statusText, scale: ts)
    var sx = statusX + (statusW - contentW) / 2
    drawIcon(b, statusIcon, x: sx, y: cy - iconH / 2, scale: isc, color: statusIconColor)
    sx += iconH + 10
    drawText(b, statusText, x: sx, y: cy - textH / 2, scale: ts, color: statusTextColor)

    // Timer group
    drawIcon(b, "hourglass", x: timerX + (timerW - iconH) / 2, y: cy - iconH / 2, scale: isc, color: st.icon)

    if st.dividers {
        for x in [348, 1692] { var y = 10; while y < 50 { b.rect(x, y, 2, 2, st.muted); y += 6 } }
    }

    // Center stage: robot + status word
    let robot = scene == .working ? robotWork : robotIdle
    var word = scene == .working ? "THINKING..." : ""
    if st.prompt && scene == .working { word = "> THINKING_" }
    let wordW = word.isEmpty ? 0 : textWidth(word, scale: ts) + 14
    if st.ground {
        // Floor line with gaps, robot standing on it, a snack lying ahead (Phase 2 hint)
        var x = 380
        while x < 1660 { b.rect(x, 56, 10, 2, hex(0x3A3532)); x += 16 }
        let rx = scene == .working ? 820 : 960
        drawSprite(b, robot, x: rx, y: 8)
        if !word.isEmpty { drawText(b, word, x: rx + 62, y: cy - textH / 2 - 4, scale: ts, color: st.text) }
        drawIcon(b, "battery", x: 1380, y: 56 - 2 * 8, scale: 2, color: st.accent)
    } else {
        let total = 48 + wordW
        let rx = barW / 2 - total / 2
        drawSprite(b, robot, x: rx, y: 6)
        if !word.isEmpty { drawText(b, word, x: rx + 48 + 14, y: cy - textH / 2, scale: ts, color: st.text) }
    }

    // Right controls
    let rightIcons = ["sunLow", "sunHigh", "volLow", "volHigh"]
    for (i, name) in rightIcons.enumerated() {
        drawIcon(b, name, x: rightXs[i] + (rightW - iconH) / 2, y: cy - iconH / 2, scale: isc, color: st.icon)
    }
    return b
}

func blit(_ dst: Buffer, _ src: Buffer, x: Int, y: Int, scale: Int = 1, srcX: Int = 0, srcW: Int? = nil) {
    let w = srcW ?? src.w
    for sy in 0..<src.h { for sxx in 0..<w {
        let c = src.get(srcX + sxx, sy)
        dst.rect(x + sxx * scale, y + sy * scale, scale, scale, c)
    }}
}

// MARK: - Main

let args = CommandLine.arguments
guard args.count >= 3 else { fputs("usage: <frames_dir> <out_dir>\n", stderr); exit(1) }
let framesDir = args[1], outDir = args[2]
try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
let robotIdle = loadSprite(framesDir + "/idle_1.png")
let robotWork = loadSprite(framesDir + "/working_0.png")

for st in styles {
    let pad = 40
    let W = barW + pad * 2
    let H = 40 + 30 + (barH + 16) * 2 + 40 + 30 + (barH * 2 + 12) * 2 + 30
    let canvas = Buffer(W, H, fill: hex(0x141414))
    var y = 24
    drawText(canvas, st.title, x: pad, y: y, scale: 3, color: hex(0xF5F2EB))
    y += 40
    drawText(canvas, "ACTUAL SIZE", x: pad, y: y, scale: 2, color: hex(0x6E6A64))
    y += 22
    for scene in [Scene.idle, .working] {
        let bar = renderBar(st, scene, robotIdle: robotIdle, robotWork: robotWork)
        canvas.rect(pad - 4, y - 4, barW + 8, barH + 8, hex(0x2C2C2E))
        blit(canvas, bar, x: pad, y: y)
        y += barH + 16
    }
    y += 16
    drawText(canvas, "2X ZOOM", x: pad, y: y, scale: 2, color: hex(0x6E6A64))
    y += 22
    let work = renderBar(st, .working, robotIdle: robotIdle, robotWork: robotWork)
    let half = barW / 2
    canvas.rect(pad - 4, y - 4, barW + 8, barH * 2 + 8, hex(0x2C2C2E))
    blit(canvas, work, x: pad, y: y, scale: 2, srcX: 0, srcW: half)
    y += barH * 2 + 12
    canvas.rect(pad - 4, y - 4, barW + 8, barH * 2 + 8, hex(0x2C2C2E))
    blit(canvas, work, x: pad, y: y, scale: 2, srcX: half, srcW: half)
    canvas.save("\(outDir)/touchbar_style_\(st.id).png")
    print("wrote style \(st.id)")
}
