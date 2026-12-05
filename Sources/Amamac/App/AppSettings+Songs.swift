import AmamacPlaylist
import Foundation

/// What the Songs applet remembers: its selection, search and sort, how it plays, and its columns.
extension AppSettings {
    enum SongsKey {
        static let list = "songsList"
        static let playOrder = "songsPlayOrder"
        static let columns = "songsColumns"
        static let columnWidths = "songsColumnWidths"
        static let showBrowser = "songsShowBrowser"
    }

    /// Title, Time, Artist, Album, Genre, Rating, Plays.
    static let defaultSongsColumns: [PlaylistColumn] = [.title, .length, .artist, .album, .genre, .rating, .playCount]

    var songsList: SongListState {
        get { decoded(SongsKey.list) ?? SongListState() }
        set { encode(newValue, SongsKey.list) }
    }

    var songsPlayOrder: SongPlayOrder {
        get { decoded(SongsKey.playOrder) ?? SongPlayOrder() }
        set { encode(newValue, SongsKey.playOrder) }
    }

    /// The visible columns, in order.
    var songsColumns: [PlaylistColumn] {
        get {
            let columns = (defaults.stringArray(forKey: SongsKey.columns) ?? []).compactMap(PlaylistColumn.init(rawValue:))
            return columns.isEmpty ? Self.defaultSongsColumns : columns
        }
        set { set(newValue.map(\.rawValue), SongsKey.columns) }
    }

    /// Column widths by column name.
    var songsColumnWidths: [String: Double] {
        get {
            let raw = defaults.dictionary(forKey: SongsKey.columnWidths) ?? [:]
            return raw.compactMapValues { ($0 as? NSNumber)?.doubleValue }
        }
        set { set(newValue, SongsKey.columnWidths) }
    }

    var songsShowBrowser: Bool {
        get { defaults.object(forKey: SongsKey.showBrowser) as? Bool ?? true }
        set { set(newValue, SongsKey.showBrowser) }
    }

    private func decoded<Value: Decodable>(_ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    private func encode(_ value: some Encodable, _ key: String) {
        set(try? JSONEncoder().encode(value), key)
    }
}
