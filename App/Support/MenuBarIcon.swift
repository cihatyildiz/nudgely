import AppKit

/// The menu bar glyph: a small calendar page with today's date on it.
/// It's a template image, so macOS tints it for light and dark menu bars.
/// When a meeting starts within five minutes, the page fills in so it stands out.
enum MenuBarIcon {
    private static var cache: [String: NSImage] = [:]

    static func image(day: Int, urgent: Bool) -> NSImage {
        let key = "\(day)-\(urgent)"
        if let cached = cache[key] { return cached }
        let size = NSSize(width: 18, height: 16)
        let image = NSImage(size: size, flipped: false) { rect in
            let page = NSRect(x: 1, y: 0.5, width: rect.width - 2, height: rect.height - 2)
            let shape = NSBezierPath(roundedRect: page, xRadius: 3, yRadius: 3)
            NSColor.black.setFill()
            NSColor.black.setStroke()

            let label = "\(day)" as NSString
            let font = NSFont.monospacedDigitSystemFont(ofSize: day >= 10 ? 9 : 10, weight: .bold)
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
            let textSize = label.size(withAttributes: attributes)
            let textOrigin = NSPoint(x: page.midX - textSize.width / 2, y: page.minY + (page.height - 3 - textSize.height) / 2)

            if urgent {
                // Filled page with the number cut out of it.
                shape.fill()
                NSGraphicsContext.current?.compositingOperation = .destinationOut
                label.draw(at: textOrigin, withAttributes: attributes)
                NSGraphicsContext.current?.compositingOperation = .sourceOver
            } else {
                shape.lineWidth = 1.2
                shape.stroke()
                // The page's top binding strip.
                let strip = NSBezierPath(rect: NSRect(x: page.minX, y: page.maxY - 3, width: page.width, height: 3))
                strip.fill()
                label.draw(at: textOrigin, withAttributes: attributes)
            }
            // Two binding rings above the page.
            for x in [page.minX + 4, page.maxX - 5] {
                NSBezierPath(roundedRect: NSRect(x: x, y: page.maxY - 1, width: 1.5, height: 2.5), xRadius: 0.75, yRadius: 0.75).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Calendar, day \(day)"
        cache[key] = image
        return image
    }

    /// A Time Timer-style disc: the filled wedge is the time left, and it shrinks clockwise
    /// toward 12 o'clock. `fraction` is 1 for a full disc and 0 for an empty ring.
    static func disc(fraction: Double) -> NSImage {
        let steps = 60
        let step = Int((min(1, max(0, fraction)) * Double(steps)).rounded())
        let key = "disc-\(step)"
        if let cached = cache[key] { return cached }
        let size = NSSize(width: 16, height: 16)
        let image = NSImage(size: size, flipped: false) { rect in
            let ring = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            NSColor.black.setStroke()
            NSColor.black.setFill()
            ring.lineWidth = 1.3
            ring.stroke()
            if step > 0 {
                let center = NSPoint(x: rect.midX, y: rect.midY)
                let wedge = NSBezierPath()
                wedge.move(to: center)
                // From 12 o'clock, counter-clockwise by the time left (AppKit angles run counter-clockwise).
                let sweep = 360 * Double(step) / Double(steps)
                wedge.appendArc(withCenter: center, radius: rect.width / 2 - 3, startAngle: 90, endAngle: 90 + sweep, clockwise: false)
                wedge.close()
                wedge.fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Time left"
        cache[key] = image
        return image
    }
}
