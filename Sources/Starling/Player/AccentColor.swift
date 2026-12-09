import AppKit

extension NSImage {
    var accentColor: NSColor {
        let side = 16
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return .white }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()

        var r = 0.0, g = 0.0, b = 0.0, total = 0.0
        for x in 0..<side {
            for y in 0..<side {
                guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                let weight = c.saturationComponent * c.brightnessComponent + 0.02
                r += c.redComponent * weight
                g += c.greenComponent * weight
                b += c.blueComponent * weight
                total += weight
            }
        }
        let mean = NSColor(deviceRed: r / total, green: g / total, blue: b / total, alpha: 1)
        return NSColor(
            deviceHue: mean.hueComponent,
            saturation: min(mean.saturationComponent * 1.2, 0.85),
            brightness: max(mean.brightnessComponent, 0.85),
            alpha: 1
        )
    }
}
