import AppKit
import SwiftUI

/// The Songs applet: every song in the collection in one sortable list, as in iTunes, with a
/// Genre/Artist/Album browser above it. Double-clicking a song plays the list from there and
/// leaves the playlist alone.
final class SongsAppletController: Applet {
    let kind = AppletKind.songs
    let contentView: NSView
    let model: SongsListModel
    let table: SongsTableController
    private let browser: SongsBrowserView
    private let split = NSSplitView()
    private var distributed = false
    private static let browserHeight: CGFloat = 150

    init(env: AppEnvironment) {
        let model = SongsListModel(env: env)
        self.model = model
        let table = SongsTableController(env: env, model: model)
        self.table = table
        browser = SongsBrowserView(model: model) { [weak model] in model?.play(from: 0) }
        let root = SongsAppletView()
        root.identifier = NSUserInterfaceItemIdentifier("songsApplet")
        contentView = root

        let bar = NSHostingView(rootView: SongsBar(model: model))
        bar.sizingOptions = [.intrinsicContentSize]
        bar.setContentHuggingPriority(.required, for: .vertical)
        bar.setContentCompressionResistancePriority(.required, for: .vertical)
        split.isVertical = false
        split.dividerStyle = .thin
        split.addArrangedSubview(browser.view)
        split.addArrangedSubview(table.scrollView)
        split.setHoldingPriority(.defaultLow + 10, forSubviewAt: 0)
        split.setHoldingPriority(.defaultLow, forSubviewAt: 1)
        browser.view.isHidden = !model.showBrowser
        let separator = NSBox()
        separator.boxType = .separator
        for v in [bar, separator, split] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(v)
        }
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: root.topAnchor),
            bar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            separator.topAnchor.constraint(equalTo: bar.bottomAnchor),
            separator.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            split.topAnchor.constraint(equalTo: separator.bottomAnchor),
            split.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            split.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            split.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            browser.view.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
            table.scrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 100),
        ])

        model.onLoad = { [weak self] in
            self?.table.reload()
            self?.browser.update()
        }
        model.onShowBrowserChanged = { [weak self, weak root] show in
            self?.browser.view.isHidden = !show
            root?.needsLayout = true
        }
        root.onLayout = { [weak self] in
            guard let self, !self.distributed, !self.browser.view.isHidden,
                  self.split.bounds.width > 0, self.split.bounds.height > 200 else { return }
            self.distributed = true
            // The split views lay out their children after this, so size them once that is done.
            DispatchQueue.main.async { [weak self] in self?.sizeBrowser() }
        }
    }

    /// About seven browser rows, but never more than a third of the applet; the three lists
    /// share the width evenly.
    private func sizeBrowser() {
        split.setPosition(min(Self.browserHeight, (split.bounds.height / 3).rounded()), ofDividerAt: 0)
        split.layoutSubtreeIfNeeded()
        browser.distribute()
    }

    func setActive(_ active: Bool) { model.setActive(active) }

    func makeConfigurationView() -> AnyView? { AnyView(SongsAppletSettings(model: model)) }

    /// Scrolls to the playing song once the list has loaded.
    func revealPlaying() {
        model.whenLoaded { [weak self] in self?.table.revealPlaying() }
    }
}
