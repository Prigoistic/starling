import AppKit

// Usage: swift scripts/generate_icon.swift Resources/AppIcon.icns
let tile = CGColor(srgbRed: 0x1c / 255, green: 0x1c / 255, blue: 0x1e / 255, alpha: 1)
let cellOn = CGColor(srgbRed: 0xed / 255, green: 0xed / 255, blue: 0xed / 255, alpha: 1)
let cellOff = CGColor(srgbRed: 0xed / 255, green: 0xed / 255, blue: 0xed / 255, alpha: 0.12)
let playhead = CGColor(srgbRed: 0x3f / 255, green: 0xae / 255, blue: 0x86 / 255, alpha: 1)

let columns = 9, rows = 4, playedColumns = 5
let lit: Set<Int> = [0, 2, 3, 5, 6, 8, 9, 11, 13, 14, 16, 17, 19]

func draw(pixels: Int) -> Data {
    let size = CGFloat(pixels)
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: pixels * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.translateBy(x: 0, y: size)
    context.scaleBy(x: 1, y: -1)

    let tileRect = CGRect(x: 0, y: 0, width: size, height: size).insetBy(dx: size * 100 / 1024, dy: size * 100 / 1024)
    let radius = tileRect.width * 0.225
    context.addPath(CGPath(roundedRect: tileRect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    context.setFillColor(tile)
    context.fillPath()
    if pixels >= 64 {
        let hairline = tileRect.insetBy(dx: 0.5, dy: 0.5)
        context.addPath(CGPath(roundedRect: hairline, cornerWidth: radius - 0.5, cornerHeight: radius - 0.5, transform: nil))
        context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.1))
        context.setLineWidth(1)
        context.strokePath()
    }

    let unit = tileRect.width
    let notch = CGRect(x: tileRect.midX - unit * 0.3, y: tileRect.minY, width: unit * 0.6, height: unit * 0.2)
    let notchRadius = notch.height * 0.55
    let notchPath = CGMutablePath()
    notchPath.move(to: CGPoint(x: notch.minX, y: notch.minY))
    notchPath.addLine(to: CGPoint(x: notch.maxX, y: notch.minY))
    notchPath.addLine(to: CGPoint(x: notch.maxX, y: notch.maxY - notchRadius))
    notchPath.addArc(tangent1End: CGPoint(x: notch.maxX, y: notch.maxY), tangent2End: CGPoint(x: notch.midX, y: notch.maxY), radius: notchRadius)
    notchPath.addArc(tangent1End: CGPoint(x: notch.minX, y: notch.maxY), tangent2End: CGPoint(x: notch.minX, y: notch.minY), radius: notchRadius)
    notchPath.closeSubpath()
    context.addPath(notchPath)
    context.setFillColor(.black)
    context.fillPath()

    let pitch = unit * 0.074, cell = pitch * 0.74
    let gridWidth = CGFloat(columns) * pitch - (pitch - cell)
    let origin = CGPoint(x: tileRect.midX - gridWidth / 2, y: tileRect.minY + unit * 0.47)
    for column in 0..<columns {
        for row in 0..<rows {
            let rect = CGRect(x: origin.x + CGFloat(column) * pitch, y: origin.y + CGFloat(row) * pitch, width: cell, height: cell)
            let colour: CGColor
            if column == playedColumns { colour = playhead }
            else if column < playedColumns, lit.contains(column * rows + row) { colour = cellOn }
            else { colour = cellOff }
            context.addPath(CGPath(roundedRect: rect, cornerWidth: cell * 0.18, cornerHeight: cell * 0.18, transform: nil))
            context.setFillColor(colour)
            context.fillPath()
        }
    }
    return NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
}

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Resources/AppIcon.icns")
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("Starling-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }
for size in [16, 32, 128, 256, 512] {
    try draw(pixels: size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(pixels: size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", output.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote \(output.path)")
