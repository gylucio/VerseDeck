import AppKit

let canvas = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
  bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: canvas)
let tile = NSBezierPath(roundedRect: NSRect(x: 72, y: 72, width: 880, height: 880), xRadius: 202, yRadius: 202)
NSGradient(starting: NSColor(white: 0.19, alpha: 1), ending: NSColor(white: 0.035, alpha: 1))!
  .draw(in: tile, angle: -70)
NSColor(white: 0.33, alpha: 1).setStroke()
tile.lineWidth = 4
tile.stroke()
let lime = NSColor(srgbRed: 0.78, green: 1, blue: 0.16, alpha: 1)
lime.setStroke()
let mark = NSBezierPath()
mark.lineWidth = 91
mark.lineJoinStyle = .round
mark.lineCapStyle = .round
mark.move(to: NSPoint(x: 227, y: 631))
mark.line(to: NSPoint(x: 416, y: 300))
mark.line(to: NSPoint(x: 635, y: 723))
mark.stroke()
for (x, height) in [(621, 110), (727, 266), (833, 76)] {
  lime.setFill()
  NSBezierPath(roundedRect: NSRect(x: x - 34, y: 466 - height/2, width: 68, height: height),
    xRadius: 34, yRadius: 34).fill()
}
try canvas.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
