import AmamacDatabase
import AmamacPlaylist
import AppKit

/// The Songs column browser: Genres › Artists › Albums side by side, as in iTunes. A genre
/// narrows the artists and albums, an artist narrows the albums; double-clicking plays the songs
/// the selection shows.
final class SongsBrowserView {
    let view = NSSplitView()
    private let model: SongsListModel
    private let genres = SongsBrowserColumn(level: .genre, title: "Genres")
    private let artists = SongsBrowserColumn(level: SongList.artistLevel, title: "Artists")
    private let albums = SongsBrowserColumn(level: .album, title: "Albums")

    init(model: SongsListModel, onPlay: @escaping () -> Void) {
        self.model = model
        view.isVertical = true
        view.dividerStyle = .thin
        view.identifier = NSUserInterfaceItemIdentifier("songsBrowser")
        for column in [genres, artists, albums] {
            view.addArrangedSubview(column.scrollView)
            column.scrollView.widthAnchor.constraint(greaterThanOrEqualToConstant: 80).isActive = true
            column.onPlay = { [weak model] in model?.whenLoaded(onPlay) }
        }
        genres.onSelect = { [weak model] key in model?.select(.genre, key: key) }
        artists.onSelect = { [weak model] key in model?.select(SongList.artistLevel, key: key) }
        albums.onSelect = { [weak model] key in model?.select(.album, key: key) }
    }

    /// Equal widths once the split view has its size.
    func distribute() {
        let width = view.bounds.width
        guard width > 0 else { return }
        let third = (width - 2 * view.dividerThickness) / 3
        view.setPosition(third, ofDividerAt: 0)
        view.setPosition(2 * third + view.dividerThickness, ofDividerAt: 1)
    }

    func update() {
        let state = model.state
        genres.update(model.genres, selected: state.genre)
        artists.update(model.artists, selected: state.artist)
        albums.update(model.albums, selected: state.album)
    }
}
