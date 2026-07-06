import AppKit
import Foundation

if CommandLine.arguments.count < 2 {
    fputs("Usage: generate_icon.swift <output-png-path>\n", stderr)
    exit(1)
}

let outputPath = CommandLine.arguments[1]
let width = 1024
let height = 1024

guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: width,
    pixelsHigh: height,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fputs("Failed to allocate bitmap\n", stderr)
    exit(1)
}

guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
    fputs("Failed to create graphics context\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context

let rect = NSRect(x: 0, y: 0, width: width, height: height)

let bgGradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.92, green: 0.94, blue: 0.98, alpha: 1.0),
    NSColor(calibratedRed: 0.82, green: 0.86, blue: 0.94, alpha: 1.0),
])!
bgGradient.draw(in: rect, angle: -18)

let ambientA = NSBezierPath(ovalIn: NSRect(x: -120, y: 500, width: 600, height: 600))
NSColor.white.withAlphaComponent(0.30).setFill()
ambientA.fill()

let ambientB = NSBezierPath(ovalIn: NSRect(x: 590, y: 500, width: 460, height: 460))
NSColor(calibratedRed: 0.72, green: 0.8, blue: 0.94, alpha: 0.26).setFill()
ambientB.fill()

let innerRect = rect.insetBy(dx: 96, dy: 96)
let base = NSBezierPath(roundedRect: innerRect, xRadius: 230, yRadius: 230)
NSColor.white.withAlphaComponent(0.26).setFill()
base.fill()

let stroke = NSBezierPath(roundedRect: innerRect, xRadius: 230, yRadius: 230)
stroke.lineWidth = 9
NSColor.white.withAlphaComponent(0.64).setStroke()
stroke.stroke()

let shadowStroke = NSBezierPath(roundedRect: innerRect, xRadius: 230, yRadius: 230)
shadowStroke.lineWidth = 3
NSColor.black.withAlphaComponent(0.08).setStroke()
shadowStroke.stroke()

let glossRect = NSRect(x: innerRect.minX + 24, y: innerRect.maxY - 220, width: innerRect.width - 48, height: 165)
let gloss = NSBezierPath(roundedRect: glossRect, xRadius: 82, yRadius: 82)
NSColor.white.withAlphaComponent(0.30).setFill()
gloss.fill()

let disc = NSBezierPath(ovalIn: NSRect(x: 330, y: 330, width: 364, height: 364))
let discGradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.37, green: 0.48, blue: 0.68, alpha: 1.0),
    NSColor(calibratedRed: 0.24, green: 0.33, blue: 0.50, alpha: 1.0),
])!
discGradient.draw(in: disc, angle: -18)

let discStroke = NSBezierPath(ovalIn: NSRect(x: 330, y: 330, width: 364, height: 364))
discStroke.lineWidth = 5
NSColor.white.withAlphaComponent(0.44).setStroke()
discStroke.stroke()

let arrowShaft = NSBezierPath()
arrowShaft.move(to: NSPoint(x: 512, y: 575))
arrowShaft.line(to: NSPoint(x: 512, y: 430))
arrowShaft.lineWidth = 26
arrowShaft.lineCapStyle = .round
arrowShaft.lineJoinStyle = .round
NSColor.white.withAlphaComponent(0.95).setStroke()
arrowShaft.stroke()

let arrowHead = NSBezierPath()
arrowHead.move(to: NSPoint(x: 438, y: 470))
arrowHead.line(to: NSPoint(x: 512, y: 392))
arrowHead.line(to: NSPoint(x: 586, y: 470))
arrowHead.lineWidth = 24
arrowHead.lineCapStyle = .round
arrowHead.lineJoinStyle = .round
NSColor.white.withAlphaComponent(0.95).setStroke()
arrowHead.stroke()

let glow = NSBezierPath(ovalIn: NSRect(x: 360, y: 298, width: 304, height: 304))
NSColor(calibratedRed: 0.77, green: 0.86, blue: 1.0, alpha: 0.22).setFill()
glow.fill()

NSGraphicsContext.restoreGraphicsState()

guard let pngData = bitmap.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode icon PNG\n", stderr)
    exit(1)
}

do {
    try pngData.write(to: URL(fileURLWithPath: outputPath))
} catch {
    fputs("Failed to write icon PNG: \(error.localizedDescription)\n", stderr)
    exit(1)
}
