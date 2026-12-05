import AmamacModels
import AmamacPlaylist
import Foundation

/// The player plays from one of three sources: the playlist, the Songs list (what the Songs applet
/// showed when a song was double-clicked) or Library Radio. Each has its own order, navigation and
/// "stop after"; the queue belongs to the playlist. Playing from Songs or the radio never changes
/// the playlist.
extension PlayerController {
    var sources: [PlaybackSource] { [playlistSource, songsSource, radioSource] }

    /// Follows queue, stop-after and order changes of whichever source is playing.
    func observeSources() {
        songsSource.navigator.progression = settings.songsPlayOrder.progression
        for source in sources {
            source.model.observe { [weak self, unowned source] change in
                guard let self, self.source === source else { return }
                switch change {
                case .queueChanged, .stopAfterChanged: self.updateUpcoming()
                default: break
                }
            }
            source.proxy.onChange { [weak self, unowned source] in
                guard let self, self.source === source else { return }
                self.updateUpcoming()
            }
        }
    }

    /// Plays a specific playlist item (double-click, Return) and makes the playlist the source.
    func play(_ id: PlaylistItemID, startAt position: TimeInterval = 0) {
        play(id, in: playlistSource, startAt: position)
    }

    /// Plays `id` from `source`; Next and the end of each track then carry on in that source.
    func play(_ id: PlaylistItemID, in source: PlaybackSource, startAt position: TimeInterval = 0) {
        guard let item = source.model.item(id) else { return }
        userChangedPlayback()
        failedItems.remove(id)
        consecutiveErrors = 0
        finishSession(reachedEnd: false)
        select(source)
        navigator.commitAdvance(to: id)
        start(item, at: position)
    }

    /// Plays the Songs list as shown, from `index` on. `state` is what the list showed, so a
    /// relaunch can rebuild it.
    func playSongs(_ items: [PlaylistItem], startAt index: Int, state: SongListState, position: TimeInterval = 0) {
        guard items.indices.contains(index) else { return }
        songsListState = state
        songsSource.load(items, active: nil)
        play(items[index].id, in: songsSource, startAt: position)
    }

    /// Shuffle and Repeat of the Songs list; they apply at once, also while the list plays.
    func setSongsPlayOrder(_ order: SongPlayOrder) {
        settings.songsPlayOrder = order
        songsSource.navigator.progression = order.progression
        if source === songsSource { updateUpcoming() }
    }

    /// Makes the playlist the source again. While something plays, the playlist's active (or
    /// first) item starts; otherwise Play will start it.
    func returnToPlaylist() {
        guard source !== playlistSource else { return }
        let playlist = playlistSource
        let target = playlist.model.activeID.flatMap { playlist.model.contains($0) ? $0 : nil }
            ?? playlist.navigator.nextIgnoringStopAfter()
        if isActive, let target {
            play(target, in: playlist)
            return
        }
        if isActive { stop() }
        select(playlist)
        emit(.trackChanged)
    }

    /// Updates a collection track in every source (statistics, tag edits, moved files).
    func updateTrack(id trackId: Int64, _ transform: (inout PlaylistItem) -> Void) {
        for source in sources { source.model.updateTrack(id: trackId, transform) }
    }
}
