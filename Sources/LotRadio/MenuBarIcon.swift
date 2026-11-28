import AppKit
import SwiftUI

enum MenuBarIcon {
    /// Template menu-bar image drawn in code so the app does not ship a copied third-party asset.
    static func image(isPlaying: Bool) -> NSImage {
        if let bundled = bundledTemplate() {
            return bundled
        }
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let mid = CGPoint(x: rect.midX, y: rect.midY)
            let stem = NSBezierPath()
            stem.lineWidth = 1.6
            stem.lineCapStyle = .round
            stem.move(to: CGPoint(x: mid.x, y: rect.minY + 2.5))
            stem.line(to: CGPoint(x: mid.x, y: mid.y + 1.5))
            NSColor.black.setStroke()
            stem.stroke()

            let knob = NSBezierPath(ovalIn: NSRect(x: mid.x - 1.6, y: mid.y, width: 3.2, height: 3.2))
            NSColor.black.setFill()
            knob.fill()

            // Two arcs suggesting a broadcast.
            for (inset, start, end) in [(4.2, 200.0, 340.0), (7.2, 205.0, 335.0)] {
                let path = NSBezierPath()
                path.lineWidth = 1.4
                path.lineCapStyle = .round
                path.appendArc(
                    withCenter: mid,
                    radius: inset,
                    startAngle: start,
                    endAngle: end
                )
                NSColor.black.setStroke()
                path.stroke()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Extra template ring drawn over the antenna while audio is playing.
    static func liveMark() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let path = NSBezierPath()
            path.lineWidth = 1.3
            path.appendArc(
                withCenter: CGPoint(x: rect.midX, y: rect.midY - 1),
                radius: 7.2,
                startAngle: 200,
                endAngle: 340
            )
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func bundledTemplate() -> NSImage? {
        let names = ["MenuBarIcon", "MenuBarIconTemplate"]
        for name in names {
            if let url = Bundle.main.url(forResource: name, withExtension: "png"),
               let image = NSImage(contentsOf: url) {
                image.isTemplate = true
                return image
            }
        }
        return nil
    }
}

struct MenuBarLabel: View {
    let isPlaying: Bool
    @State private var pulse = false

    var body: some View {
        ZStack {
            Image(nsImage: MenuBarIcon.image(isPlaying: false))
                .renderingMode(.template)
            if isPlaying {
                Image(nsImage: MenuBarIcon.liveMark())
                    .renderingMode(.template)
                    .scaleEffect(pulse ? 1.12 : 0.82)
                    .opacity(pulse ? 1 : 0.35)
            }
        }
        .opacity(isPlaying ? 1 : 0.85)
        .animation(
            isPlaying ? .easeInOut(duration: 1.05).repeatForever(autoreverses: true) : .easeOut(duration: 0.2),
            value: pulse
        )
        .onAppear { pulse = isPlaying }
        .onChange(of: isPlaying) { _, playing in
            pulse = playing
        }
        .accessibilityLabel(isPlaying ? "Lot Radio, on air" : "Lot Radio")
    }
}
