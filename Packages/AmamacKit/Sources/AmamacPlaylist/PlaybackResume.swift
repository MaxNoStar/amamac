import AmamacModels
import Foundation

/// What the player was playing when the app quit, when that was not the playlist: enough to
/// rebuild the Songs list or the radio's window and carry on with the same track.
public struct PlaybackResume: Codable, Sendable, Equatable {
    public var source: PlaybackSource.Kind
    /// The collection track that was playing.
    public var trackID: Int64
    public var position: Double?
    /// Songs: the list as it was when playback started from it.
    public var songList: SongListState?
    /// Library Radio: the tracks around the current one, in order.
    public var trackIDs: [Int64]?

    public init(source: PlaybackSource.Kind, trackID: Int64, position: Double?, songList: SongListState? = nil,
                trackIDs: [Int64]? = nil) {
        self.source = source
        self.trackID = trackID
        self.position = position
        self.songList = songList
        self.trackIDs = trackIDs
    }
}
