import AmamacModels
import SwiftUI

/// "Library Radio" at the top of the Radio page: your whole collection at random, with Play/Stop,
/// Skip, and what plays now and next. It plays from its own list, so the playlist stays as it is.
struct LibraryRadioCard: View {
    let radio: LibraryRadioController

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 18))
                    .foregroundStyle(.tint)
                    .frame(width: 26)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Library Radio").font(.headline)
                    Text("Your whole collection, at random")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if radio.isStarting { ProgressView().controlSize(.small) }
                if radio.isPlaying {
                    Button { radio.skip() } label: { Image(systemName: "forward.fill") }
                        .buttonStyle(.borderless)
                        .help("Skip to the next song")
                        .accessibilityLabel("Skip")
                }
                Button {
                    if radio.isPlaying { radio.stop() } else { Task { await radio.play() } }
                } label: {
                    Label(radio.isPlaying ? "Stop" : "Play", systemImage: radio.isPlaying ? "stop.fill" : "play.fill")
                }
                .controlSize(.regular)
                .disabled(radio.isStarting)
                .accessibilityLabel(radio.isPlaying ? "Stop Library Radio" : "Play Library Radio")
            }
            if let now = radio.nowPlaying {
                line("Now", now)
                ForEach(Array(radio.upNext.prefix(2).enumerated()), id: \.element.id) { index, item in
                    line(index == 0 ? "Next" : "Then", item)
                }
            } else if let message = radio.message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.amamacAccent.opacity(radio.isSelected ? 0.12 : 0.06)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(nsColor: .separatorColor)))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { Task { await radio.play() } }
        .contextMenu {
            Button("Play") { Task { await radio.play() } }
            Button("Start Over with New Songs") { Task { await radio.start() } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Library Radio")
        .accessibilityIdentifier("libraryRadioCard")
        .padding(.horizontal, 8)
        .padding(.top, 8)
    }

    private func line(_ label: String, _ item: PlaylistItem) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .trailing)
            Text(item.track.displayTitle).font(.caption).lineLimit(1)
            if !item.track.artist.isEmpty {
                Text("– \(item.track.artist)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
