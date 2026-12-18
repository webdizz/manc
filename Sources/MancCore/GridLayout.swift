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
    public static func forCoreCount(_ coreCount: Int) -> GridLayout {
        let count = max(coreCount, 1)
        let rows = count <= 4 ? 1 : count <= 16 ? 2 : count <= 27 ? 3 : 4
        let columns = min(maxColumns, (count - 1) / rows + 1)
        return GridLayout(columns: columns, rows: rows)
    }

    /// Total number of cells in the grid (`columns * rows`).
    public var capacity: Int {
        columns * rows
    }

    /// Range of core indices drawn in `cell`. Cores are split evenly across
    /// the used cells; cells past the used range return an empty range.
    public func coreRange(forCell cell: Int, coreCount coreTotal: Int) -> Range<Int> {
        let count = max(coreTotal, 1)
        let used = min(count, capacity)
        guard cell >= 0, cell < used else { return 0..<0 }
        // Split as count = quotient * used + remainder so no product exceeds Int.
        let quotient = count / used
        let remainder = count % used
        let lower = cell * quotient + cell * remainder / used
        let upper = (cell + 1) * quotient + (cell + 1) * remainder / used
        return lower..<upper
    }
}

/// Pixel geometry for drawing a `GridLayout` as a menu bar image.
public enum MatrixGeometry {
    /// Maximum image height in points, matching the menu bar height.
    public static let maxHeight: CGFloat = 18
    /// Space between adjacent cells, in points.
    public static let gap: CGFloat = 1
    /// Largest cell edge length, in points.
    public static let maxCell: CGFloat = 7
    /// Maximum image width in points.
    public static let maxWidth: CGFloat = 47

    /// Edge length of a square cell for a grid with `rows` rows, shrinking
    /// as rows are added so the image fits `maxHeight`.
    public static func cellSize(rows: Int) -> CGFloat {
        let rowCount = CGFloat(max(rows, 1))
        return min(maxCell, ((maxHeight - (rowCount - 1) * gap) / rowCount).rounded(.down))
    }

    /// Full image size for `layout`, including gaps between cells.
    public static func imageSize(for layout: GridLayout) -> CGSize {
        let cell = cellSize(rows: layout.rows)
        let columns = CGFloat(layout.columns)
        let rows = CGFloat(layout.rows)
        return CGSize(
            width: columns * cell + (columns - 1) * gap,
            height: rows * cell + (rows - 1) * gap
        )
    }

    /// Rectangle of the cell at `index` in a bottom-left origin coordinate
    /// system. Indices run row-major, so row 0 sits at the top of the image.
    public static func cellRect(index: Int, layout: GridLayout) -> CGRect {
        let cell = cellSize(rows: layout.rows)
        let size = imageSize(for: layout)
        let row = CGFloat(index / layout.columns)
        let col = CGFloat(index % layout.columns)
        return CGRect(
            x: col * (cell + gap),
            y: size.height - (row + 1) * cell - row * gap,
            width: cell,
            height: cell
        )
    }
}

/// Maps per-core load to the opacity used to draw a matrix cell.
public enum MatrixStyle {
    /// Opacity of a fully idle cell, so idle cores stay visible.
    public static let idleAlpha: Double = 0.2

    /// Opacity for `load`, scaled linearly from `idleAlpha` at 0 to 1.0 at 1.
    /// Values outside 0...1 are clamped; NaN maps to `idleAlpha`.
    public static func alpha(forLoad load: Double) -> Double {
        guard !load.isNaN else { return idleAlpha }
        return idleAlpha + (1 - idleAlpha) * min(max(load, 0), 1)
    }
}
