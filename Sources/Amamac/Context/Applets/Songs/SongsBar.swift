import AmamacPlaylist
import SwiftUI

/// The Songs applet's bar: a search in the Collection filter language, Shuffle and Repeat for the
/// list, and how many songs it shows.
struct SongsBar: View {
    @Bindable var model: SongsListModel
    @State private var search: String

    init(model: SongsListModel) {
        self.model = model
        _search = State(initialValue: model.state.search)
    }

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Search", text: $search, prompt: Text("Search songs"))
                    .textFieldStyle(.plain)
                    .accessibilityLabel("Search songs")
                    .help("Words match title, artist, album and more; also artist:, genre:, year:>1990, rating:>=8 …")
                if !search.isEmpty {
                    Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)))
            .frame(minWidth: 120, maxWidth: 240)

            Toggle(isOn: $model.playOrder.shuffle) {
                Label("Shuffle", systemImage: "shuffle")
            }
            .toggleStyle(.button)
            .labelStyle(.iconOnly)
            .accessibilityValue(model.playOrder.shuffle ? "On" : "Off")
            .help(model.playOrder.shuffle ? "Shuffle is on: every song once, in random order"
                                          : "Shuffle is off: songs play in list order")

            let repeatMode = model.playOrder.repeat
            Toggle(isOn: Binding(get: { repeatMode != .off },
                                 set: { _ in model.playOrder.repeat = repeatMode.next })) {
                Label("Repeat", systemImage: repeatMode == .one ? "repeat.1" : "repeat")
            }
            .toggleStyle(.button)
            .labelStyle(.iconOnly)
            .accessibilityValue(repeatMode.displayName)
            .help("Repeat: \(repeatMode.displayName) (click for \(repeatMode.next.displayName))")

            Spacer(minLength: 4)
            Text(model.summary)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .controlSize(.small)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .task(id: search) {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            model.setSearch(search)
        }
    }
}
