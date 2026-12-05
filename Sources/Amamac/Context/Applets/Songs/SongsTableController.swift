import AmamacDatabase
import AmamacModels
import AmamacPlaylist
import AppKit

/// The Songs list: a table with a header. Clicking a header sorts (again: reversed), right-clicking
/// it shows or hides columns; order, widths and sort are remembered. Double-click or Return plays
/// the list from that song without touching the playlist.
final class SongsTableController: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSMenuDelegate {
    let scrollView = NSScrollView()
    let table = SongsTableView()
    let env: AppEnvironment
    let model: SongsListModel
    let headerMenu = NSMenu()
    let rowMenu = NSMenu()
    private var playingTrackId: Int64?
    /// Set while columns or sort are applied from settings, so the table's callbacks don't save.
    private var applying = false

    private static let playingColumn = NSUserInterfaceItemIdentifier("songsPlaying")
    private static let cellID = NSUserInterfaceItemIdentifier("songsCell")
    /// Every song is a collection file, so Source would say the same everywhere.
    static let available: [PlaylistColumn] = PlaylistColumn.sortable.filter { $0 != .source }
    private static let numeric: Set<PlaylistColumn> = [.bitrate, .bpm, .discNumber, .fileSize, .length, .playCount,
                                                        .sampleRate, .score, .trackNumber, .year]

    init(env: AppEnvironment, model: SongsListModel) {
        self.env = env
        self.model = model
        super.init()
        table.identifier = NSUserInterfaceItemIdentifier("songsTable")
        table.setAccessibilityLabel("Songs")
        table.style = .fullWidth
        table.usesAlternatingRowBackgroundColors = true
        table.allowsMultipleSelection = true
        table.allowsColumnReordering = true
        table.allowsColumnResizing = true
        table.columnAutoresizingStyle = .noColumnAutoresizing
        table.rowHeight = 20
        table.intercellSpacing = NSSize(width: 6, height: 2)
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(doubleClicked)
        table.onReturn = { [weak self] in self?.playSelection() }
        table.setDraggingSourceOperationMask(.copy, forLocal: false)
        table.setDraggingSourceOperationMask(.copy, forLocal: true)
        headerMenu.delegate = self
        table.headerView?.menu = headerMenu
        rowMenu.delegate = self
        table.menu = rowMenu
        buildColumns()

        scrollView.documentView = table
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder

        env.player.addListener { [weak self] event in
            if event == .trackChanged || event == .stateChanged { self?.updatePlaying() }
        }
    }

    // MARK: Columns

    static func headerTitle(_ column: PlaylistColumn) -> String {
        switch column {
        case .length: "Time"
        case .playCount: "Plays"
        case .trackNumber: "Track"
        case .discNumber: "Disc"
        case .bpm: "BPM"
        case .type: "Format"
        default: column.displayName
        }
    }

    private static func defaultWidth(_ column: PlaylistColumn) -> CGFloat {
        switch column {
        case .title: 220
        case .artist, .albumArtist, .composer: 150
        case .album: 170
        case .genre: 100
        case .rating: 66
        case .length, .playCount, .trackNumber, .discNumber, .year, .bpm: 48
        case .lastPlayed: 110
        case .directory, .fileName, .comment: 200
        default: 80
        }
    }

