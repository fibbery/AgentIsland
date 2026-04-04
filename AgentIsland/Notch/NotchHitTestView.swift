import AppKit

/// An NSView subclass that handles hit testing for mouse events on the notch area.
/// Events that fall outside the active notch/panel rect are passed through to
/// windows underneath.
final class NotchHitTestView: NSView {
    weak var panelManager: NotchPanelManager?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let window, let manager = panelManager else { return nil }
        let screenPoint = window.convertPoint(toScreen: convert(point, to: nil))
        let activeRect = manager.isExpanded ? manager.panelRect : manager.notchRect
        guard activeRect.contains(screenPoint) else { return nil }
        return super.hitTest(point)
    }
}
