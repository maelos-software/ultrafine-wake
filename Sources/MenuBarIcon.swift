import AppKit

/// A monitor that goes from dim to bright, or one with an exclamation mark when something is wrong.
enum MenuBarIcon {
    static func image(needsAttention: Bool, description: String) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.set()
            let screen = pill(x: 1.75, y: 2.75, width: 14.5, height: 10.5, radius: 2.2)
            screen.lineWidth = 1.5
            screen.stroke()
            pill(x: 5.4, y: 15.2, width: 7.2, height: 1.6, radius: 0.8).fill()

            if needsAttention {
                pill(x: 8.1, y: 4.9, width: 1.8, height: 3.7, radius: 0.9).fill()
                pill(x: 7.95, y: 9.55, width: 2.1, height: 2.1, radius: 1.05).fill()
            } else {
                screen.addClip()
                let bright = NSBezierPath()
                bright.move(to: NSPoint(x: 11.4, y: 2.75))
                for point in [(16.25, 2.75), (16.25, 13.25), (6.6, 13.25)] {
                    bright.line(to: NSPoint(x: point.0, y: point.1))
                }
                bright.fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = description
        return image
    }

    private static func pill(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, radius: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: width, height: height), xRadius: radius, yRadius: radius)
    }
}
