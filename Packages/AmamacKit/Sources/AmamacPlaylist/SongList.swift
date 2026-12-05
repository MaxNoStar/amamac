import AmamacBase
import AmamacDatabase
import AmamacModels
import AmamacQuery
import Foundation
import GRDB

/// What the Songs list shows: a column-browser selection, a search in the Collection filter
/// language and one sort column. Selections are `CollectionGroup` keys.
public struct SongListState: Codable, Sendable, Hashable {
    public var genre: String?
    public var artist: String?
    public var album: String?
    public var search: String
    /// nil keeps album order (album artist › album › disc › track).
    public var sort: PlaylistSortLevel?

    public init(genre: String? = nil, artist: String? = nil, album: String? = nil, search: String = "",
                sort: PlaylistSortLevel? = nil) {
        self.genre = genre
        self.artist = artist
        self.album = album
        self.search = search
        self.sort = sort
    }

    public var filter: CollectionQuery { CollectionQuery.parse(search) }

    public var constraints: [CollectionConstraint] {
        var result: [CollectionConstraint] = []
        if let genre { result.append(CollectionConstraint(level: .genre, key: genre)) }
        if let artist { result.append(CollectionConstraint(level: SongList.artistLevel, key: artist)) }
        if let album { result.append(CollectionConstraint(level: .album, key: album)) }
        return result
    }
}

/// The Songs list with its column browser, read in one transaction.
public struct SongBrowse: Sendable {
    public var genres: [CollectionGroup]
    public var artists: [CollectionGroup]
    public var albums: [CollectionGroup]
    public var items: [PlaylistItem]
    /// The state asked for, without selections the search or a narrower column ruled out.
    public var state: SongListState
}

/// The whole collection as one sortable list of songs (the Songs applet), with an iTunes-style
/// column browser where a genre narrows the artists and an artist narrows the albums.
public enum SongList {
    /// The browser's Artists column lists album artists, so compilations stay together.
    public static let artistLevel = CollectionLevel.albumArtist

    @concurrent
    public static func browse(_ state: SongListState, database: LibraryDatabase) async throws -> SongBrowse {
        try await database.writer.read { db in
            var state = state
            let filter = state.filter
            let genres = try CollectionQueries.groups(db, level: .genre, constraints: [], filter: filter)
            if let genre = state.genre, !genres.contains(where: { $0.key == genre }) { state.genre = nil }
            let byGenre = state.genre.map { [CollectionConstraint(level: .genre, key: $0)] } ?? []
            let artists = try CollectionQueries.groups(db, level: artistLevel, constraints: byGenre, filter: filter)
            if let artist = state.artist, !artists.contains(where: { $0.key == artist }) { state.artist = nil }
            let byArtist = state.artist.map { [CollectionConstraint(level: artistLevel, key: $0)] } ?? []
            let albums = try CollectionQueries.groups(db, level: .album, constraints: byGenre + byArtist, filter: filter)
            if let album = state.album, !albums.contains(where: { $0.key == album }) { state.album = nil }
            let tracks = try CollectionQueries.tracks(db, constraints: state.constraints, filter: filter)
            return SongBrowse(genres: genres, artists: artists, albums: albums,
                              items: sorted(tracks.map { $0.playlistItem() }, by: state.sort), state: state)
        }
    }

    /// Only the songs, as `browse` would list them (to resume playback after a relaunch).
    @concurrent
    public static func load(_ state: SongListState, database: LibraryDatabase) async throws -> [PlaylistItem] {
        let tracks = try await database.writer.read { db in
            try CollectionQueries.tracks(db, constraints: state.constraints, filter: state.filter)
        }
        return sorted(tracks.map { $0.playlistItem() }, by: state.sort)
    }

    /// `items` (in album order) sorted by one column; equal values keep album order, so sorting
    /// by Artist lists each artist's albums and tracks in order.
    public static func sorted(_ items: [PlaylistItem], by sort: PlaylistSortLevel?) -> [PlaylistItem] {
        guard let sort, let column = sort.column else { return items }
        return items.enumerated().sorted { a, b in
            let result = column.compare(a.element, b.element)
            if result != .orderedSame {
                return sort.ascending ? result == .orderedAscending : result == .orderedDescending
            }
            return a.offset < b.offset
        }.map(\.element)
    }
}
