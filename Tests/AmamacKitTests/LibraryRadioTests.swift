import Foundation
import GRDB
import Testing
@testable import AmamacBase
@testable import AmamacDatabase
@testable import AmamacDynamic
@testable import AmamacModels
@testable import AmamacTestSupport

/// Library Radio's no-repeat rounds, the dynamic window and the track pool.
struct LibraryRadioTests {
    @Test func noRepeatsUntilTheWholePoolHasPlayed() {
        var rng = SplitMix64(seed: 11)
        var cycle = RadioCycle()
        let pool = Array(Int64(1)...200)
        var picks: [Int64] = []
        while picks.count < 200 { picks += cycle.pick(7, from: pool, rng: &rng) }
        #expect(Set(picks.prefix(200)).count == 200)
    }

    @Test func aNewRoundKeepsTheLastPicksAway() {
        var rng = SplitMix64(seed: 12)
        var cycle = RadioCycle()
        let pool = Array(Int64(1)...120)
        let first = cycle.pick(120, from: pool, rng: &rng)
        #expect(Set(first).count == 120)
        let next = cycle.pick(60, from: pool, rng: &rng)
        // The last 50 of the first round are kept away at the start of the second.
        #expect(Set(next).isDisjoint(with: first.suffix(RadioCycle.carryLimit)))
        #expect(Set(next).count == 60)
    }

    @Test func tracksInTheListAreAvoided() {
        var rng = SplitMix64(seed: 13)
        var cycle = RadioCycle()
        let pool: [Int64] = [1, 2, 3, 4]
        for _ in 0..<20 {
            let pick = cycle.pick(1, from: pool, avoiding: [1, 2], rng: &rng)
            #expect(pick.count == 1)
            #expect(![1, 2].contains(pick[0]))
        }
        // A library smaller than the list still plays.
        #expect(cycle.pick(3, from: [7], avoiding: [7], rng: &rng) == [7, 7, 7])
        #expect(cycle.pick(3, from: [], rng: &rng).isEmpty)
    }

    @Test func roundSurvivesJSON() throws {
        var rng = SplitMix64(seed: 14)
        var cycle = RadioCycle()
        _ = cycle.pick(5, from: Array(1...10), rng: &rng)
        let decoded = try JSONDecoder().decode(RadioCycle.self, from: JSONEncoder().encode(cycle))
        #expect(decoded == cycle)
        #expect(decoded.played.count == 5)
    }

    @Test func windowTrimsAndTopsUp() {
        // Nothing playing yet: fill up to `upcoming`.
        #expect(DynamicWindow.plan(count: 0, activeIndex: nil, previous: 5, upcoming: 10) == (0, 10))
        #expect(DynamicWindow.plan(count: 4, activeIndex: nil, previous: 5, upcoming: 10) == (0, 6))
        // Eight played before the current one: drop three, then top up to ten after it.
        #expect(DynamicWindow.plan(count: 12, activeIndex: 8, previous: 5, upcoming: 10) == (3, 7))
        #expect(DynamicWindow.plan(count: 16, activeIndex: 5, previous: 5, upcoming: 10) == (0, 0))
        // Out-of-range input is treated as "nothing current".
        #expect(DynamicWindow.plan(count: 3, activeIndex: 9, previous: -1, upcoming: -4) == (0, 0))
    }

    @Test func poolSkipsFoldersThatCannotBeReached() async throws {
        let db = try LibraryDatabase.inMemory()
        let ids = try Self.insert(["/Volumes/Music/a/1.flac", "/Volumes/Music/b/2.flac", "/Volumes/Musical/3.flac",
                                   "/Users/me/Music/4.flac"], into: db)
        let store = LibraryRadioStore(database: db)
        #expect(try await store.pool(roots: nil).count == 4)
        let reachable = try await store.pool(roots: ["/Volumes/Music", "/Users/me/Music/"])
        #expect(reachable == [ids[0], ids[1], ids[3]])
        // Folder paths with doubled or trailing slashes still match.
        #expect(try await store.pool(roots: ["/Volumes//Music/", "/Users/me/./Music"]) == [ids[0], ids[1], ids[3]])
        #expect(try await store.pool(roots: []).isEmpty)
    }

    static func insert(_ paths: [String], into database: LibraryDatabase) throws -> [Int64] {
        try database.writer.write { db in
            try paths.enumerated().map { index, path in
                var track = makeTrack("Track \(index)", path: path)
                try track.insert(db)
                return track.id!
            }
        }
    }

    @Test func storeKeepsTheRound() async throws {
        let db = try LibraryDatabase.inMemory()
        let store = LibraryRadioStore(database: db)
        #expect(store.loadCycle() == RadioCycle())
        var rng = SplitMix64(seed: 15)
        var cycle = RadioCycle()
        _ = cycle.pick(3, from: [1, 2, 3, 4, 5], rng: &rng)
        try await store.saveCycle(cycle)
        #expect(store.loadCycle() == cycle)
    }
}
