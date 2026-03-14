#!/usr/bin/env swift
import AppKit

func makeIconPNG(pixelSize: Int) -> Data {
    let bitmapRep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    bitmapRep.size = NSSize(width: pixelSize, height: pixelSize)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmapRep)
    guard let ctx = NSGraphicsContext.current?.cgContext else {
        NSGraphicsContext.restoreGraphicsState()
        return bitmapRep.representation(using: .png, properties: [:])!
    }

    let s = CGFloat(pixelSize)

    // Blue circle background
    ctx.setFillColor(CGColor(red: 0.10, green: 0.45, blue: 0.95, alpha: 1.0))
    ctx.fillEllipse(in: CGRect(x: 0, y: 0, width: s, height: s))

    // Draw white wifi arcs + dot using pure CoreGraphics
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1.0))
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1.0))
    ctx.setLineCap(.round)

    // Center of wifi symbol (slightly above center)
    let cx = s / 2.0
    let cy = s * 0.42

    // Line width scales with icon size
    let lw = s * 0.065
    ctx.setLineWidth(lw)

    // Three arcs: large, medium, small — drawn as circular arcs
    let arcAngles = (start: CGFloat.pi * 0.2, end: CGFloat.pi * 0.8)  // top semicircle
    let radii: [CGFloat] = [s * 0.36, s * 0.24, s * 0.13]

    for r in radii {
        ctx.beginPath()
        // Arc opens upward: startAngle=200°, endAngle=340° in standard coords
        // In CoreGraphics (y-up), wifi arcs face upward
        ctx.addArc(center: CGPoint(x: cx, y: cy),
                   radius: r,
                   startAngle: CGFloat.pi + arcAngles.start,
                   endAngle: CGFloat.pi + arcAngles.end,
                   clockwise: true)
        ctx.strokePath()
    }

    // Bottom dot
    let dotR = s * 0.065
    ctx.fillEllipse(in: CGRect(x: cx - dotR, y: cy - dotR, width: dotR * 2, height: dotR * 2))

    NSGraphicsContext.restoreGraphicsState()

    return bitmapRep.representation(using: .png, properties: [:])!
}

// name → pixel size (must match what the appiconset expects)
let sizes: [(String, Int)] = [
    ("icon_16x16",    16),
    ("icon_16x16@2x", 32),
    ("icon_32x32",    32),
    ("icon_32x32@2x", 64),
    ("icon_128x128",    128),
    ("icon_128x128@2x", 256),
    ("icon_256x256",    256),
    ("icon_256x256@2x", 512),
    ("icon_512x512",    512),
    ("icon_512x512@2x", 1024)
]

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."

for (name, px) in sizes {
    let data = makeIconPNG(pixelSize: px)
    let url = URL(fileURLWithPath: "\(outDir)/\(name).png")
    try! data.write(to: url)
    print("wrote \(name).png (\(px)px)")
}
print("Done!")
