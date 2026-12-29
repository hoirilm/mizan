#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output-icns-path> [preview-png-path]\n", stderr)
    exit(1)
}

let icnsPath = CommandLine.arguments[1]
let previewPath = CommandLine.arguments.count >= 3 ? CommandLine.arguments[2] : nil

/// Renders Mizan's official macOS squircle icon (Konsep 3: Monogram "M" Simetris)
/// on a clean transparent background at the exact requested pixel resolution.
func renderIcon(pixelSize: Int) -> Data {
    let size = CGFloat(pixelSize)
    let scale = size / 1024.0

    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: pixelSize, height: pixelSize)

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    cg.interpolationQuality = .high
    cg.setShouldAntialias(true)
    cg.setAllowsAntialiasing(true)

    // Transparent outer canvas for native macOS squircle icon shape
    cg.clear(CGRect(x: 0, y: 0, width: size, height: size))
    cg.scaleBy(x: scale, y: scale)

    let inset: CGFloat = 100
    let cardRect = CGRect(x: inset, y: inset, width: 1024 - inset * 2, height: 1024 - inset * 2)
    let cornerRadius: CGFloat = 186
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cornerRadius, yRadius: cornerRadius)

    let topColor = NSColor(calibratedRed: 0.06, green: 0.25, blue: 0.30, alpha: 1.0)
    let bottomColor = NSColor(calibratedRed: 0.05, green: 0.09, blue: 0.16, alpha: 1.0)

    // Subtle elevation shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -18 * scale),
        blur: 32 * scale,
        color: NSColor.black.withAlphaComponent(0.38).cgColor
    )
    bottomColor.setFill()
    cardPath.fill()
    cg.restoreGState()

    // Clip to squircle body
    cg.saveGState()
    cardPath.addClip()

    // Rich deep teal-to-midnight gradient
    let bgGrad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [topColor.cgColor, bottomColor.cgColor] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: 512, y: cardRect.maxY),
        end: CGPoint(x: 512, y: cardRect.minY),
        options: []
    )

    // Ambient teal radial glow (startRadius: 0 so there's never a center cutout)
    let glowColor = NSColor(calibratedRed: 0.18, green: 0.72, blue: 0.68, alpha: 0.30)
    let glow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [glowColor.cgColor, glowColor.withAlphaComponent(0).cgColor] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawRadialGradient(
        glow,
        startCenter: CGPoint(x: 512, y: 540),
        startRadius: 0,
        endCenter: CGPoint(x: 512, y: 540),
        endRadius: 420,
        options: [.drawsBeforeStartLocation]
    )

    // Soft top glass sheen
    let sheenGrad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [NSColor.white.withAlphaComponent(0.11).cgColor, NSColor.white.withAlphaComponent(0).cgColor] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawLinearGradient(
        sheenGrad,
        start: CGPoint(x: 512, y: cardRect.maxY),
        end: CGPoint(x: 512, y: cardRect.midY + 60),
        options: []
    )

    let cx: CGFloat = 512

    // Symmetrical geometric "M" with rounded strokes
    let mPath = NSBezierPath()
    mPath.lineWidth = 64
    mPath.lineCapStyle = .round
    mPath.lineJoinStyle = .round
    mPath.move(to: CGPoint(x: cx - 210, y: 318))
    mPath.line(to: CGPoint(x: cx - 210, y: 635))
    mPath.line(to: CGPoint(x: cx, y: 425))
    mPath.line(to: CGPoint(x: cx + 210, y: 635))
    mPath.line(to: CGPoint(x: cx + 210, y: 318))

    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -14 * scale),
        blur: 26 * scale,
        color: NSColor.black.withAlphaComponent(0.34).cgColor
    )
    NSColor(calibratedRed: 0.96, green: 0.98, blue: 1.0, alpha: 1.0).setStroke()
    mPath.stroke()
    cg.restoreGState()

    // Warm golden balance orb centered in the upper valley of the M
    let dotCenter = CGPoint(x: cx, y: 640)
    let dotGlow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            NSColor(calibratedRed: 0.99, green: 0.78, blue: 0.20, alpha: 0.55).cgColor,
            NSColor(calibratedRed: 0.99, green: 0.78, blue: 0.20, alpha: 0.0).cgColor
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawRadialGradient(
        dotGlow,
        startCenter: dotCenter,
        startRadius: 0,
        endCenter: dotCenter,
        endRadius: 112,
        options: [.drawsBeforeStartLocation]
    )

    let dotRect = CGRect(x: dotCenter.x - 45, y: dotCenter.y - 45, width: 90, height: 90)
    let dotPath = NSBezierPath(ovalIn: dotRect)
    cg.saveGState()
    dotPath.addClip()
    let goldGrad = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.44, alpha: 1.0).cgColor,
            NSColor(calibratedRed: 0.95, green: 0.64, blue: 0.08, alpha: 1.0).cgColor
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawLinearGradient(
        goldGrad,
        start: CGPoint(x: dotRect.minX, y: dotRect.maxY),
        end: CGPoint(x: dotRect.maxX, y: dotRect.minY),
        options: []
    )
    cg.restoreGState()

    // Subtle horizontal balance line beneath the M
    let underline = NSBezierPath()
    underline.lineWidth = 14
    underline.lineCapStyle = .round
    underline.move(to: CGPoint(x: cx - 120, y: 245))
    underline.line(to: CGPoint(x: cx + 120, y: 245))
    NSColor.white.withAlphaComponent(0.28).setStroke()
    underline.stroke()

    // Crisp inner rim highlight
    NSColor.white.withAlphaComponent(0.16).setStroke()
    cardPath.lineWidth = 8
    cardPath.stroke()

    cg.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])!
}

func appendUInt32BE(_ data: inout Data, _ value: UInt32) {
    var big = value.bigEndian
    withUnsafeBytes(of: &big) { data.append(contentsOf: $0) }
}

var rendered: [Int: Data] = [:]
for px in [16, 32, 64, 128, 256, 512, 1024] {
    rendered[px] = renderIcon(pixelSize: px)
}

if let previewPath, let png1024 = rendered[1024] {
    try png1024.write(to: URL(fileURLWithPath: previewPath))
}

let chunks: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("ic11", 32),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024),
]

var body = Data()
for (ostype, px) in chunks {
    guard let png = rendered[px] else { continue }
    body.append(contentsOf: ostype.utf8)
    appendUInt32BE(&body, UInt32(8 + png.count))
    body.append(png)
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
appendUInt32BE(&icns, UInt32(8 + body.count))
icns.append(body)

let outputURL = URL(fileURLWithPath: icnsPath)
try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icns.write(to: outputURL)
print("Generated Mizan \(icnsPath) (\(icns.count) bytes)")
