import SwiftUI

/// The Songs applet's gear popover.
struct SongsAppletSettings: View {
    @Bindable var model: SongsListModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Show column browser", isOn: $model.showBrowser)
            Text("Right-click a column header to choose columns or go back to album order.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(width: 260, alignment: .leading)
    }
}
