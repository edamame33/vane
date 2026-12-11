import AppKit

/// Renders the app icon — dark rounded square + the vane mark — into an .iconset
/// that build-app.sh compiles to Vane.icns. Run: Vane --icon
enum IconLab {
    static func renderAndExit() -> Never {
        let dir = "drafts/icon/Vane.iconset"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        let entries: [(name: String, px: Int)] = [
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

        for entry in entries {
            guard let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: entry.px,
                pixelsHigh: entry.px,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            ), let context = NSGraphicsContext(bitmapImageRep: rep) else { continue }

            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            context.cgContext.scaleBy(x: CGFloat(entry.px) / 1024.0, y: CGFloat(entry.px) / 1024.0)
            drawIcon()
            NSGraphicsContext.restoreGraphicsState()

            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: URL(fileURLWithPath: "\(dir)/\(entry.name)"))
            }
        }
        print("ICONSET \(dir)")
        exit(0)
    }

    // MARK: - Drawing (1024×1024 design space)

    private static func drawIcon() {
        let margin: CGFloat = 100
        let rect = NSRect(x: margin, y: margin, width: 1024 - margin * 2, height: 1024 - margin * 2)
        let squircle = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.2237, yRadius: rect.width * 0.2237)

        let gradient = NSGradient(colors: [
            NSColor(srgbRed: 0.135, green: 0.135, blue: 0.15, alpha: 1),
            NSColor(srgbRed: 0.055, green: 0.055, blue: 0.065, alpha: 1),
        ])
        gradient?.draw(in: squircle, angle: -90)

        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.08).setStroke()
        squircle.lineWidth = 6
        squircle.stroke()

        let markSize: CGFloat = 560
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.saveGState()
        ctx.translateBy(x: (1024 - markSize) / 2, y: (1024 - markSize) / 2)
        ctx.scaleBy(x: markSize / 18.0, y: markSize / 18.0)
        drawMark()
        ctx.restoreGState()
    }

    /// Same geometry as VaneGlyph (candidate B — diagonal vane).
    private static func drawMark() {
        NSColor.white.setStroke()
        NSColor.white.setFill()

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
    }
}
