// Run from the repository root with: xcrun swift Scripts/Preview.swift
// Compose the README banner with native typography and our scripted SwiftUI preview.
import AppKit

let width = 1600
let height = 900
let bounds = NSRect(x: 0, y: 0, width: width, height: height)
guard let icon = NSImage(contentsOfFile: "docs/icon.png"),
  let captions = NSImage(contentsOfFile: "docs/captions.png"),
  let canvas = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0),
  let context = NSGraphicsContext(bitmapImageRep: canvas)
else { fatalError("Run from the root with docs/icon.png and docs/captions.png present.") }

func color(_ hex: Int) -> NSColor {
  NSColor(
    srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func text(
  _ content: String, _ x: CGFloat, _ top: CGFloat, _ size: CGFloat,
  _ weight: NSFont.Weight, _ hex: Int
) {
  let base = NSFont.systemFont(ofSize: size, weight: weight)
  let rounded =
    base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
  let attr: [NSAttributedString.Key: Any] = [.font: rounded, .foregroundColor: color(hex)]
  let value = NSString(string: content)
  value.draw(
    at: NSPoint(x: x, y: bounds.height - top - value.size(withAttributes: attr).height),
    withAttributes: attr)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
context.imageInterpolation = .high
NSGradient(colors: [color(0x514599), color(0x302B64), color(0x14162A)])!
  .draw(
    fromCenter: NSPoint(x: 145, y: 785), radius: 0, toCenter: NSPoint(x: 225, y: 790),
    radius: 1080, options: [.drawsAfterEndingLocation])
// Echo the audio ribbon in the app without competing with the caption text.
for line in 0...21 {
  let path = NSBezierPath()
  let k = CGFloat(line) / 21
  path.move(to: NSPoint(x: 0, y: 93 + 43 * k))
  path.curve(
    to: NSPoint(x: 620, y: 170 - 20 * k),
    controlPoint1: NSPoint(x: 235, y: -70 + 97 * k),
    controlPoint2: NSPoint(x: 335, y: 260 - 85 * k))
  color(0xAAA9FF).withAlphaComponent(0.18).setStroke()
  path.lineWidth = 1.25
  path.stroke()
}

icon.draw(in: NSRect(x: 61, y: 624, width: 144, height: 144))
text("Tolka", 73, 291, 88, .bold, 0xFFFFFF)
text("Read the translation.", 78, 414, 34, .medium, 0xE0DFFF)
text("Keep the original in view.", 78, 459, 34, .medium, 0xE0DFFF)
let features = ["99 spoken languages", "Speaker diarization", "Offline on your Mac"]
for (i, label) in features.enumerated() {
  let top = CGFloat(565 + i * 53)
  color([0xC6A6FF, 0x72EBD1, 0xFFB788][i]).setFill()
  NSBezierPath(ovalIn: NSRect(x: 81, y: bounds.height - top - 23, width: 15, height: 15)).fill()
  text(label, 113, top, 25, .medium, 0xF5F5FF)
}

let frame = NSRect(x: 552, y: 105, width: 983, height: 690)
let outline = NSBezierPath(roundedRect: frame, xRadius: 18, yRadius: 18)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
shadow.shadowOffset = NSSize(width: 0, height: -19)
shadow.shadowBlurRadius = 45
shadow.set()
color(0x10121E).setFill()
outline.fill()
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState()
outline.addClip()
captions.draw(in: frame)
NSGraphicsContext.restoreGraphicsState()
NSColor.white.withAlphaComponent(0.15).setStroke()
outline.lineWidth = 1.5
outline.stroke()
NSGraphicsContext.restoreGraphicsState()
try canvas.representation(using: .png, properties: [:])!.write(
  to: URL(fileURLWithPath: "docs/preview.png"))
