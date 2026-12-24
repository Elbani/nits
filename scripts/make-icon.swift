// Draws the app icon and writes it as a 1024x1024 PNG.
// Usage: swift scripts/make-icon.swift <output.png>   (see scripts/make-icon.sh)
import AppKit

let size = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
        blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
}
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func gradient(_ colors: [CGColor], _ stops: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: space, colors: colors as CFArray, locations: stops)!
}

// Standard macOS icon grid: an 824pt rounded square centred in the canvas.
let plate = CGRect(x: 100, y: 100, width: 824, height: 824)
let platePath = CGPath(roundedRect: plate, cornerWidth: 185, cornerHeight: 185, transform: nil)
let centre = CGPoint(x: 512, y: 512)

// Soft drop shadow under the plate.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.35))
ctx.addPath(platePath)
ctx.setFillColor(color(0x14162b))
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(platePath)
ctx.clip()

// A dark display...
ctx.drawLinearGradient(
    gradient([color(0x2b2f5c), color(0x0e1022)], [0, 1]),
    start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

// ...lit by a warm glow.
ctx.drawRadialGradient(
    gradient([color(0xffb347, 0.55), color(0xff8a3d, 0.18), color(0xff8a3d, 0)], [0, 0.5, 1]),
    startCenter: centre, startRadius: 0, endCenter: centre, endRadius: 470, options: [])

// Rays.
ctx.setLineCap(.round)
ctx.setLineWidth(46)
ctx.setStrokeColor(color(0xffd66b))
for i in 0..<8 {
    let a = CGFloat(i) * .pi / 4
    ctx.move(to: CGPoint(x: centre.x + cos(a) * 232, y: centre.y + sin(a) * 232))
    ctx.addLine(to: CGPoint(x: centre.x + cos(a) * 304, y: centre.y + sin(a) * 304))
}
ctx.strokePath()

// Sun disc.
let disc = CGRect(x: centre.x - 160, y: centre.y - 160, width: 320, height: 320)
ctx.saveGState()
ctx.addEllipse(in: disc)
ctx.clip()
ctx.drawLinearGradient(
    gradient([color(0xfff3b0), color(0xffc233)], [0, 1]),
    start: CGPoint(x: 512, y: disc.maxY), end: CGPoint(x: 512, y: disc.minY), options: [])
ctx.restoreGState()

ctx.restoreGState()

guard CommandLine.arguments.count > 1 else { fatalError("usage: make-icon.swift <output.png>") }
try rep.representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
