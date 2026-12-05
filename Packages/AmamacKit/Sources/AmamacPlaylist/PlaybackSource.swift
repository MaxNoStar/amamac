import AmamacModels
import Foundation

/// A list the player can play from: the playlist, the Songs list or Library Radio. Each has its
/// own items, order and progression, so playing from one never changes another.
@MainActor
public final class PlaybackSource {
    public enum Kind: String, CaseIterable, Codable, Sendable {
        case playlist, songs, libraryRadio

        public var displayName: String {
            switch self {
            case .playlist: "Playlist"
            case .songs: "Songs"
            case .libraryRadio: "Library Radio"
            }
        }
    }

    public let kind: Kind
    public let model: PlaylistModel
    public let proxy: PlaylistProxy
    public let navigator: PlaylistNavigator

    public init(kind: Kind, model: PlaylistModel, proxy: PlaylistProxy, navigator: PlaylistNavigator) {
        self.kind = kind
        self.model = model
        self.proxy = proxy
        self.navigator = navigator
    }

    /// A source with a list of its own.
    public convenience init(kind: Kind, rng: any RandomNumberGenerator = SystemRandomNumberGenerator()) {
        let model = PlaylistModel()
        let proxy = PlaylistProxy(model: model)
        proxy.grouping = .none
        self.init(kind: kind, model: model, proxy: proxy, navigator: PlaylistNavigator(proxy: proxy, rng: rng))
    }

    /// Replaces the list without undo history and makes `active` the current item.
    public func load(_ items: [PlaylistItem], active: PlaylistItemID?) {
        model.restore(items: items, activeID: active, queue: [], stopAfterID: nil)
    }

    /// Items played before the current one, and items still to come, in play order.
    public var counts: (played: Int, upcoming: Int) {
        guard let index = model.activeIndex else { return (0, model.count) }
        return (index, model.count - index - 1)
    }
}
