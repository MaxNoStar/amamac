import AppKit

/// The applet's root view; reports its first layout so the browser can share its width evenly.
final class SongsAppletView: NSView {
    var onLayout: (() -> Void)?

    override func layout() {
        super.layout()
        onLayout?()
    }
}
