import AppKit

/// Offscreen study of menu-bar glyph candidates, all in the same 18-point grid
/// the real status item uses. Renders each on a simulated dark and light menu bar.
/// Run: Vane --glyphs   (writes into drafts/glyphs/)
enum GlyphLab {
    private typealias Draw = (NSColor) -> Void

    static func renderAndExit() -> Never {
        let dir = "drafts/glyphs"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        let candidates: [(String, Draw)] = [
            ("0  current — circle + plumb", drawCurrent),
            ("A  classic vane — rod, cross, arrow", drawClassicVane),
            ("B  diagonal vane — cross + arrow", drawDiagonalVane),
            ("C  compass — ring + needle", drawCompass),
            ("D  arrow — 45 degrees", drawArrow),
            ("E  pennant — pole + flag", drawPennant),
            ("F  turbine — four blades", drawTurbine),
            ("G  V-pin — letter + point", drawVPin),
            ("H  chevrons — pointing", drawChevrons),
            ("I  feather — quill", drawFeather),
            ("J  needle — minimal", drawNeedle),
            ("K  ring + arrow", drawRingArrow),
        ]

        let rowH: CGFloat = 32
        let stripW: CGFloat = 250
        let gap: CGFloat = 6
        let nameW: CGFloat = 250
        let width = stripW * 2 + gap + 14 + nameW
        let height = CGFloat(candidates.count) * rowH + 16

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(width * 2),
            pixelsHigh: Int(height * 2),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: rep) else {
            exit(1)
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: 2, y: 2) // draw in point space, render at 2x

