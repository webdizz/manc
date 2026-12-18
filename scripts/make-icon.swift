#!/usr/bin/env swift
// Draws the manc app icon (a live CPU matrix whose busy cores hint at an "M") and writes Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift   (only needed when the design changes)
import AppKit

/// Load of each core, 0...9. Cores on the M are busier (6 and up); the rest idle unevenly.
let loads = [
    [8, 2, 1, 5, 9],
    [6, 7, 2, 8, 6],
    [9, 1, 7, 1, 8],
    [7, 1, 3, 2, 6],
    [9, 3, 0, 1, 7],
]

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// Icon geometry in pixels: plate inset and size, then matrix cell and gap.
struct Metrics {
    let inset, plate, cell, gap: CGFloat
    let isSmall: Bool

    init(pixels: Int) {
        // The smallest sizes sit on whole pixels and dim the idle cores, so the M stays readable.
        switch pixels {
        case 16: (inset, plate, cell, gap, isSmall) = (1, 14, 2, 0, true)
        case 32: (inset, plate, cell, gap, isSmall) = (3, 25, 3, 1, true)
        default:
            let s = CGFloat(pixels) / 1024
            (inset, plate, cell, gap, isSmall) = (100 * s, 824 * s, 108 * s, 20 * s, false)
        }
    }
}

func png(pixels: Int) -> Data {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let m = Metrics(pixels: pixels)
    // Top-left origin, so row 0 is the top of the M.
    ctx.translateBy(x: 0, y: CGFloat(pixels))
    ctx.scaleBy(x: 1, y: -1)

    let plate = CGRect(x: m.inset, y: m.inset, width: m.plate, height: m.plate)
    let radius = m.plate * 186 / 824
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: plate, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()
    let gradient = CGGradient(
        colorsSpace: space, colors: [color(0x1D2A2B), color(0x0A1011)] as CFArray, locations: nil)!
    ctx.drawLinearGradient(
        gradient, start: CGPoint(x: 0, y: plate.minY), end: CGPoint(x: 0, y: plate.maxY), options: [])
    ctx.restoreGState()

    let origin = m.inset + (m.plate - 5 * m.cell - 4 * m.gap) / 2
    let corner = m.isSmall ? 0 : m.cell * 16 / 108
    for (y, row) in loads.enumerated() {
        for (x, load) in row.enumerated() {
            var alpha = 0.1 + 0.9 * CGFloat(load) / 9
            if m.isSmall, load < 6 { alpha *= 0.4 }
            ctx.setFillColor(color(0x5CF2A0, alpha))
            let rect = CGRect(
                x: origin + CGFloat(x) * (m.cell + m.gap), y: origin + CGFloat(y) * (m.cell + m.gap),
                width: m.cell, height: m.cell)
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil))
            ctx.fillPath()
        }
    }
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let files = FileManager.default
let temp = files.temporaryDirectory.appendingPathComponent("manc-\(UUID().uuidString)")
let iconset = temp.appendingPathComponent("AppIcon.iconset")
try files.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? files.removeItem(at: temp) }

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try png(pixels: points * scale).write(to: iconset.appendingPathComponent(name))
    }
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = [
    "-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path,
]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print("wrote Resources/AppIcon.icns")
