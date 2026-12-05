import AmamacModels
import AmamacPlaylist
import Foundation

/// Saves the playlist, queue and position shortly after each change and restores them at launch.
@MainActor
final class SessionController {
    private unowned let env: AppEnvironment
    private var saveScheduled = false

    init(env: AppEnvironment) { self.env = env }

    func observe() {
        env.playlist.observe { [weak self] _ in self?.scheduleSave() }
        env.player.addListener { [weak self] event in
            if event == .trackChanged || event == .stateChanged { self?.scheduleSave() }
        }
    }

    private func scheduleSave() {
        guard !saveScheduled else { return }
        saveScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.saveScheduled = false
            self?.save()
        }
    }

    func save() {
        let player = env.player
        let fromPlaylist = player.source === player.playlistSource
        let session = PlaylistLoader.Session(model: env.playlist,
                                             position: fromPlaylist && player.isActive ? player.currentTime : nil,
                                             wasPlaying: player.state == .playing || player.state == .buffering,
                                             resume: fromPlaylist ? nil : resumePoint())
        try? PlaylistLoader.saveSession(session, database: env.database)
    }

    /// The Songs list or radio track that was playing, and where.
    private func resumePoint() -> PlaybackResume? {
        let player = env.player
        guard let trackID = player.currentItem?.track.id else { return nil }
        let position = player.isActive ? player.currentTime : nil
        switch player.source.kind {
        case .playlist:
            return nil
        case .songs:
            return PlaybackResume(source: .songs, trackID: trackID, position: position, songList: player.songsListState)
        case .libraryRadio:
            return PlaybackResume(source: .libraryRadio, trackID: trackID, position: position,
                                  trackIDs: player.radioSource.model.items.compactMap(\.track.id))
        }
    }

    /// Restores the saved playlist and, with "resume playback", what was playing; then calls
    /// `completion` (also when there was nothing to restore).
    func restore(then completion: @escaping () -> Void = {}) {
        guard let session = PlaylistLoader.loadSession(database: env.database) else {
            completion()
            return
        }
        let database = env.database
        Task {
            defer { completion() }
            if !session.entries.isEmpty {
                let items = await PlaylistLoader.items(for: session, database: database)
                env.playlist.restore(items: items, activeID: session.activeID.map(PlaylistItemID.init(rawValue:)),
                                     queue: session.queue.map(PlaylistItemID.init(rawValue:)),
                                     stopAfterID: session.stopAfterID.map(PlaylistItemID.init(rawValue:)))
            }
            if env.settings.bool(AppSettings.Key.resumePlayback), session.wasPlaying {
                if let point = session.resume {
                    await resume(point)
                } else if let active = env.playlist.activeID {
                    env.player.play(active, startAt: session.position ?? 0)
                }
            }
            env.router?.showActiveTrack()
            env.dynamicMode.resumeIfNeeded()
        }
    }

    /// Rebuilds the Songs list or the radio's list and plays the saved track from where it was.
    private func resume(_ point: PlaybackResume) async {
        switch point.source {
        case .playlist:
            return
        case .songs:
            let state = point.songList ?? env.settings.songsList
            guard let items = try? await SongList.load(state, database: env.database),
                  let index = items.firstIndex(where: { $0.track.id == point.trackID }) else { return }
            env.player.playSongs(items, startAt: index, state: state, position: point.position ?? 0)
        case .libraryRadio:
            await env.libraryRadio.resume(trackIDs: point.trackIDs ?? [], current: point.trackID, position: point.position ?? 0)
        }
    }
}
