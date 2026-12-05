import AppKit

/// The Songs table; Return plays the selected song.
final class SongsTableView: NSTableView {
    var onReturn: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 36, 76: onReturn?()
        default: super.keyDown(with: event)
        }
    }
}
