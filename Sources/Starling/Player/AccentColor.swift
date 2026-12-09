import AppKit

extension NSImage {
    func mosaic(side: Int) -> [NSColor] {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return [] }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        return (0..<side * side).map { i in
            rep.colorAt(x: i % side, y: i / side)?.usingColorSpace(.deviceRGB) ?? .black
        }
    }

    var accentColor: NSColor {
        var r = 0.0, g = 0.0, b = 0.0, total = 0.0
        for c in mosaic(side: 16) {
            let weight = c.saturationComponent * c.brightnessComponent + 0.02
            r += c.redComponent * weight
            g += c.greenComponent * weight
            b += c.blueComponent * weight
            total += weight
        }
        guard total > 0 else { return .white }
        let mean = NSColor(deviceRed: r / total, green: g / total, blue: b / total, alpha: 1)
        return NSColor(
            deviceHue: mean.hueComponent,
            saturation: min(mean.saturationComponent * 1.2, 0.85),
            brightness: max(mean.brightnessComponent, 0.85),
            alpha: 1
        )
    }
}
