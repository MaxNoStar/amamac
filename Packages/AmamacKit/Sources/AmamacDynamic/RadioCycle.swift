import Foundation

/// Library Radio's memory of what it picked. No track comes back until every track in the pool
/// has had its turn; then a new round starts, still keeping the last picks of the old round away
/// so the turn of the round never repeats a song just heard.
public struct RadioCycle: Codable, Sendable, Equatable {
    /// Picks of the current round, oldest first.
    public private(set) var played: [Int64] = []
    /// The end of the previous round, kept away at the start of this one.
    public private(set) var carried: [Int64] = []
    /// At most this many picks carry over into a new round (and never more than half the pool).
    public static let carryLimit = 50

    public init() {}

    /// Picks `count` tracks from `pool` at random. `avoiding` holds tracks already in the radio's
    /// list; they are not picked again even when a new round starts.
    public mutating func pick(_ count: Int, from pool: [Int64], avoiding: Set<Int64> = [],
                              rng: inout some RandomNumberGenerator) -> [Int64] {
        guard count > 0, !pool.isEmpty else { return [] }
        var result: [Int64] = []
        var available = unpicked(pool, avoiding: avoiding)
        for _ in 0..<count {
            if available.isEmpty {
                startNewRound(poolSize: pool.count)
                available = unpicked(pool, avoiding: avoiding.union(result))
                // A library smaller than the list: anything not already in it, then anything.
                if available.isEmpty { available = pool.filter { !avoiding.contains($0) && !result.contains($0) } }
                if available.isEmpty { available = pool }
            }
            let index = Int.random(in: 0..<available.count, using: &rng)
            available.swapAt(index, available.count - 1)
            let id = available.removeLast()
            result.append(id)
            played.append(id)
        }
        return result
    }

    /// Tracks in `pool` that this round has not picked yet.
    private func unpicked(_ pool: [Int64], avoiding: Set<Int64>) -> [Int64] {
        let taken = avoiding.union(played).union(carried)
        return pool.filter { !taken.contains($0) }
    }

    private mutating func startNewRound(poolSize: Int) {
        carried = Array(played.suffix(min(Self.carryLimit, poolSize / 2)))
        played = []
    }
}
