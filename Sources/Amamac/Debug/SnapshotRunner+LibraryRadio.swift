// Debug builds and tests only: Release builds compile this out.
#if DEBUG
import AmamacPlaylist
import AppKit

extension SnapshotRunner {
    /// Starts Library Radio and checks that it plays from its own list while the playlist stays as
    /// it was, keeps at most five played and ten upcoming songs, and repeats nothing over three
    /// skips. Captures the Radio page with the card as `internet-library-radio.png`.
    func checkLibraryRadio() async {
        let player = env.player
        let radio = env.libraryRadio
        let source = player.radioSource
        let playlistOrder = env.playlist.order, playlistActive = env.playlist.activeID
        func counts() -> (played: Int, upcoming: Int) { source.counts }
        func ids() -> [Int64] { source.model.items.compactMap(\.track.id) }

        await radio.start()
        await Snapshotter.waitUntil(timeout: 5) { player.currentTime > 0.2 && counts().upcoming == LibraryRadioController.upcomingCount }
        guard player.source === source, radio.isPlaying else {
            fail("library radio did not start: source \(player.source.kind), state \(player.state), "
                 + "track \(player.currentItem?.track.displayTitle ?? "none") at \(player.currentTime), "
                 + "list \(counts()), message \(radio.message ?? "none")")
        }
        guard env.playlist.order == playlistOrder, env.playlist.activeID == playlistActive else {
            fail("library radio changed the playlist")
        }
        // Every song that was ever in the radio's list; one coming back would be a repeat.
        var seen = ids()
        guard Set(seen).count == seen.count, counts().upcoming == LibraryRadioController.upcomingCount else {
            fail("library radio list: \(counts()), ids \(seen)")
        }
        for skip in 1...3 {
            let current = player.currentItem?.id
            let before = Set(ids())
            radio.skip()
            await Snapshotter.waitUntil(timeout: 3) {
                player.currentItem?.id != current && counts().upcoming == LibraryRadioController.upcomingCount
            }
            let now = ids(), shown = counts()
            guard shown.played <= LibraryRadioController.previousCount, shown.upcoming == LibraryRadioController.upcomingCount,
                  Set(now).count == now.count else { fail("library radio after skip \(skip): \(shown), ids \(now)") }
            let added = now.filter { !before.contains($0) }
            guard !added.contains(where: seen.contains) else { fail("library radio repeated a song: \(added) after \(seen)") }
            seen += added
        }

        let sources = window.mediaSources
        sources.open(category: .internet)
        if let internet = sources.page(for: .internet) as? InternetBrowserPage {
            _ = internet.open(.radio)
            try? await Task.sleep(for: .milliseconds(700))
            if let view = window.panes[.mediaSources]?.view {
                await Snapshotter.capture(view, to: output.appendingPathComponent("internet-library-radio.png"))
            }
        }
        if let view = window.panes[.playlist]?.view {
            await Snapshotter.capture(view, to: output.appendingPathComponent("playlist-playing-from-radio.png"))
        }

        radio.stop()
        guard !player.isActive, player.source === source else { fail("library radio did not stop") }
        player.returnToPlaylist()
        print("snapshot: library radio check passed (\(seen.count) songs, no repeats)")
    }
}
#endif
