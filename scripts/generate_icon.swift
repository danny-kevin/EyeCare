import AppKit
import CoreGraphics
import Foundation

// Generates a crisp macOS .iconset and converts it to AppIcon.icns using iconutil.
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "dist/AppIcon.icns"

let fileManager = FileManager.default
let tempDir = fileManager.temporaryDirectory.appendingPathComponent("EyeCareIcon-\(UUID().uuidString)")
let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset")
try fileManager.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

func renderIcon(size: Int) -> NSImage {
    let cgSize = CGSize(width: size, height: size)
    let image = NSImage(size: cgSize)
    image.lockFocus()

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    let s = CGFloat(size)
    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225

    // Clip to macOS squircle-like rounded rect
    let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()

    // Warm sunset / eye-comfort gradient background (deep twilight blue -> warm amber)
    let colors = [
        NSColor(calibratedRed: 0.11, green: 0.14, blue: 0.28, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.45, green: 0.25, blue: 0.28, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.96, green: 0.62, blue: 0.22, alpha: 1.0).cgColor
    ] as CFArray
    let locations: [CGFloat] = [0.0, 0.52, 1.0]
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.minX, y: rect.maxY),
            end: CGPoint(x: rect.maxX, y: rect.minY),
            options: []
        )
    }

    // Subtle radial glow behind eye
    let glowColors = [
        NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.65, alpha: 0.35).cgColor,
        NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.65, alpha: 0.0).cgColor
    ] as CFArray
    if let radial = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        let center = CGPoint(x: s * 0.5, y: s * 0.5)
        ctx.drawRadialGradient(
            radial,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: rect.width * 0.48,
            options: []
        )
    }

    // Draw stylized almond eye shape
    let center = CGPoint(x: s * 0.5, y: s * 0.5)
    let eyeW = rect.width * 0.66
    let eyeH = rect.height * 0.42

    let eyePath = CGMutablePath()
    let leftPt = CGPoint(x: center.x - eyeW / 2, y: center.y)
    let rightPt = CGPoint(x: center.x + eyeW / 2, y: center.y)
    eyePath.move(to: leftPt)
    eyePath.addQuadCurve(to: rightPt, control: CGPoint(x: center.x, y: center.y + eyeH))
    eyePath.addQuadCurve(to: leftPt, control: CGPoint(x: center.x, y: center.y - eyeH))
    eyePath.closeSubpath()

    ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.97, blue: 0.90, alpha: 0.95).cgColor)
    ctx.addPath(eyePath)
    ctx.fillPath()

    // Iris circle
    let irisRadius = rect.width * 0.145
    let irisRect = CGRect(
        x: center.x - irisRadius,
        y: center.y - irisRadius,
        width: irisRadius * 2,
        height: irisRadius * 2
    )
    ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.52, blue: 0.16, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: irisRect)

    // Pupil circle
    let pupilRadius = rect.width * 0.068
    let pupilRect = CGRect(
        x: center.x - pupilRadius,
        y: center.y - pupilRadius,
        width: pupilRadius * 2,
        height: pupilRadius * 2
    )
    ctx.setFillColor(NSColor(calibratedRed: 0.12, green: 0.14, blue: 0.24, alpha: 1.0).cgColor)
    ctx.fillEllipse(in: pupilRect)

    // Catchlight highlight
    let hlRadius = rect.width * 0.028
    let hlRect = CGRect(
        x: center.x + irisRadius * 0.25 - hlRadius,
        y: center.y + irisRadius * 0.25 - hlRadius,
        width: hlRadius * 2,
        height: hlRadius * 2
    )
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.95).cgColor)
    ctx.fillEllipse(in: hlRect)

    // Subtle inner rim highlight
    ctx.restoreGState()
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.22).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.addPath(path)
    ctx.strokePath()

    image.unlockFocus()
    return image
}

func savePNG(_ image: NSImage, to url: URL, pixelSize: Int) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "IconGen", code: 1)
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(
        in: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize),
        from: .zero,
        operation: .copy,
        fraction: 1.0
    )
    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 2)
    }
    try data.write(to: url)
}

let sizes: [(name: String, px: Int)] = [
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

for item in sizes {
    let img = renderIcon(size: item.px)
    try savePNG(img, to: iconsetDir.appendingPathComponent(item.name), pixelSize: item.px)
}

let outputURL = URL(fileURLWithPath: outputPath)
try fileManager.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetDir.path, "-o", outputURL.path]
try process.run()
process.waitUntilExit()

try? fileManager.removeItem(at: tempDir)

if process.terminationStatus != 0 {
    fputs("iconutil failed with status \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}

print("Generated icon: \(outputURL.path)")
