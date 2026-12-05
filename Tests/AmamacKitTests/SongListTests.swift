import Foundation
import GRDB
import Testing
@testable import AmamacBase
@testable import AmamacDatabase
@testable import AmamacModels
@testable import AmamacPlaylist
@testable import AmamacTestSupport

/// The Songs applet's list: column browser, search and sorting.
struct SongListTests {
    /// Two genres, three album artists (one compilation), seven tracks.
    static func library() throws -> LibraryDatabase {
        let db = try LibraryDatabase.inMemory()
        var tracks = [
            makeTrack("Bravo", artist: "Zed", album: "Z One", track: 2, genre: "Rock"),
            makeTrack("Alpha", artist: "Zed", album: "Z One", track: 1, genre: "Rock"),
            makeTrack("Charlie", artist: "Zed", album: "Z Two", track: 1, year: 2010, genre: "Rock"),
            makeTrack("Delta", artist: "Amy", album: "A Side", track: 1, genre: "Jazz"),
            makeTrack("Echo", artist: "Amy", album: "A Side", track: 2, genre: "Jazz"),
            makeTrack("Foxtrot", artist: "Amy", album: "Mixed", track: 1, genre: "Rock", compilation: true),
            makeTrack("Golf", artist: "Bob", album: "Mixed", track: 2, genre: "Rock", compilation: true),
        ]
        try db.writer.write { db in
            for i in tracks.indices { try tracks[i].insert(db) }
        }
        return db
    }

    static func titles(_ items: [PlaylistItem]) -> [String] { items.map(\.track.title) }

    @Test func listsEverySongInAlbumOrder() async throws {
        let db = try Self.library()
        let browse = try await SongList.browse(SongListState(), database: db)
        // Album artist order: Amy, Various Artists (the compilation), Zed.
        #expect(Self.titles(browse.items) == ["Delta", "Echo", "Foxtrot", "Golf", "Alpha", "Bravo", "Charlie"])
        #expect(browse.genres.map(\.displayName) == ["Jazz", "Rock"])
        #expect(browse.albums.count == 4)
    }

    @Test func genreNarrowsArtistsAndAlbums() async throws {
        let db = try Self.library()
        let all = try await SongList.browse(SongListState(), database: db)
        let jazz = try #require(all.genres.first { $0.displayName == "Jazz" })
        let browse = try await SongList.browse(SongListState(genre: jazz.key), database: db)
        #expect(browse.artists.map(\.displayName) == ["Amy"])
        #expect(browse.albums.map(\.displayName) == ["A Side"])
        #expect(Self.titles(browse.items) == ["Delta", "Echo"])
    }

    @Test func artistNarrowsAlbumsAndDropsStaleSelections() async throws {
        let db = try Self.library()
        let all = try await SongList.browse(SongListState(), database: db)
        let zed = try #require(all.artists.first { $0.displayName == "Zed" })
        let browse = try await SongList.browse(SongListState(artist: zed.key), database: db)
        #expect(browse.albums.map(\.displayName) == ["Z One", "Z Two"])
        #expect(Self.titles(browse.items) == ["Alpha", "Bravo", "Charlie"])

        // Zed has no jazz: the artist selection is dropped instead of showing nothing.
        let jazz = try #require(all.genres.first { $0.displayName == "Jazz" })
        let narrowed = try await SongList.browse(SongListState(genre: jazz.key, artist: zed.key), database: db)
        #expect(narrowed.state.artist == nil)
        #expect(Self.titles(narrowed.items) == ["Delta", "Echo"])
    }

