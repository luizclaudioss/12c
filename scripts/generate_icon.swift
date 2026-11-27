#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Uso: generate_icon.swift <caminho-saida.icns> [caminho-logo.png]\n", stderr)
    exit(1)
}

let outputICNSPath = CommandLine.arguments[1]
let defaultLogoURL = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("Sources/HP12C/Resources/hp12c_logo.png")
let logoPath = CommandLine.arguments.count >= 3 ? CommandLine.arguments[2] : defaultLogoURL.path

guard let logoNSImage = NSImage(contentsOfFile: logoPath),
      let logoCGImage = logoNSImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("Falha ao carregar imagem de logo: \(logoPath)\n", stderr)
    exit(1)
}

let fm = FileManager.default
let tempDir = fm.temporaryDirectory.appendingPathComponent("hp12c_icon_\(UUID().uuidString)")
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset")

try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tempDir) }

func color(_ hex: UInt32, alpha: CGFloat = 1.0) -> NSColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
}

extension NSBezierPath {
    var cgPathCompatible: CGPath {
        let path = CGMutablePath()
        var points = [NSPoint](repeating: .zero, count: 3)
        for i in 0..<elementCount {
            let type = element(at: i, associatedPoints: &points)
            switch type {
            case .moveTo:
                path.move(to: points[0])
            case .lineTo:
                path.addLine(to: points[0])
            case .curveTo, .cubicCurveTo:
                path.addCurve(to: points[2], control1: points[0], control2: points[1])
            case .quadraticCurveTo:
                path.addQuadCurve(to: points[1], control: points[0])
            case .closePath:
                path.closeSubpath()
            @unknown default:
                break
            }
        }
        return path
    }
}

func renderIcon(size px: Int) -> CGImage {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(
        data: nil,
        width: px,
        height: px,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        fatalError("Failed to create CGContext")
    }

    let s = CGFloat(px) / 1024.0
    ctx.scaleBy(x: s, y: s)

    let bodyRect = CGRect(x: 100, y: 100, width: 824, height: 824)
    let cornerRadius: CGFloat = 185
    let bodyPath = NSBezierPath(roundedRect: bodyRect, xRadius: cornerRadius, yRadius: cornerRadius).cgPathCompatible

    // Drop shadow behind squircle body
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: NSColor.black.withAlphaComponent(0.55).cgColor)
    ctx.addPath(bodyPath)
    ctx.setFillColor(color(0x141414).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle and draw logo centered on dark #141414 background
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()

    ctx.setFillColor(color(0x141414).cgColor)
    ctx.fill(bodyRect)

    ctx.interpolationQuality = .high
    ctx.draw(logoCGImage, in: bodyRect)
    ctx.restoreGState()

    // Subtle gold rim highlight
    ctx.addPath(bodyPath)
    ctx.setStrokeColor(color(0xD9A740, alpha: 0.35).cgColor)
    ctx.setLineWidth(5)
    ctx.strokePath()

    guard let cgImage = ctx.makeImage() else {
        fatalError("Failed to create CGImage")
    }
    return cgImage
}

let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in sizes {
    let cgImg = renderIcon(size: px)
    let rep = NSBitmapImageRep(cgImage: cgImg)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG for \(filename)")
    }
    try pngData.write(to: iconsetDir.appendingPathComponent(filename))
}

let outURL = URL(fileURLWithPath: outputICNSPath)
try fm.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
if fm.fileExists(atPath: outURL.path) {
    try fm.removeItem(at: outURL)
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", outURL.path]
try process.run()
process.waitUntilExit()

if process.terminationStatus != 0 {
    fputs("iconutil falhou com status \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}
