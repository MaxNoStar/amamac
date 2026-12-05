import AmamacPlaylist
import SwiftUI

/// "Playing from Songs — Show | Back to Playlist" strip above the playlist while the player plays
/// from the Songs list or Library Radio, which leave the playlist alone.
struct PlayingFromBanner: View {
    let player: PlayerController
    let onShow: (PlaybackSource.Kind) -> Void

    var body: some View {
        let kind = player.source.kind
        if kind != .playlist {
            HStack(spacing: 6) {
                Image(systemName: Self.symbol(kind)).foregroundStyle(.tint).accessibilityHidden(true)
                Text(player.isActive ? "Playing from \(Text(kind.displayName).bold())"
                                     : "Play continues from \(Text(kind.displayName).bold())")
                Spacer(minLength: 4)
                Button("Show") { onShow(kind) }
                    .accessibilityLabel("Show \(kind.displayName)")
                Text("|").foregroundStyle(.tertiary).accessibilityHidden(true)
                Button("Back to Playlist") { player.returnToPlaylist() }
                    .help("Play the playlist again; the playlist was not changed")
            }
            .buttonStyle(.link)
            .font(.system(size: 11))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.amamacAccent.opacity(0.12))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("playingFromBanner")
        }
    }

    static func symbol(_ kind: PlaybackSource.Kind) -> String {
        switch kind {
        case .playlist: "list.bullet"
        case .songs: "music.note.list"
        case .libraryRadio: "dot.radiowaves.left.and.right"
        }
    }
}
