import AppKit
import CoreGraphics

/// Renders per-core CPU load as a template NSImage suitable for the menu bar.
public enum MatrixRenderer {
    /// Renders an array of per-core loads (each in 0...1) as a monochrome
    /// template image. Each cell's alpha is determined by that core's load.
    /// When there are more cores than cells, cores are grouped per cell and
    /// the cell shows their mean load. Unused cells are left transparent.
    public static func image(loads: [Double]) -> NSImage {
        let layout = GridLayout.forCoreCount(loads.count)
        let size = MatrixGeometry.imageSize(for: layout)

        let image = NSImage(size: size, flipped: false) { _ in
            // Fill each cell with black at the alpha of its cores' mean load.
            for cell in 0..<layout.capacity {
                let range = layout.coreRange(forCell: cell, coreCount: loads.count)
                guard !range.isEmpty else { continue }
                let mean = loads[range].reduce(0, +) / Double(range.count)
                let alpha = MatrixStyle.alpha(forLoad: mean)
                let rect = MatrixGeometry.cellRect(index: cell, layout: layout)

                NSColor.black.withAlphaComponent(alpha).setFill()
                NSBezierPath(rect: rect).fill()
            }

            return true
        }

        image.isTemplate = true
        return image
    }
}
