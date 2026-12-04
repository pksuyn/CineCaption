import AppKit

let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let tile = NSBezierPath(roundedRect: NSRect(x: 62, y: 62, width: 900, height: 900), xRadius: 205, yRadius: 205)
let shadow = NSShadow(); shadow.shadowColor = NSColor.black.withAlphaComponent(0.25); shadow.shadowBlurRadius = 28; shadow.shadowOffset = NSSize(width: 0, height: -10)
NSGraphicsContext.saveGraphicsState(); shadow.set()
NSColor(calibratedRed: 0.025, green: 0.14, blue: 0.19, alpha: 1).setFill(); tile.fill()
NSGraphicsContext.restoreGraphicsState()
NSGradient(starting: NSColor(calibratedRed: 0.05, green: 0.28, blue: 0.34, alpha: 1), ending: NSColor(calibratedRed: 0.015, green: 0.09, blue: 0.15, alpha: 1))!.draw(in: tile, angle: -65)
NSColor.white.withAlphaComponent(0.19).setStroke(); tile.lineWidth = 3; tile.stroke()
// A luminous cinema screen becomes a subtitle speech bubble.
let bubble = NSBezierPath(roundedRect: NSRect(x: 224, y: 300, width: 576, height: 390), xRadius: 72, yRadius: 72)
NSGradient(starting: NSColor(calibratedRed: 0.23, green: 0.97, blue: 0.86, alpha: 1), ending: NSColor(calibratedRed: 0.02, green: 0.64, blue: 0.72, alpha: 1))!.draw(in: bubble, angle: -70)
let tail = NSBezierPath(); tail.move(to: NSPoint(x: 300, y: 330)); tail.line(to: NSPoint(x: 300, y: 221)); tail.curve(to: NSPoint(x: 435, y: 320), controlPoint1: NSPoint(x: 355, y: 250), controlPoint2: NSPoint(x: 405, y: 284)); tail.close()
NSColor(calibratedRed: 0.025, green: 0.69, blue: 0.73, alpha: 1).setFill(); tail.fill()
// Perforations suggest a strip of film, readable even at Dock size.
for x in stride(from: 270, through: 710, by: 88) {
    NSColor(calibratedRed: 0.025, green: 0.22, blue: 0.28, alpha: 0.65).setFill()
    NSBezierPath(roundedRect: NSRect(x: x, y: 619, width: 44, height: 30), xRadius: 8, yRadius: 8).fill()
}
NSColor.white.setFill()
for rect in [NSRect(x: 302, y: 487, width: 420, height: 38), NSRect(x: 302, y: 411, width: 180, height: 38), NSRect(x: 512, y: 411, width: 210, height: 38)] {
    NSBezierPath(roundedRect: rect, xRadius: 15, yRadius: 15).fill()
}
NSGraphicsContext.restoreGraphicsState()
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
