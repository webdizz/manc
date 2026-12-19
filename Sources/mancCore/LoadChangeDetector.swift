import CoreGraphics

/// Decides whether a new load sample is visibly different from the last
/// accepted one, so the menu bar only redraws when something would change.
public struct LoadChangeDetector: Sendable {
    /// Number of opacity steps a cell is quantized to.
    public static let levels = 12

    private var lastKey: [Int]?
    private var lastPercent: Int?

    public init() {}

    /// Compares `loads` (quantized per cell) and `total` (whole percent)
    /// against the last accepted values and remembers the new ones.
    public mutating func evaluate(loads: [Double], total: Double) -> (iconChanged: Bool, percentChanged: Bool) {
        let layout = GridLayout.forCoreCount(loads.count)
        var key: [Int] = []
        key.reserveCapacity(layout.capacity)
        // With no cores there is nothing to average; an empty key avoids indexing an empty array.
        for cell in 0..<(loads.isEmpty ? 0 : layout.capacity) {
            let range = layout.coreRange(forCell: cell, coreCount: loads.count)
            guard !range.isEmpty else { continue }
            let mean = loads[range].reduce(0, +) / Double(range.count)
            let alpha = MatrixStyle.alpha(forLoad: mean)
            key.append(Int((alpha * Double(Self.levels)).rounded()))
        }
        let percent = Int((total * 100).rounded())

        let iconChanged = key != lastKey
        let percentChanged = percent != lastPercent
        lastKey = key
        lastPercent = percent
        return (iconChanged, percentChanged)
    }

    /// Width of the status item image for `coreCount` cores.
    public static func statusItemWidth(coreCount: Int) -> CGFloat {
        MatrixGeometry.imageSize(for: GridLayout.forCoreCount(coreCount)).width
    }
}
