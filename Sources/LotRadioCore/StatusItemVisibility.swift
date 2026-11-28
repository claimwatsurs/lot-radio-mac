import CoreGraphics

/// Decides whether the menu-bar button is actually on a screen.
/// A crowded menu bar or a notch can leave the process running with nothing to click.
public enum StatusItemVisibility: Sendable {
    public static func isOnScreen(
        isVisible: Bool,
        occlusionVisible: Bool,
        frame: CGRect,
        screens: [CGRect],
        menuBarSideAreas: [CGRect] = []
    ) -> Bool {
        guard isVisible, occlusionVisible else { return false }
        let area = frame.width * frame.height
        guard area > 1 else { return false }
        let visibleArea = screens.reduce(CGFloat(0)) { partial, screen in
            partial + intersectionArea(frame, screen)
        }
        guard visibleArea / area > 0.5 else { return false }
        if menuBarSideAreas.isEmpty { return true }
        let besideNotch = menuBarSideAreas.reduce(CGFloat(0)) { partial, side in
            partial + intersectionArea(frame, side)
        }
        return besideNotch / area > 0.5
    }

    /// Open a window when the button is missing or not on a screen.
    public static func shouldOpenPlayer(buttonFound: Bool, buttonOnScreen: Bool) -> Bool {
        !buttonFound || !buttonOnScreen
    }

    /// Finder and `open LotRadio.app` should reveal the player while the process is already running.
    public static func shouldRevealOnReopen(hasVisibleWindows: Bool) -> Bool {
        _ = hasVisibleWindows
        return true
    }

    private static func intersectionArea(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let rect = a.intersection(b)
        guard !rect.isNull, !rect.isInfinite, rect.width > 0, rect.height > 0 else { return 0 }
        return rect.width * rect.height
    }
}
