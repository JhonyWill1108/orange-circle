import AppKit

/// Ícone da barra de menus: um anel de oito pétalas com um centro cheio.
enum MenuBarIcon {
    static func make(size: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            NSColor.black.set()
            for index in 0..<8 {
                let arc = NSBezierPath()
                let mid = CGFloat(index) * 45
                arc.appendArc(withCenter: center, radius: size * 0.36, startAngle: mid - 16, endAngle: mid + 16)
                arc.lineWidth = size * 0.17
                arc.stroke()
            }
            let hub = size * 0.12
            NSBezierPath(ovalIn: NSRect(x: center.x - hub, y: center.y - hub, width: hub * 2, height: hub * 2)).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = Brand.name
        return image
    }
}
