import CoreGraphics

/// Decides whether a saved mini-player frame is still on a screen, and where to put it when it is not.
public enum MiniPlayerFrameClamp {
    /// A frame is kept only when more than half of its area lies on a visible screen.
    public static let minimumVisibleFraction: CGFloat = 0.5

    public static func restored(saved: CGRect, visibleScreens: [CGRect], mainVisibleFrame: CGRect) -> CGRect {
        if mostlyOnScreen(saved, screens: visibleScreens) {
            return saved
        }
        return centered(size: saved.size, on: mainVisibleFrame)
    }

    public static func mostlyOnScreen(
        _ frame: CGRect,
        screens: [CGRect],
        fraction: CGFloat = minimumVisibleFraction
    ) -> Bool {
        let area = frame.width * frame.height
        guard area > 0, fraction > 0 else { return false }
        let pieces = screens.map { $0.intersection(frame) }.filter(isUsable)
        return unionArea(of: pieces) / area > fraction
    }

    /// Centers `size` on `screen`, shrinking it so the window stays inside that screen.
    public static func centered(size: CGSize, on screen: CGRect) -> CGRect {
        let width = min(max(size.width, 0), max(screen.width, 0))
        let height = min(max(size.height, 0), max(screen.height, 0))
        return CGRect(
            x: screen.midX - width / 2,
            y: screen.midY - height / 2,
            width: width,
            height: height
        )
    }

    private static func isUsable(_ rect: CGRect) -> Bool {
        !rect.isNull && !rect.isInfinite && rect.width > 0 && rect.height > 0
    }

    /// Area of the union, so overlapping screens are not counted twice.
    static func unionArea(of rects: [CGRect]) -> CGFloat {
        let rects = rects.filter(isUsable)
        guard !rects.isEmpty else { return 0 }
        var ys = Set<CGFloat>()
        for rect in rects {
            ys.insert(rect.minY)
            ys.insert(rect.maxY)
        }
        let bands = ys.sorted()
        var area: CGFloat = 0
        for index in 0..<(bands.count - 1) {
            let y0 = bands[index]
            let y1 = bands[index + 1]
            let height = y1 - y0
            guard height > 0 else { continue }
            let mid = (y0 + y1) / 2
            var intervals: [(CGFloat, CGFloat)] = []
            for rect in rects where rect.minY <= mid && rect.maxY >= mid {
                intervals.append((rect.minX, rect.maxX))
            }
            area += height * mergedLength(intervals)
        }
        return area
    }

    private static func mergedLength(_ intervals: [(CGFloat, CGFloat)]) -> CGFloat {
        let sorted = intervals.sorted { $0.0 < $1.0 }
        var length: CGFloat = 0
        var current: (CGFloat, CGFloat)?
        for interval in sorted {
            if var span = current {
                if interval.0 <= span.1 {
                    span.1 = max(span.1, interval.1)
                    current = span
                } else {
                    length += span.1 - span.0
                    current = interval
                }
            } else {
                current = interval
            }
        }
        if let span = current {
            length += span.1 - span.0
        }
        return length
    }
}

/// Tab changes only on a clearly horizontal drag, so Schedule can scroll vertically.
public enum TabSwipe {
    public static func tabDelta(width: CGFloat, height: CGFloat) -> Int? {
        guard abs(width) >= 64, abs(width) > abs(height) * 2 else { return nil }
        return width < 0 ? 1 : -1
    }
}
