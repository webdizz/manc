import CoreGraphics

/// Grid shape used to draw one cell per group of logical cores.
public struct GridLayout: Equatable, Sendable {
    /// Upper bound on columns, so cells stay readable on narrow menu bars.
    public static let maxColumns = 6

    /// Number of columns in the grid.
    public let columns: Int
    /// Number of rows in the grid.
    public let rows: Int

    init(columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
    }

    /// Picks the grid shape for `n` logical cores. Counts below one are treated as one.
    public static func forCoreCount(_ n: Int) -> GridLayout {
        let count = max(n, 1)
        let rows = count <= 4 ? 1 : count <= 16 ? 2 : count <= 27 ? 3 : 4
        let columns = min(maxColumns, (count + rows - 1) / rows)
        return GridLayout(columns: columns, rows: rows)
    }

    /// Total number of cells in the grid (`columns * rows`).
    public var capacity: Int {
        columns * rows
    }

    /// Range of core indices drawn in cell `c`. Cores are split evenly across
    /// the used cells; cells past the used range return an empty range.
    public func coreRange(forCell c: Int, coreCount n: Int) -> Range<Int> {
        let count = max(n, 1)
        let used = min(count, capacity)
        guard c >= 0, c < used else { return 0..<0 }
        let lo = c * count / used
        let hi = (c + 1) * count / used
        return lo..<hi
    }
}
