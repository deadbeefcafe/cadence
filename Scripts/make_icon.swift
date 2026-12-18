import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        red: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func drawIcon(size: Int) -> CGImage? {
    let space = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    let s = CGFloat(size)
    ctx.scaleBy(x: s / 1024, y: s / 1024)
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // Rounded-square plate
    let inset: CGFloat = 64
    let plate = CGPath(roundedRect: CGRect(x: inset, y: inset, width: 1024 - inset * 2, height: 1024 - inset * 2), cornerWidth: 220, cornerHeight: 220, transform: nil)
    ctx.saveGState()
    ctx.addPath(plate)
    ctx.clip()

    // Base gradient
    let base = CGGradient(colorsSpace: space, colors: [color(0x111533), color(0x05060C)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(base, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [])

    // Aurora blobs
    func blob(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: CGColor, _ a: CGFloat) {
        let comps = c.components ?? [0, 0, 0, 1]
        let grad = CGGradient(colorsSpace: space, colors: [
            CGColor(red: comps[0], green: comps[1], blue: comps[2], alpha: a),
            CGColor(red: comps[0], green: comps[1], blue: comps[2], alpha: 0)
        ] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(grad, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
    }
    blob(250, 780, 420, color(0x8B6CFF), 0.85)
    blob(800, 720, 380, color(0x4BE1FF), 0.65)
    blob(700, 200, 420, color(0xFF6AD5), 0.55)

    // Faint 24h tick ring
    let center = CGPoint(x: 512, y: 512)
    let radius: CGFloat = 300
    for h in 0..<24 {
        let a = -.pi / 2 + CGFloat(h) * (2 * .pi / 24)
        let major = h % 6 == 0
        let inner = radius + 62
        let outer = radius + (major ? 92 : 78)
        ctx.setStrokeColor(color(0xFFFFFF, major ? 0.45 : 0.16))
        ctx.setLineWidth(major ? 7 : 4)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: center.x + cos(a) * inner, y: center.y + sin(a) * inner))
        ctx.addLine(to: CGPoint(x: center.x + cos(a) * outer, y: center.y + sin(a) * outer))
        ctx.strokePath()
    }

    // Activity arcs on the ring
    let ringWidth: CGFloat = 76
    func arc(_ startDeg: CGFloat, _ endDeg: CGFloat, _ c: CGColor, glow: CGFloat = 0.8) {
        let a0 = (-90 + startDeg) * .pi / 180
        let a1 = (-90 + endDeg) * .pi / 180
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 46, color: c.copy(alpha: glow))
        ctx.setStrokeColor(c)
        ctx.setLineWidth(ringWidth)
        ctx.setLineCap(.round)
        ctx.addArc(center: center, radius: radius, startAngle: a0, endAngle: a1, clockwise: false)
        ctx.strokePath()
        ctx.restoreGState()
    }
    arc(8, 118, color(0x4BE1FF))
    arc(132, 232, color(0x8B6CFF))
    arc(246, 322, color(0xFF6AD5))

    // Now marker
    let nowA = (-90 + 150) * CGFloat.pi / 180
    let nowPt = CGPoint(x: center.x + cos(nowA) * radius, y: center.y + sin(nowA) * radius)
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 30, color: color(0xFFFFFF, 0.95))
    ctx.setFillColor(color(0xFFFFFF))
    ctx.fillEllipse(in: CGRect(x: nowPt.x - 34, y: nowPt.y - 34, width: 68, height: 68))
    ctx.restoreGState()

    // Center glow
    ctx.saveGState()
    let centerGlow = CGGradient(colorsSpace: space, colors: [
        color(0xFFFFFF, 0.16),
        color(0x4BE1FF, 0.06),
        color(0x4BE1FF, 0.0)
    ] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawRadialGradient(centerGlow, startCenter: center, startRadius: 0, endCenter: center, endRadius: 210, options: [])
    ctx.restoreGState()

    // Subtle inner rim
    ctx.setStrokeColor(color(0xFFFFFF, 0.10))
    ctx.setLineWidth(4)
    ctx.addPath(plate)
    ctx.strokePath()

    ctx.restoreGState()
    return ctx.makeImage()
}

func savePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

let args = CommandLine.arguments
guard args.count >= 2 else { print("usage: make_icon <iconset dir>"); exit(1) }
let outDir = URL(fileURLWithPath: args[1])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]
for (name, px) in specs {
    if let img = drawIcon(size: px) {
        savePNG(img, to: outDir.appendingPathComponent(name))
    }
}
print("iconset written to \(outDir.path)")
