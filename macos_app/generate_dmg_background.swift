import AppKit
import Foundation

if CommandLine.arguments.count < 2 {
    fputs("Usage: generate_dmg_background.swift <output-png-path>\n", stderr)
    exit(1)
}

let outputPath = CommandLine.arguments[1]
let width = 1280
let height = 820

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

let base = NSGradient(colors: [
    NSColor(calibratedRed: 0.95, green: 0.96, blue: 0.98, alpha: 1.0),
    NSColor(calibratedRed: 0.89, green: 0.91, blue: 0.95, alpha: 1.0),
])!
base.draw(in: rect, angle: -18)

let orb1 = NSBezierPath(ovalIn: NSRect(x: -150, y: 490, width: 620, height: 620))
NSColor(calibratedRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.33).setFill()
orb1.fill()

let orb2 = NSBezierPath(ovalIn: NSRect(x: 860, y: 450, width: 430, height: 430))
NSColor(calibratedRed: 0.82, green: 0.87, blue: 0.96, alpha: 0.25).setFill()
orb2.fill()

let orb3 = NSBezierPath(ovalIn: NSRect(x: 390, y: -170, width: 610, height: 610))
NSColor(calibratedRed: 0.95, green: 0.97, blue: 1.0, alpha: 0.2).setFill()
orb3.fill()

let panelRect = NSRect(x: 40, y: 72, width: 1200, height: 662)
let panel = NSBezierPath(roundedRect: panelRect, xRadius: 42, yRadius: 42)
NSColor.white.withAlphaComponent(0.24).setFill()
panel.fill()

let panelStroke = NSBezierPath(roundedRect: panelRect, xRadius: 42, yRadius: 42)
panelStroke.lineWidth = 2
NSColor.white.withAlphaComponent(0.66).setStroke()
panelStroke.stroke()

let title = "Drag to Applications"
let subtitle = "YouTube Download Studio"

let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 50, weight: .bold),
    .foregroundColor: NSColor(calibratedRed: 0.16, green: 0.18, blue: 0.23, alpha: 0.9),
]
let subtitleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 24, weight: .medium),
    .foregroundColor: NSColor(calibratedRed: 0.29, green: 0.32, blue: 0.39, alpha: 0.62),
]

title.draw(at: NSPoint(x: 106, y: 634), withAttributes: titleAttrs)
subtitle.draw(at: NSPoint(x: 110, y: 586), withAttributes: subtitleAttrs)

let flow = NSBezierPath()
flow.move(to: NSPoint(x: 485, y: 310))
flow.curve(to: NSPoint(x: 804, y: 310), controlPoint1: NSPoint(x: 565, y: 390), controlPoint2: NSPoint(x: 722, y: 225))
flow.lineWidth = 8
NSColor(calibratedRed: 0.52, green: 0.62, blue: 0.82, alpha: 0.26).setStroke()
flow.stroke()

let arrow = NSBezierPath()
arrow.move(to: NSPoint(x: 804, y: 310))
arrow.line(to: NSPoint(x: 775, y: 329))
arrow.move(to: NSPoint(x: 804, y: 310))
arrow.line(to: NSPoint(x: 772, y: 288))
arrow.lineWidth = 8
arrow.lineCapStyle = .round
NSColor(calibratedRed: 0.52, green: 0.62, blue: 0.82, alpha: 0.32).setStroke()
arrow.stroke()

NSGraphicsContext.restoreGraphicsState()

guard let pngData = bitmap.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode background PNG\n", stderr)
    exit(1)
}

do {
    try pngData.write(to: URL(fileURLWithPath: outputPath))
} catch {
    fputs("Failed to write background PNG: \(error.localizedDescription)\n", stderr)
    exit(1)
}
