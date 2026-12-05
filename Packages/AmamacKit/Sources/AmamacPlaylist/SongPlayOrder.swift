import Foundation

/// The Songs list's Shuffle and Repeat buttons. They belong to the list, not the playlist, since
/// the list plays apart from it.
public struct SongPlayOrder: Codable, Sendable, Hashable {
    public enum Repeat: String, CaseIterable, Codable, Sendable {
        case off, all, one

        public var displayName: String {
            switch self {
            case .off: "Off"
            case .all: "All"
            case .one: "One"
            }
        }

        /// Off → All → One → Off, like the button.
        public var next: Repeat {
            switch self {
            case .off: .all
            case .all: .one
            case .one: .off
            }
        }
    }

    public var shuffle: Bool
    public var `repeat`: Repeat

    public init(shuffle: Bool = false, repeat: Repeat = .off) {
        self.shuffle = shuffle
        self.repeat = `repeat`
    }

    /// Repeat One repeats the song. Shuffle plays every song once per round and then starts a new
    /// round, so it keeps going. Repeat All starts the list again; otherwise it stops at the end.
    public var progression: TrackProgression {
        if `repeat` == .one { return .repeatTrack }
        if shuffle { return .randomTracks }
        return `repeat` == .all ? .repeatPlaylist : .standard
    }
}
