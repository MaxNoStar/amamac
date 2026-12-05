import AmamacDatabase
import AmamacModels
import AmamacPlaylist
import AppKit

/// The Songs table's menus: the header's column chooser and the songs' context menu.
extension SongsTableController {
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if menu === headerMenu { buildHeaderMenu(menu) } else { buildRowMenu(menu) }
    }

    private func buildHeaderMenu(_ menu: NSMenu) {
        let visibleCount = table.tableColumns.filter { !$0.isHidden && column($0) != nil }.count
        for column in Self.available.sorted(by: { Self.headerTitle($0) < Self.headerTitle($1) }) {
            guard let tableColumn = table.tableColumns.first(where: { $0.identifier.rawValue == column.rawValue }) else { continue }
            let item = NSMenuItem(title: Self.headerTitle(column), action: #selector(toggleColumn(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = column.rawValue
            item.state = tableColumn.isHidden ? .off : .on
            // The last visible column stays.
            item.isEnabled = tableColumn.isHidden || visibleCount > 1
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let order = NSMenuItem(title: "Album Order", action: #selector(albumOrder(_:)), keyEquivalent: "")
        order.target = self
        order.state = model.state.sort == nil ? .on : .off
        order.toolTip = "Album artist, album, disc and track number"
        menu.addItem(order)
        let reset = NSMenuItem(title: "Default Columns", action: #selector(defaultColumns(_:)), keyEquivalent: "")
        reset.target = self
        menu.addItem(reset)
    }

    /// The clicked row, or the selection when the click was inside it.
    private var menuRows: IndexSet {
        let clicked = table.clickedRow
        guard clicked >= 0 else { return table.selectedRowIndexes }
        return table.selectedRowIndexes.contains(clicked) ? table.selectedRowIndexes : IndexSet(integer: clicked)
    }

    private var menuTracks: [TrackWithStatistics] {
        menuRows.filter { $0 < shownCount }.map { TrackWithStatistics(track: shownItems[$0].track, statistics: shownItems[$0].statistics) }
    }

    private func buildRowMenu(_ menu: NSMenu) {
        let rows = menuRows.filter { $0 < shownCount }
        guard let first = rows.first else { return }
        func add(_ title: String, _ action: Selector, symbol: String) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            menu.addItem(item)
        }
        let play = NSMenuItem(title: "Play", action: #selector(menuPlay(_:)), keyEquivalent: "")
        play.target = self
        play.tag = first
        play.image = NSImage(systemSymbolName: "play", accessibilityDescription: nil)
        play.toolTip = "Play the list from this song; the playlist stays as it is"
        menu.addItem(play)
        menu.addItem(.separator())
        add("Add to Playlist", #selector(menuAppend), symbol: "text.badge.plus")
        add("Replace Playlist", #selector(menuReplace), symbol: "arrow.triangle.2.circlepath")
        add("Queue Tracks", #selector(menuQueue), symbol: "list.number")
        menu.addItem(.separator())
        let tracks = menuTracks
        let ratings = Set(tracks.map { $0.statistics?.rating ?? 0 })
        menu.addItem(env.actions.ratingMenuItem(trackIds: tracks.compactMap(\.track.id), current: ratings.count == 1 ? ratings.first : nil))
        add("Edit Track Details…", #selector(menuEdit), symbol: "pencil")
        add("Organize Files…", #selector(menuOrganize), symbol: "folder.badge.gearshape")
        add("Show in Finder", #selector(menuShowInFinder), symbol: "finder")
        menu.addItem(.separator())
        add("Move Tracks to Trash", #selector(menuTrash), symbol: "trash")
    }

    @objc private func menuPlay(_ sender: NSMenuItem) { play(from: sender.tag) }
    @objc private func menuAppend() { env.actions.addToPlaylist(menuTracks, mode: .append) }
    @objc private func menuReplace() { env.actions.addToPlaylist(menuTracks, mode: .replace) }
    @objc private func menuQueue() { env.actions.addToPlaylist(menuTracks, mode: .queue) }
    @objc private func menuEdit() { env.actions.editTrackDetails(menuTracks.map(\.track)) }
    @objc private func menuOrganize() { env.actions.organizeFiles(menuTracks.map(\.track)) }
    @objc private func menuShowInFinder() { env.actions.showInFinder(menuTracks.map(\.track.url)) }
    @objc private func menuTrash() { env.actions.moveToTrash(menuTracks.map(\.track)) }

    // MARK: Column chooser

    @objc private func toggleColumn(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let tableColumn = table.tableColumns.first(where: { $0.identifier.rawValue == raw }) else { return }
        tableColumn.isHidden.toggle()
        saveColumns()
    }

    @objc private func albumOrder(_ sender: Any?) {
        model.setSort(nil)
        applySort()
    }

    @objc private func defaultColumns(_ sender: Any?) {
        env.settings.songsColumns = AppSettings.defaultSongsColumns
        env.settings.songsColumnWidths = [:]
        buildColumns()
        table.reloadData()
    }
}
