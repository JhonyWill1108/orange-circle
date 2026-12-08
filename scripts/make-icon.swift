// Desenha o ícone do Orange Circle. Uso: swift scripts/make-icon.swift <pasta do AppIcon.appiconset>
import AppKit

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

func draw(_ size: CGFloat) {
    let box = NSRect(x: 0, y: 0, width: size, height: size).insetBy(dx: size * 0.098, dy: size * 0.098)
    let tile = NSBezierPath(roundedRect: box, xRadius: box.width * 0.225, yRadius: box.width * 0.225)
    NSGradient(colors: [color(0x113538), color(0x0D262C), color(0x0A1A22)])!.draw(in: tile, angle: -90)
    let center = NSPoint(x: size / 2, y: size / 2)
    for index in 0..<8 {
        let mid = 90 - CGFloat(index) * 45
        let petal = NSBezierPath()
        petal.appendArc(withCenter: center, radius: size * 0.25, startAngle: mid - 18.5, endAngle: mid + 18.5)
        petal.lineWidth = size * 0.12
        (index == 1 ? color(0x5FB3AE) : color(0xF07A3A)).setStroke()
        petal.stroke()
    }
    let hub = size * 0.075
    color(0xF07A3A).setFill()
    NSBezierPath(ovalIn: NSRect(x: center.x - hub, y: center.y - hub, width: hub * 2, height: hub * 2)).fill()
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for pixels in [16, 32, 64, 128, 256, 512, 1024] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw(CGFloat(pixels))
    try! rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent("icon_\(pixels).png"))
}
