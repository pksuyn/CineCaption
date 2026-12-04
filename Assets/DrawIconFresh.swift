import AppKit

let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
// Full-bleed artwork: macOS supplies the outer rounded tile, avoiding an inset double frame.
let tile = NSBezierPath(rect: NSRect(x: 0, y: 0, width: 1024, height: 1024))
NSGradient(starting: NSColor.white, ending: NSColor(calibratedRed: 0.94, green: 0.97, blue: 1, alpha: 1))!.draw(in: tile, angle: -90)
NSGraphicsContext.saveGraphicsState()
let optical = NSAffineTransform(); optical.translateX(by: -204.8, yBy: -168.3); optical.scale(by: 1.4); optical.concat()
// A luminous cinema screen becomes a subtitle speech bubble.
let bubble = NSBezierPath(roundedRect: NSRect(x: 224, y: 300, width: 576, height: 390), xRadius: 72, yRadius: 72)
NSGradient(starting: NSColor(calibratedRed: 0.08, green: 0.66, blue: 1, alpha: 1), ending: NSColor(calibratedRed: 0.02, green: 0.31, blue: 0.95, alpha: 1))!.draw(in: bubble, angle: -70)
let tail = NSBezierPath(); tail.move(to: NSPoint(x: 300, y: 330)); tail.line(to: NSPoint(x: 300, y: 221)); tail.curve(to: NSPoint(x: 435, y: 320), controlPoint1: NSPoint(x: 355, y: 250), controlPoint2: NSPoint(x: 405, y: 284)); tail.close()
NSColor(calibratedRed: 0.025, green: 0.36, blue: 0.96, alpha: 1).setFill(); tail.fill()
// Perforations suggest a strip of film, readable even at Dock size.
for x in stride(from: 270, through: 710, by: 88) {
    NSColor(calibratedRed: 0.01, green: 0.18, blue: 0.53, alpha: 0.75).setFill()
    NSBezierPath(roundedRect: NSRect(x: x, y: 619, width: 44, height: 30), xRadius: 8, yRadius: 8).fill()
}
NSColor.white.setFill()
for rect in [NSRect(x: 302, y: 487, width: 420, height: 38), NSRect(x: 302, y: 411, width: 180, height: 38), NSRect(x: 512, y: 411, width: 210, height: 38)] {
    NSBezierPath(roundedRect: rect, xRadius: 15, yRadius: 15).fill()
}
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.restoreGraphicsState()
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