        // sheet background
        NSColor(calibratedWhite: 0.14, alpha: 1).setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: width, height: height)).fill()

        for (index, candidate) in candidates.enumerated() {
            let y = height - CGFloat(index + 1) * rowH + (rowH - 26) / 2

            // dark strip
            NSColor(calibratedWhite: 0.10, alpha: 1).setFill()
            NSBezierPath(rect: NSRect(x: 0, y: y, width: stripW, height: 26)).fill()
            // light strip
            NSColor(calibratedWhite: 0.94, alpha: 1).setFill()
            NSBezierPath(rect: NSRect(x: stripW + gap, y: y, width: stripW, height: 26)).fill()

            // glyph — white on dark
            context.cgContext.saveGState()
            context.cgContext.translateBy(x: (stripW - 18) / 2, y: y + 4)
            candidate.1(.white)
            context.cgContext.restoreGState()

            // glyph — black on light
            context.cgContext.saveGState()
            context.cgContext.translateBy(x: stripW + gap + (stripW - 18) / 2, y: y + 4)
            candidate.1(.black)
            context.cgContext.restoreGState()

            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular),
                .foregroundColor: NSColor(calibratedWhite: 0.78, alpha: 1),
            ]
            NSAttributedString(string: candidate.0, attributes: attrs)
                .draw(at: NSPoint(x: stripW * 2 + gap + 14, y: y + 7))
        }

        NSGraphicsContext.restoreGraphicsState()

        if let data = rep.representation(using: .png, properties: [:]) {
            let path = "\(dir)/vane-glyph-sheet.png"
            try? data.write(to: URL(fileURLWithPath: path))
            print("GLYPHS \(path) \(rep.pixelsWide)x\(rep.pixelsHigh)")
        }
        exit(0)
    }

    // MARK: - Primitives

    private static func stroke(_ path: NSBezierPath, _ color: NSColor, _ width: CGFloat) {
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static func fill(_ path: NSBezierPath, _ color: NSColor) {
        color.setFill()
        path.fill()
    }

    private static func arrowHead(_ color: NSColor, tip: NSPoint, angle: CGFloat, length: CGFloat = 3.4) {
        let head = NSBezierPath()
        head.move(to: NSPoint(x: -length, y: -length * 0.62))
        head.line(to: NSPoint(x: 0, y: 0))
        head.line(to: NSPoint(x: -length, y: length * 0.62))
        head.close()
        var transform = AffineTransform.identity
        transform.translate(x: tip.x, y: tip.y)
        transform.rotate(byRadians: angle)
        head.transform(using: transform)
        fill(head, color)
    }

    // MARK: - Candidates (all drawn in an 18×18, y-up grid)

    private static func drawCurrent(_ color: NSColor) {
        stroke(NSBezierPath(ovalIn: NSRect(x: 4.5, y: 4.5, width: 9, height: 9)), color, 1.4)
        let needle = NSBezierPath()
        needle.move(to: NSPoint(x: 9, y: 9))
        needle.line(to: NSPoint(x: 9, y: 15.5))
        stroke(needle, color, 1.4)
    }

    private static func drawClassicVane(_ color: NSColor) {
        let rod = NSBezierPath()
        rod.move(to: NSPoint(x: 9, y: 2.6))
        rod.line(to: NSPoint(x: 9, y: 15.6))
        stroke(rod, color, 1.3)

        let bar = NSBezierPath()
        bar.move(to: NSPoint(x: 5, y: 7.6))
        bar.line(to: NSPoint(x: 13, y: 7.6))
        stroke(bar, color, 1.2)

        let arrow = NSBezierPath()
        arrow.move(to: NSPoint(x: 5.0, y: 11.6))
        arrow.line(to: NSPoint(x: 13.2, y: 13.2))
        stroke(arrow, color, 1.2)
        arrowHead(color, tip: NSPoint(x: 14.9, y: 13.5), angle: atan2(1.6, 8.2), length: 3.2)

        let fletch = NSBezierPath()
        fletch.move(to: NSPoint(x: 5.0, y: 11.6))
        fletch.line(to: NSPoint(x: 4.0, y: 13.4))
        fletch.move(to: NSPoint(x: 5.0, y: 11.6))
        fletch.line(to: NSPoint(x: 3.2, y: 12.2))
        stroke(fletch, color, 1.1)
    }

    private static func drawDiagonalVane(_ color: NSColor) {
        let main = NSBezierPath()
        main.move(to: NSPoint(x: 3.8, y: 3.8))
        main.line(to: NSPoint(x: 12.2, y: 12.2))
        stroke(main, color, 1.5)

        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: 6.2, y: 12.0))
        cross.line(to: NSPoint(x: 12.0, y: 6.2))
        stroke(cross, color, 1.2)

        arrowHead(color, tip: NSPoint(x: 15.0, y: 15.0), angle: .pi / 4, length: 3.8)
    }

    private static func drawCompass(_ color: NSColor) {
        stroke(NSBezierPath(ovalIn: NSRect(x: 3.2, y: 3.2, width: 11.6, height: 11.6)), color, 1.3)
        let needle = NSBezierPath()
        needle.move(to: NSPoint(x: 9, y: 3.0))
        needle.line(to: NSPoint(x: 10.8, y: 9))
        needle.line(to: NSPoint(x: 9, y: 15.0))
        needle.line(to: NSPoint(x: 7.2, y: 9))
        needle.close()
        stroke(needle, color, 1.5)
    }

    private static func drawArrow(_ color: NSColor) {
        let shaft = NSBezierPath()
        shaft.move(to: NSPoint(x: 4.6, y: 4.6))
        shaft.line(to: NSPoint(x: 11.8, y: 11.8))
        stroke(shaft, color, 1.7)
        arrowHead(color, tip: NSPoint(x: 14.8, y: 14.8), angle: .pi / 4, length: 4.2)
    }

    private static func drawPennant(_ color: NSColor) {
        let pole = NSBezierPath()
        pole.move(to: NSPoint(x: 5.6, y: 2.6))
        pole.line(to: NSPoint(x: 5.6, y: 15.4))
        stroke(pole, color, 1.4)

        let flag = NSBezierPath()
        flag.move(to: NSPoint(x: 5.6, y: 14.6))
        flag.line(to: NSPoint(x: 13.8, y: 12.7))
        flag.line(to: NSPoint(x: 5.6, y: 10.6))
        flag.close()
        fill(flag, color)
    }

    private static func drawTurbine(_ color: NSColor) {
        for quadrant in 0..<4 {
            let blade = NSBezierPath(ovalIn: NSRect(x: 9 - 1.6, y: 9.2, width: 3.2, height: 7.4))
            var transform = AffineTransform.identity
            transform.translate(x: 9, y: 9)
            transform.rotate(byRadians: CGFloat(quadrant) * .pi / 2)
            transform.translate(x: -9, y: -9)
            blade.transform(using: transform)
            fill(blade, color)
        }
        fill(NSBezierPath(ovalIn: NSRect(x: 7.6, y: 7.6, width: 2.8, height: 2.8)), color)
    }

    private static func drawVPin(_ color: NSColor) {
        let vee = NSBezierPath()
        vee.move(to: NSPoint(x: 5.0, y: 14.8))
        vee.line(to: NSPoint(x: 9, y: 6.8))
        vee.line(to: NSPoint(x: 13.0, y: 14.8))
        stroke(vee, color, 1.8)

        let stem = NSBezierPath()
        stem.move(to: NSPoint(x: 9, y: 6.8))
        stem.line(to: NSPoint(x: 9, y: 4.2))
        stroke(stem, color, 1.6)
        arrowHead(color, tip: NSPoint(x: 9, y: 2.4), angle: -.pi / 2, length: 2.8)
    }

    private static func drawChevrons(_ color: NSColor) {
        for offset in [CGFloat(0), 3.4, 6.8] {
            let chevron = NSBezierPath()
            chevron.move(to: NSPoint(x: 4.2 + offset, y: 4.2))
            chevron.line(to: NSPoint(x: 9.2 + offset, y: 9))
            chevron.line(to: NSPoint(x: 4.2 + offset, y: 13.8))
            stroke(chevron, color, 1.7)
        }
    }

    private static func drawFeather(_ color: NSColor) {
        let leaf = NSBezierPath()
        leaf.move(to: NSPoint(x: 4.4, y: 2.8))
        leaf.curve(
            to: NSPoint(x: 13.9, y: 13.6),
            controlPoint1: NSPoint(x: 10.4, y: 4.4),
            controlPoint2: NSPoint(x: 12.4, y: 8.6)
        )
        leaf.curve(
            to: NSPoint(x: 4.4, y: 2.8),
            controlPoint1: NSPoint(x: 8.4, y: 10.6),
            controlPoint2: NSPoint(x: 6.0, y: 7.4)
        )
        stroke(leaf, color, 1.15)

        let spine = NSBezierPath()
        spine.move(to: NSPoint(x: 4.4, y: 2.8))
        spine.line(to: NSPoint(x: 13.9, y: 13.6))
        stroke(spine, color, 0.9)
    }

    private static func drawNeedle(_ color: NSColor) {
        let needle = NSBezierPath()
        needle.move(to: NSPoint(x: 9, y: 3.2))
        needle.line(to: NSPoint(x: 9, y: 14.8))
        stroke(needle, color, 1.5)
        fill(NSBezierPath(ovalIn: NSRect(x: 6.8, y: 6.8, width: 4.4, height: 4.4)), color)
    }

    private static func drawRingArrow(_ color: NSColor) {
        stroke(NSBezierPath(ovalIn: NSRect(x: 3.6, y: 3.6, width: 10.8, height: 10.8)), color, 1.2)
        let shaft = NSBezierPath()
        shaft.move(to: NSPoint(x: 6.0, y: 6.0))
        shaft.line(to: NSPoint(x: 11.0, y: 11.0))
        stroke(shaft, color, 1.4)
        arrowHead(color, tip: NSPoint(x: 14.6, y: 14.6), angle: .pi / 4, length: 3.6)
    }
}