    /// The playing marker first, then the saved columns in order, then the hidden ones.
    func buildColumns() {
        applying = true
        defer { applying = false }
        for column in table.tableColumns { table.removeTableColumn(column) }
        let marker = NSTableColumn(identifier: Self.playingColumn)
        marker.title = ""
        marker.width = 18
        marker.minWidth = 18
        marker.maxWidth = 18
        marker.resizingMask = []
        marker.headerToolTip = "Playing"
        table.addTableColumn(marker)

        let shown = env.settings.songsColumns.filter(Self.available.contains)
        let visible = shown.isEmpty ? AppSettings.defaultSongsColumns : shown
        let widths = env.settings.songsColumnWidths
        for column in visible + Self.available.filter({ !visible.contains($0) }) {
            let tableColumn = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(column.rawValue))
            tableColumn.title = Self.headerTitle(column)
            tableColumn.headerToolTip = column.displayName
            tableColumn.width = widths[column.rawValue].map { CGFloat($0) } ?? Self.defaultWidth(column)
            tableColumn.minWidth = 30
            tableColumn.resizingMask = .userResizingMask
            tableColumn.sortDescriptorPrototype = NSSortDescriptor(key: column.rawValue, ascending: true)
            tableColumn.isHidden = !visible.contains(column)
            if Self.numeric.contains(column) { tableColumn.headerCell.alignment = .right }
            table.addTableColumn(tableColumn)
        }
        applySort()
    }

    func applySort() {
        applying = true
        defer { applying = false }
        if let sort = model.state.sort, let column = sort.column {
            table.sortDescriptors = [NSSortDescriptor(key: column.rawValue, ascending: sort.ascending)]
        } else {
            table.sortDescriptors = []
        }
    }

    func column(_ tableColumn: NSTableColumn?) -> PlaylistColumn? {
        tableColumn.flatMap { PlaylistColumn(rawValue: $0.identifier.rawValue) }
    }

    func saveColumns() {
        guard !applying else { return }
        env.settings.songsColumns = table.tableColumns.filter { !$0.isHidden }.compactMap(column)
        var widths = env.settings.songsColumnWidths
        for tableColumn in table.tableColumns {
            if let column = column(tableColumn) { widths[column.rawValue] = Double(tableColumn.width) }
        }
        env.settings.songsColumnWidths = widths
    }

    func tableViewColumnDidMove(_ notification: Notification) { saveColumns() }
    func tableViewColumnDidResize(_ notification: Notification) { saveColumns() }

    func tableView(_ tableView: NSTableView, shouldReorderColumn columnIndex: Int, toColumn newColumnIndex: Int) -> Bool {
        columnIndex != 0 && newColumnIndex != 0
    }

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        guard !applying else { return }
        let sort = tableView.sortDescriptors.first.flatMap { descriptor in
            descriptor.key.flatMap(PlaylistColumn.init(rawValue:)).map { PlaylistSortLevel(column: $0, ascending: descriptor.ascending) }
        }
        model.setSort(sort)
    }

    // MARK: Data

    /// Reloads the rows, keeping the selected songs selected.
    func reload() {
        let selected = Set(table.selectedRowIndexes.compactMap { row in
            row < shownCount ? shownItems[row].track.id : nil
        })
        shownItems = model.items
        table.reloadData()
        applySort()
        if !selected.isEmpty {
            let rows = IndexSet(shownItems.indices.filter { shownItems[$0].track.id.map(selected.contains) ?? false })
            table.selectRowIndexes(rows, byExtendingSelection: false)
        }
        playingTrackId = currentTrackId
    }

    /// What the table shows; replaced only on `reload`, so rows never change under a click.
    private(set) var shownItems: [PlaylistItem] = []
    var shownCount: Int { shownItems.count }

    func numberOfRows(in tableView: NSTableView) -> Int { shownCount }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row < shownCount else { return nil }
        let item = shownItems[row]
        if tableColumn?.identifier == Self.playingColumn {
            let view = NSImageView()
            if let id = item.track.id, id == playingTrackId {
                let symbol = env.player.state == .paused ? "speaker.fill" : "speaker.wave.2.fill"
                view.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Playing")
                view.contentTintColor = .controlAccentColor
            }
            view.setAccessibilityElement(false)
            return view
        }
        guard let column = column(tableColumn) else { return nil }
        let cell = tableView.makeView(withIdentifier: Self.cellID, owner: nil) as? NSTableCellView ?? makeCell()
        let text = column == .rating ? RatingText.stars(item.statistics?.rating ?? 0) : column.text(for: item)
        cell.textField?.stringValue = text
        cell.textField?.alignment = Self.numeric.contains(column) ? .right : .left
        cell.textField?.toolTip = column == .title || column == .comment || column == .directory ? text : nil
        let playing = item.track.id != nil && item.track.id == playingTrackId
        cell.textField?.font = playing ? .systemFont(ofSize: 12, weight: .semibold) : .systemFont(ofSize: 12)
        return cell
    }

    private func makeCell() -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = Self.cellID
        let field = NSTextField(labelWithString: "")
        field.lineBreakMode = .byTruncatingTail
        field.cell?.truncatesLastVisibleLine = true
        field.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(field)
        cell.textField = field
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
            field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -2),
            field.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        let view = NSTableRowView()
        if row < shownCount { view.setAccessibilityLabel(accessibilityText(row)) }
        return view
    }

    private func accessibilityText(_ row: Int) -> String {
        let item = shownItems[row]
        let parts = [item.track.displayTitle, item.track.artist, item.track.album].filter { !$0.isEmpty }
        let playing = item.track.id != nil && item.track.id == playingTrackId
        return parts.joined(separator: ", ") + (playing ? ", playing" : "")
    }

    // MARK: Playing

    private var currentTrackId: Int64? {
        env.player.isActive ? env.player.currentItem?.track.id : nil
    }

    private func updatePlaying() {
        let previous = playingTrackId
        playingTrackId = currentTrackId
        let rows = IndexSet(shownItems.indices.filter {
            let id = shownItems[$0].track.id
            return id != nil && (id == previous || id == playingTrackId)
        })
        guard !rows.isEmpty else { return }
        table.reloadData(forRowIndexes: rows, columnIndexes: IndexSet(table.tableColumns.indices))
        for row in rows {
            table.rowView(atRow: row, makeIfNecessary: false)?.setAccessibilityLabel(accessibilityText(row))
        }
    }

    /// Selects and scrolls to the playing song, if the list shows it.
    func revealPlaying() {
        guard let id = currentTrackId, let row = shownItems.firstIndex(where: { $0.track.id == id }) else { return }
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    @objc private func doubleClicked() {
        let row = table.clickedRow
        guard row >= 0, row < shownCount else { return }
        play(from: row)
    }

    private func playSelection() {
        guard let row = table.selectedRowIndexes.first else { return }
        play(from: row)
    }

    func play(from row: Int) {
        env.player.playSongs(shownItems, startAt: row, state: model.state)
    }

    // MARK: Drag

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        guard row < shownCount, let id = shownItems[row].track.id, let data = try? JSONEncoder().encode([id]) else { return nil }
        let item = NSPasteboardItem()
        item.setData(data, forType: .amamacTracks)
        item.setString(shownItems[row].track.url.absoluteString, forType: .fileURL)
        return item
    }

    func tableView(_ tableView: NSTableView, draggingSession session: NSDraggingSession, willBeginAt screenPoint: NSPoint,
                   forRowIndexes rowIndexes: IndexSet) {
        env.router?.showDropTargets(for: session)
    }

    func tableView(_ tableView: NSTableView, draggingSession session: NSDraggingSession, endedAt screenPoint: NSPoint,
                   operation: NSDragOperation) {
        env.router?.hideDropTargets()
    }
}
