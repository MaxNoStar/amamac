import AmamacDatabase
import AmamacDynamic
import AmamacModels
import AmamacPlaylist
import Foundation

/// Library Radio: the whole collection at random, endlessly, from a source of its own, so the
/// playlist is never touched. A few played songs stay for Previous and ten follow the current one;
/// nothing repeats until the whole library has had its turn, also across relaunches.
@MainActor
@Observable
final class LibraryRadioController {
    static let previousCount = 5
    static let upcomingCount = 10

    private(set) var isStarting = false
    private(set) var message: String?

    @ObservationIgnored private unowned let env: AppEnvironment
    @ObservationIgnored private let store: LibraryRadioStore
    @ObservationIgnored private var cycle: RadioCycle
    @ObservationIgnored private var pool: [Int64]?
    @ObservationIgnored private var maintaining = false
    @ObservationIgnored private var maintainAgain = false

    init(env: AppEnvironment) {
        self.env = env
        store = LibraryRadioStore(database: env.database)
        cycle = store.loadCycle()
        env.player.addListener { [weak self] event in
            if event == .trackChanged { self?.maintain() }
        }
        NotificationCenter.default.addObserver(forName: AppEnvironment.collectionChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pool = nil }
        }
    }

    private var player: PlayerController { env.player }
    var source: PlaybackSource { player.radioSource }
    /// The radio is the player's source (it may be paused or stopped).
    var isSelected: Bool { player.source === source }
    var isPlaying: Bool { isSelected && player.isActive }

    /// The song playing and the next few, for the Radio page.
    var nowPlaying: PlaylistItem? { isSelected ? player.currentItem : nil }
    var upNext: [PlaylistItem] {
        guard isSelected, let index = source.model.activeIndex else { return [] }
        return Array(source.model.items.dropFirst(index + 1).prefix(3))
    }

    // MARK: Control

    /// Starts the radio with a fresh random pick.
    func start() async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        message = nil
        let items = await pick(Self.upcomingCount + 1, avoiding: [])
        guard let first = items.first else {
            message = "There are no songs in your collection to play."
            return
        }
        source.load(items, active: nil)
        player.play(first.id, in: source)
    }

    /// Carries on when the radio is selected but stopped; starts it otherwise.
    func play() async {
        if isSelected, player.currentItem != nil {
            if !player.isActive { player.playPause() }
            return
        }
        await start()
    }

    func stop() {
        guard isPlaying else { return }
        player.stop()
    }

    func skip() {
        guard isPlaying else { return }
        player.next()
    }

    /// Rebuilds the radio's list after a relaunch and carries on with the song that was playing.
    func resume(trackIDs: [Int64], current: Int64, position: Double) async {
        let tracks = (try? await env.database.tracks(ids: trackIDs)) ?? []
        let byId = Dictionary(tracks.compactMap { t in t.track.id.map { ($0, t) } }, uniquingKeysWith: { a, _ in a })
        let items = trackIDs.compactMap { byId[$0]?.playlistItem() }
        guard let item = items.first(where: { $0.track.id == current }) else {
            await start()
            return
        }
        source.load(items, active: nil)
        player.play(item.id, in: source, startAt: position)
    }

    // MARK: The window

    /// Keeps `previousCount` played songs and `upcomingCount` coming up.
    private func maintain() {
        guard isSelected else { return }
        guard !maintaining else {
            maintainAgain = true
            return
        }
        maintaining = true
        Task {
            defer {
                maintaining = false
                if maintainAgain {
                    maintainAgain = false
                    maintain()
                }
            }
            let model = source.model
            let window = DynamicWindow.plan(count: model.count, activeIndex: model.activeIndex,
                                            previous: Self.previousCount, upcoming: Self.upcomingCount)
            if window.trimFront > 0 { model.remove(Set(model.order.prefix(window.trimFront))) }
            guard window.add > 0 else { return }
            let existing = Set(model.items.compactMap(\.track.id))
            let items = await pick(window.add, avoiding: existing)
            guard isSelected else { return }
            model.append(items)
        }
    }

    /// `count` random collection songs this round has not played, saving the round.
    private func pick(_ count: Int, avoiding: Set<Int64>) async -> [PlaylistItem] {
        if pool == nil {
            // Only folders that are connected; with no folders set up, every track.
            let folders = env.collectionFolders.map(\.path)
            let roots = folders.isEmpty ? nil : folders.filter { FileManager.default.fileExists(atPath: $0) }
            pool = try? await store.pool(roots: roots)
        }
        guard let pool, !pool.isEmpty else { return [] }
        var rng = SystemRandomNumberGenerator()
        let ids = cycle.pick(count, from: pool, avoiding: avoiding, rng: &rng)
        try? await store.saveCycle(cycle)
        let tracks = (try? await env.database.tracks(ids: ids)) ?? []
        let byId = Dictionary(tracks.compactMap { t in t.track.id.map { ($0, t) } }, uniquingKeysWith: { a, _ in a })
        return ids.compactMap { byId[$0]?.playlistItem() }
    }
}
