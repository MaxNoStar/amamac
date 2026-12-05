import AmamacDatabase
import Foundation
import GRDB

/// Library Radio's data: the tracks it may play and its no-repeat round, which survives a relaunch.
public struct LibraryRadioStore: Sendable {
    let database: LibraryDatabase
    static let cycleKey = "libraryRadioCycle"

    public init(database: LibraryDatabase) { self.database = database }

    /// Ids of collection tracks inside `roots` (the collection folders that can be reached), so
    /// the radio passes over a disconnected drive; every track when `roots` is nil.
    @concurrent
    public func pool(roots: [String]?) async throws -> [Int64] {
        let rows = try await database.writer.read { db in
            try Row.fetchAll(db, sql: "SELECT id, path FROM track ORDER BY id").compactMap { row -> TrackPath? in
                guard let id: Int64 = row["id"] else { return nil }
                return TrackPath(id: id, path: row["path"] ?? "")
            }
        }
        guard let roots else { return rows.map(\.id) }
        let prefixes = roots.map { $0.hasSuffix("/") ? $0 : $0 + "/" }
        return rows.compactMap { row in prefixes.contains(where: row.path.hasPrefix) ? row.id : nil }
    }

    private struct TrackPath: Sendable {
        let id: Int64
        let path: String
    }

    public func loadCycle() -> RadioCycle {
        guard let record = try? database.writer.read({ try AppStateRecord.fetchOne($0, key: Self.cycleKey) }),
              let data = record.value else { return RadioCycle() }
        return (try? JSONDecoder().decode(RadioCycle.self, from: data)) ?? RadioCycle()
    }

    public func saveCycle(_ cycle: RadioCycle) async throws {
        let data = try JSONEncoder().encode(cycle)
        try await database.writer.write { db in
            try AppStateRecord(key: Self.cycleKey, value: data).save(db)
        }
    }
}