    @Test func searchUsesTheCollectionLanguage() async throws {
        let db = try Self.library()
        #expect(Self.titles(try await SongList.browse(SongListState(search: "amy"), database: db).items).sorted()
                == ["Delta", "Echo", "Foxtrot"])
        let browse = try await SongList.browse(SongListState(search: "year:2010"), database: db)
        #expect(Self.titles(browse.items) == ["Charlie"])
        #expect(browse.albums.map(\.displayName) == ["Z Two"])
    }

    @Test func sortingKeepsAlbumOrderForTies() async throws {
        let db = try Self.library()
        let byTitle = try await SongList.browse(SongListState(sort: PlaylistSortLevel(column: .title)), database: db)
        #expect(Self.titles(byTitle.items) == ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf"])
        let descending = try await SongList.browse(SongListState(sort: PlaylistSortLevel(column: .title, ascending: false)),
                                                   database: db)
        #expect(Self.titles(descending.items) == ["Golf", "Foxtrot", "Echo", "Delta", "Charlie", "Bravo", "Alpha"])
        // By artist: ties keep album order, so Zed's albums and tracks stay in sequence.
        let byArtist = try await SongList.browse(SongListState(sort: PlaylistSortLevel(column: .artist)), database: db)
        #expect(Self.titles(byArtist.items) == ["Delta", "Echo", "Foxtrot", "Golf", "Alpha", "Bravo", "Charlie"])
    }

    @Test func loadMatchesBrowse() async throws {
        let db = try Self.library()
        let state = SongListState(search: "rock", sort: PlaylistSortLevel(column: .title, ascending: false))
        let browse = try await SongList.browse(state, database: db)
        let loaded = try await SongList.load(state, database: db)
        #expect(Self.titles(loaded) == Self.titles(browse.items))
    }

    @Test func stateRoundTripsThroughJSON() throws {
        let state = SongListState(genre: "rock", artist: "zed", album: nil, search: "year:>2000",
                                  sort: PlaylistSortLevel(column: .playCount, ascending: false))
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(SongListState.self, from: data) == state)
    }

    @Test func shuffleAndRepeatPickTheProgression() throws {
        #expect(SongPlayOrder().progression == .standard)
        #expect(SongPlayOrder(repeat: .all).progression == .repeatPlaylist)
        #expect(SongPlayOrder(shuffle: true).progression == .randomTracks)
        #expect(SongPlayOrder(shuffle: true, repeat: .all).progression == .randomTracks)
        #expect(SongPlayOrder(shuffle: true, repeat: .one).progression == .repeatTrack)
        #expect(SongPlayOrder.Repeat.off.next == .all && SongPlayOrder.Repeat.one.next == .off)
        let order = SongPlayOrder(shuffle: true, repeat: .one)
        #expect(try JSONDecoder().decode(SongPlayOrder.self, from: JSONEncoder().encode(order)) == order)
    }
}

@MainActor
struct PlaybackSourceTests {
    @Test func sourcesPlayTheirOwnList() {
        let songs = PlaybackSource(kind: .songs)
        let items = (1...4).map { makeItem("Song \($0)", track: $0) }
        songs.load(items, active: items[1].id)
        #expect(songs.model.activeID == items[1].id)
        #expect(songs.navigator.peekNext() == items[2].id)
        #expect(songs.counts == (1, 2))
        songs.navigator.progression = .repeatPlaylist
        songs.navigator.commitAdvance(to: items[3].id)
        #expect(songs.navigator.peekNext() == items[0].id)
        // Loading keeps no undo history: the Songs list is not something to undo into.
        #expect(!songs.model.canUndo)
    }

    @Test func shuffleVisitsEveryItemBeforeRepeating() throws {
        var rng = SplitMix64(seed: 9)
        let songs = PlaybackSource(kind: .songs, rng: SplitMix64(seed: rng.next()))
        let items = (1...12).map { makeItem("Song \($0)", track: $0) }
        songs.load(items, active: items[0].id)
        songs.navigator.progression = .randomTracks
        var seen: Set<PlaylistItemID> = [items[0].id]
        for _ in 0..<11 {
            let next = try #require(songs.navigator.peekNext())
            #expect(!seen.contains(next))
            seen.insert(next)
            songs.navigator.commitAdvance(to: next)
        }
        #expect(seen.count == 12)
        // The round is over: it carries on with a new one instead of stopping.
        #expect(songs.navigator.peekNext() != nil)
    }
}
