// Debug builds and tests only: Release builds compile this out.
#if DEBUG
import AmamacPlaylist
import AppKit

extension SnapshotRunner {
    /// Shows the Songs applet alone and checks that it lists every fixture track, sorts, searches
    /// and narrows by genre; that playing from it leaves the playlist as it was while Next follows
    /// the list; and that Shuffle applies at once. Captures `context-songs.png` and the playlist
    /// pane with its "Playing from Songs" banner.
    func checkSongs() async {
        let player = env.player
        let context = window.context
        let kinds = context.enabledKinds
        let savedList = env.settings.songsList, savedOrder = env.settings.songsPlayOrder
        context.setEnabled([.songs])
        guard let songs = context.applet(.songs) as? SongsAppletController else { fail("no songs applet") }
        let model = songs.model
        func loaded() async {
            await withCheckedContinuation { done in model.whenLoaded { done.resume() } }
        }
        await Snapshotter.waitUntil(timeout: 5) { model.hasLoaded }
        let total = (try? await env.database.tracks().count) ?? 0
        guard total > 1, model.items.count == total, songs.table.table.numberOfRows == total else {
            fail("songs lists \(model.items.count) rows (table \(songs.table.table.numberOfRows)), collection has \(total)")
        }

        model.setSort(PlaylistSortLevel(column: .artist, ascending: false))
        await loaded()
        let artists = model.items.map(\.track.artistSort)
        guard artists == artists.sorted(by: >) else { fail("songs are not sorted by artist, descending") }

        guard let genre = model.genres.first else { fail("songs browser lists no genres") }
        model.select(.genre, key: genre.key)
        await loaded()
        guard model.items.count == genre.trackCount, model.items.allSatisfy({ $0.track.genre == genre.name }) else {
            fail("genre \(genre.name) shows \(model.items.count) songs, expected \(genre.trackCount)")
        }
        model.select(.genre, key: nil)
        let word = model.items.first?.track.album ?? ""
        model.setSearch(word)
        await loaded()
        guard !model.items.isEmpty, model.items.count <= total else { fail("search \(word) found \(model.items.count) songs") }
        model.setSearch("")
        model.setSort(PlaylistSortLevel(column: .title))
        await loaded()

        // Double-click the second row: Songs plays, the playlist stays as it was.
        let playlistOrder = env.playlist.order, playlistActive = env.playlist.activeID
        model.playOrder = SongPlayOrder()
        let rows = songs.table.shownItems
        songs.table.play(from: 1)
        await Snapshotter.waitUntil(timeout: 5) { player.currentTime > 0.3 }
        guard player.source === player.songsSource, player.currentItem?.track.id == rows[1].track.id else {
            fail("songs did not play the clicked row")
        }
        guard env.playlist.order == playlistOrder, env.playlist.activeID == playlistActive else {
            fail("playing from songs changed the playlist")
        }
        player.next()
        await Snapshotter.waitUntil(timeout: 3) { player.currentItem?.track.id == rows[2].track.id && player.currentTime > 0.1 }
        guard player.currentItem?.track.id == rows[2].track.id, player.source === player.songsSource else {
            fail("Next did not follow the songs list")
        }
        model.playOrder.shuffle = true
        guard player.songsSource.navigator.progression == .randomTracks else { fail("Shuffle did not apply") }
        model.playOrder.repeat = .one
        guard player.songsSource.navigator.progression == .repeatTrack else { fail("Repeat One did not apply") }
        model.playOrder = SongPlayOrder()

        songs.revealPlaying()
        try? await Task.sleep(for: .milliseconds(400))
        if let column = context.appletColumn {
            await Snapshotter.capture(column, to: output.appendingPathComponent("context-songs.png"))
        }
        if let view = window.panes[.playlist]?.view {
            await Snapshotter.capture(view, to: output.appendingPathComponent("playlist-playing-from-songs.png"))
        }

        player.returnToPlaylist()
        guard player.source === player.playlistSource else { fail("Back to Playlist did not switch the source") }
        player.stop()
        env.settings.songsList = savedList
        env.settings.songsPlayOrder = savedOrder
        player.setSongsPlayOrder(savedOrder)
        context.setEnabled(kinds)
        print("snapshot: songs check passed")
    }
}
#endif
