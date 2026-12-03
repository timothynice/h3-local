import AppKit

// Studi0 family: slate tile, white media outline, pale yellow creative mark.
// Render native vector geometry at every macOS icon size, including Retina.
let root = CommandLine.arguments[1]
try FileManager.default.createDirectory(atPath: root, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let n = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current?.imageInterpolation = .high
        let t = CGFloat(n) / 1024
        let transform = NSAffineTransform(); transform.scale(by: t); transform.concat()
        let tile = NSBezierPath(roundedRect: NSRect(x: 36, y: 36, width: 952, height: 952), xRadius: 214, yRadius: 214)
        NSGradient(starting: NSColor(srgbRed: 0.2784, green: 0.3412, blue: 0.4314, alpha: 1), ending: NSColor(srgbRed: 0.1608, green: 0.2, blue: 0.2706, alpha: 1))!.draw(in: tile, angle: -70)
        NSColor.white.setStroke()
        let frame = NSBezierPath(roundedRect: NSRect(x: 228, y: 258, width: 568, height: 490), xRadius: 104, yRadius: 104)
        frame.lineWidth = 54; frame.stroke()
        // A quiet landscape anchors the icon in the Studi0 media family.
        let landscape = NSBezierPath(); landscape.move(to: NSPoint(x: 280, y: 364)); landscape.line(to: NSPoint(x: 410, y: 492)); landscape.line(to: NSPoint(x: 500, y: 410)); landscape.line(to: NSPoint(x: 596, y: 510)); landscape.line(to: NSPoint(x: 744, y: 364))
        landscape.lineWidth = 40; landscape.lineCapStyle = .round; landscape.lineJoinStyle = .round
        NSColor.white.withAlphaComponent(0.9).setStroke(); landscape.stroke()
        // Four-point generative spark, shared pale yellow accent #FFFA7A.
        let spark = NSBezierPath()
        let points: [(CGFloat, CGFloat)] = [(642, 828), (675, 728), (774, 696), (675, 664), (642, 564), (609, 664), (510, 696), (609, 728)]
        spark.move(to: NSPoint(x: points[0].0, y: points[0].1))
        for point in points.dropFirst() { spark.line(to: NSPoint(x: point.0, y: point.1)) }; spark.close()
        NSColor(srgbRed: 1, green: 250/255, blue: 122/255, alpha: 1).setFill(); spark.fill()
        NSColor.white.setFill(); NSBezierPath(ovalIn: NSRect(x: 318, y: 586, width: 66, height: 66)).fill()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(root)/icon_\(size)x\(size)\(suffix).png"))
    }
}
