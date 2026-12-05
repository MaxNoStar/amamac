import AmamacDatabase
import AppKit

/// One list of the Songs column browser (Genres, Artists or Albums): "All (N …)" then one row per
/// group. A click narrows the songs, a double-click plays them.
final class SongsBrowserColumn: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    let scrollView = NSScrollView()
    private let table = NSTableView()
    private let level: CollectionLevel
    private let plural: String
    private var groups: [CollectionGroup] = []
    private var updating = false
    var onSelect: ((String?) -> Void)?
    var onPlay: (() -> Void)?

    init(level: CollectionLevel, title: String) {
        self.level = level
        plural = title
        super.init()
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(level.rawValue))
        column.title = title
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.identifier = NSUserInterfaceItemIdentifier("songsBrowser.\(level.rawValue)")
        table.setAccessibilityLabel(title)
        table.style = .fullWidth
        table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
        table.allowsEmptySelection = false
        table.rowHeight = 18
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(doubleClicked)
        scrollView.documentView = table
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
    }

    /// Shows `groups` with `key` selected ("All" when nil).
    func update(_ groups: [CollectionGroup], selected key: String?) {
        updating = true
        defer { updating = false }
        self.groups = groups
        table.reloadData()
        let row = key.flatMap { key in groups.firstIndex { $0.key == key } }.map { $0 + 1 } ?? 0
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { groups.count + 1 }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("songsBrowserCell")
        let cell = tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView ?? {
            let cell = NSTableCellView()
            cell.identifier = id
            let field = NSTextField(labelWithString: "")
            field.lineBreakMode = .byTruncatingTail
            field.font = .systemFont(ofSize: 12)
            field.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(field)
            cell.textField = field
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                field.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
            return cell
        }()
        if row == 0 {
            cell.textField?.stringValue = "All (\(groups.count.formatted()) \(plural))"
            cell.textField?.toolTip = nil
        } else if row - 1 < groups.count {
            let group = groups[row - 1]
            cell.textField?.stringValue = group.displayName
            let artist = level == .album ? group.albumArtist.map { " — \($0)" } ?? "" : ""
            cell.textField?.toolTip = group.displayName + artist + ", \(group.trackCount) " + (group.trackCount == 1 ? "song" : "songs")
        }
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !updating else { return }
        let row = table.selectedRow
        onSelect?(row > 0 && row - 1 < groups.count ? groups[row - 1].key : nil)
    }

    @objc private func doubleClicked() {
        guard table.clickedRow >= 0 else { return }
        onPlay?()
    }
}
