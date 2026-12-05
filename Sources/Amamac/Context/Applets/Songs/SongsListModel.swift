import AmamacDatabase
import AmamacModels
import AmamacPlaylist
import Foundation

/// The Songs applet's data: the browser lists and the songs for the remembered selection, search
/// and sort. Reloads (at most once a second) when the collection or play statistics change, and
/// only while the applet is on screen.
@MainActor
@Observable
final class SongsListModel {
    private(set) var state: SongListState
    private(set) var genres: [CollectionGroup] = []
    private(set) var artists: [CollectionGroup] = []
    private(set) var albums: [CollectionGroup] = []
    private(set) var items: [PlaylistItem] = []
    private(set) var hasLoaded = false
    var playOrder: SongPlayOrder {
        didSet { env.player.setSongsPlayOrder(playOrder) }
    }
    var showBrowser: Bool {
        didSet {
            env.settings.songsShowBrowser = showBrowser
            onShowBrowserChanged?(showBrowser)
        }
    }

    /// Called after each load, for the AppKit lists.
    @ObservationIgnored var onLoad: (() -> Void)?
    @ObservationIgnored var onShowBrowserChanged: ((Bool) -> Void)?
    @ObservationIgnored private unowned let env: AppEnvironment
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var reloadScheduled = false
    @ObservationIgnored private var isActive = false
    @ObservationIgnored private var isStale = true
    @ObservationIgnored private var afterLoad: [() -> Void] = []

    init(env: AppEnvironment) {
        self.env = env
        state = env.settings.songsList
        playOrder = env.settings.songsPlayOrder
        showBrowser = env.settings.songsShowBrowser
        NotificationCenter.default.addObserver(forName: AppEnvironment.collectionChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleReload() }
        }
        observeStatistics()
    }

    // MARK: Changes

    func setActive(_ active: Bool) {
        isActive = active
        if active && isStale { reload() }
    }

    /// A browser selection: a genre clears the artist and album, an artist clears the album.
    func select(_ level: CollectionLevel, key: String?) {
        update { state in
            switch level {
            case .genre:
                state.genre = key
                state.artist = nil
                state.album = nil
            case .album:
                state.album = key
            default:
                state.artist = key
                state.album = nil
            }
        }
    }

    func setSearch(_ text: String) {
        guard text != state.search else { return }
        update { $0.search = text }
    }

    /// nil: album order (album artist › album › disc › track).
    func setSort(_ sort: PlaylistSortLevel?) {
        guard sort != state.sort else { return }
        update { $0.sort = sort }
    }

    private func update(_ change: (inout SongListState) -> Void) {
        change(&state)
        env.settings.songsList = state
        reload()
    }

    // MARK: Playing

    /// Plays the list as shown from `index` on; the playlist is left alone.
    func play(from index: Int) {
        env.player.playSongs(items, startAt: index, state: state)
    }

    /// Runs `action` once the list shows the latest selection (a double-click in the browser
    /// arrives while its single click is still loading).
    func whenLoaded(_ action: @escaping () -> Void) {
        if loadTask == nil { action() } else { afterLoad.append(action) }
    }

    /// How many songs the list shows and how long they play, as "1,204 songs, 3 days, 2 hours".
    var summary: String {
        let count = items.count
        let seconds = items.reduce(0) { $0 + $1.duration }
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.allowedUnits = seconds >= 86_400 ? [.day, .hour] : seconds >= 3_600 ? [.hour, .minute] : [.minute, .second]
        formatter.maximumUnitCount = 2
        let time = formatter.string(from: seconds) ?? ""
        return "\(count.formatted()) \(count == 1 ? "song" : "songs")" + (count > 0 && !time.isEmpty ? ", \(time)" : "")
    }

    // MARK: Loading

    private func scheduleReload() {
        guard !reloadScheduled else { return }
        reloadScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.reloadScheduled = false
            self?.reload()
        }
    }

    func reload() {
        guard isActive else {
            isStale = true
            return
        }
        isStale = false
        loadTask?.cancel()
        let state = self.state, database = env.database
        loadTask = Task {
            let browse = try? await SongList.browse(state, database: database)
            guard !Task.isCancelled else { return }
            loadTask = nil
            if let browse { apply(browse) }
            let actions = afterLoad
            afterLoad = []
            for action in actions { action() }
        }
    }

    private func apply(_ browse: SongBrowse) {
        genres = browse.genres
        artists = browse.artists
        albums = browse.albums
        items = browse.items
        if browse.state != state {
            state = browse.state
            env.settings.songsList = state
        }
        hasLoaded = true
        onLoad?()
    }

    /// Play counts and ratings change without a collection notice when a track finishes.
    private func observeStatistics() {
        withObservationTracking {
            _ = env.player.statisticsRevision
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.scheduleReload()
                self?.observeStatistics()
            }
        }
    }
}
