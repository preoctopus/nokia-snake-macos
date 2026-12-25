#!/usr/bin/env swift
import AppKit
import Foundation

// Generates a multi-resolution macOS `.icns` app icon depicting a retro Nokia 3310
// green dot-matrix LCD with a pixel-art snake. Writes standard PNG-bearing OSType
// chunks directly into the ICNS container so it works cleanly without `iconutil`.
let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate-icon.swift <output.icns>\n", stderr)
    exit(1)
}
let outURL = URL(fileURLWithPath: args[1])

/// 16×16 monochrome pixel art rendered inside the icon's backlit green LCD screen.
let snakeArt: [String] = [
    "................",
    ".##############.",
    ".#............#.",
    ".#..########..#.",
    ".#..########..#.",
    ".#........##..#.",
    ".#........##..#.",
    ".#..########..#.",
    ".#..########..#.",
    ".#..##........#.",
    ".#..##....##..#.",
    ".#..####..##..#.",
    ".#..####......#.",
    ".#............#.",
    ".##############.",
    "................"
]

/// Renders a single square PNG representation of the Nokia Snake icon at `pixelSize × pixelSize`.
func renderPNG(pixelSize: Int) -> Data {
    let size = CGSize(width: pixelSize, height: pixelSize)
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

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext

    let rect = CGRect(origin: .zero, size: size)
    let inset = CGFloat(pixelSize) * 0.08
    let cardRect = rect.insetBy(dx: inset, dy: inset)
    let radius = cardRect.width * 0.22

    // Outer Nokia 3310 navy-slate rounded squircle
    let outerPath = CGPath(roundedRect: cardRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 0.22, green: 0.27, blue: 0.37, alpha: 1.0),
            CGColor(red: 0.11, green: 0.14, blue: 0.22, alpha: 1.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: cardRect.minX, y: cardRect.maxY),
        end: CGPoint(x: cardRect.maxX, y: cardRect.minY),
        options: []
    )
    ctx.restoreGState()

    // Inner silver fascia rim
    let fasciaRect = cardRect.insetBy(dx: cardRect.width * 0.08, dy: cardRect.height * 0.08)
    let fasciaRadius = fasciaRect.width * 0.17
    let fasciaPath = CGPath(roundedRect: fasciaRect, cornerWidth: fasciaRadius, cornerHeight: fasciaRadius, transform: nil)
    ctx.setFillColor(CGColor(red: 0.74, green: 0.78, blue: 0.83, alpha: 1.0))
    ctx.addPath(fasciaPath)
    ctx.fillPath()

    // Inner backlit Nokia 3310 green LCD screen
    let lcdRect = fasciaRect.insetBy(dx: fasciaRect.width * 0.09, dy: fasciaRect.height * 0.09)
    let lcdRadius = lcdRect.width * 0.10
    let lcdPath = CGPath(roundedRect: lcdRect, cornerWidth: lcdRadius, cornerHeight: lcdRadius, transform: nil)
    ctx.saveGState()
    ctx.addPath(lcdPath)
    ctx.clip()

    let lcdGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(red: 0.62, green: 0.80, blue: 0.19, alpha: 1.0),
            CGColor(red: 0.49, green: 0.67, blue: 0.13, alpha: 1.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(
        lcdGrad,
        start: CGPoint(x: lcdRect.minX, y: lcdRect.maxY),
        end: CGPoint(x: lcdRect.maxX, y: lcdRect.minY),
        options: []
    )

    let gridN = 16
    let pad = lcdRect.width * 0.06
    let pitch = (lcdRect.width - pad * 2) / CGFloat(gridN)
    let gap = max(0.5, pitch * 0.12)
    let dot = pitch - gap
    let shadowOff = pitch * 0.15

    for (rowIdx, row) in snakeArt.enumerated() {
        for (colIdx, ch) in row.enumerated() {
            let x = lcdRect.minX + pad + CGFloat(colIdx) * pitch
            let y = lcdRect.maxY - pad - CGFloat(rowIdx + 1) * pitch
            let cell = CGRect(x: x, y: y, width: dot, height: dot)
            if ch == "#" {
                ctx.setFillColor(CGColor(red: 0.12, green: 0.20, blue: 0.06, alpha: 0.24))
                ctx.fill(cell.offsetBy(dx: shadowOff, dy: -shadowOff))
                ctx.setFillColor(CGColor(red: 0.08, green: 0.13, blue: 0.04, alpha: 1.0))
                ctx.fill(cell)
            } else {
                ctx.setFillColor(CGColor(red: 0.12, green: 0.20, blue: 0.06, alpha: 0.08))
                ctx.fill(cell)
            }
        }
    }
    ctx.restoreGState()

    ctx.setStrokeColor(CGColor(red: 0.06, green: 0.08, blue: 0.12, alpha: 0.85))
    ctx.setLineWidth(max(1.0, CGFloat(pixelSize) * 0.012))
    ctx.addPath(lcdPath)
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

// Standard macOS ICNS PNG-bearing OSType chunks
let icnsEntries: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("ic11", 32),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

var body = Data()
var cache: [Int: Data] = [:]

for (tag, px) in icnsEntries {
    let png = cache[px] ?? {
        let d = renderPNG(pixelSize: px)
        cache[px] = d
        return d
    }()
    body.append(contentsOf: tag.utf8)
    var chunkLen = UInt32(png.count + 8).bigEndian
    withUnsafeBytes(of: &chunkLen) { body.append(contentsOf: $0) }
    body.append(png)
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
var totalLen = UInt32(body.count + 8).bigEndian
withUnsafeBytes(of: &totalLen) { icns.append(contentsOf: $0) }
icns.append(body)

try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icns.write(to: outURL)
