import Foundation

/// The sliding window of dynamic mode and Library Radio: a few played tracks stay before the
/// current one (for Previous) and a fixed number of new ones follow it.
public enum DynamicWindow {
    /// How many items to drop from the front and how many to add at the end of a list of `count`
    /// items whose current item is at `activeIndex` (nil: nothing is current yet).
    public static func plan(count: Int, activeIndex: Int?, previous: Int, upcoming: Int) -> (trimFront: Int, add: Int) {
        let count = max(0, count)
        let index = activeIndex.flatMap { (0..<count).contains($0) ? $0 : nil } ?? -1
        let trim = max(0, index - max(0, previous))
        let following = count - index - 1
        return (trim, max(0, max(0, upcoming) - following))
    }
}
