import AppKit

/// The menu-bar glyph: a diagonal weather-vane — the east–west cross with an
/// arrow driving through it, pointing up-right (candidate B of the glyph study).
/// Template image — the system tints it for both menu-bar modes.
enum VaneGlyph {
    static func image() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()

            let main = NSBezierPath()
            main.move(to: NSPoint(x: 3.8, y: 3.8))
            main.line(to: NSPoint(x: 12.2, y: 12.2))
            main.lineWidth = 1.5
            main.lineCapStyle = .round
            main.stroke()

            let cross = NSBezierPath()
            cross.move(to: NSPoint(x: 6.2, y: 12.0))
            cross.line(to: NSPoint(x: 12.0, y: 6.2))
            cross.lineWidth = 1.2
            cross.lineCapStyle = .round
            cross.stroke()

            let head = NSBezierPath()
            head.move(to: NSPoint(x: -3.8, y: -3.8 * 0.62))
            head.line(to: NSPoint(x: 0, y: 0))
            head.line(to: NSPoint(x: -3.8, y: 3.8 * 0.62))
            head.close()
            var transform = AffineTransform.identity
            transform.translate(x: 15.0, y: 15.0)
            transform.rotate(byRadians: .pi / 4)
            head.transform(using: transform)
            head.fill()

            return true
        }
        image.isTemplate = true
        return image
    }
}
