import AppKit
import CoreGraphics

/// Renders per-core CPU load as a template NSImage suitable for the menu bar.
public enum MatrixRenderer {
    /// Renders an array of per-core loads (each in 0...1) as a monochrome
    /// template image. Each cell's alpha is determined by that core's load.
    /// Unused cells in the last row are left transparent (alpha 0).
    public static func image(loads: [Double]) -> NSImage {
        let layout = GridLayout.forCoreCount(loads.count)
        let size = MatrixGeometry.imageSize(for: layout)

        let image = NSImage(size: size, flipped: false) { drawRect in
            // Fill each core's cell with black at the appropriate alpha.
            for (index, load) in loads.enumerated() {
                let alpha = MatrixStyle.alpha(forLoad: load)
                let rect = MatrixGeometry.cellRect(index: index, layout: layout)

                NSColor.black.withAlphaComponent(alpha).setFill()
                NSBezierPath(rect: rect).fill()
            }

            return true
        }

        image.isTemplate = true
        return image
    }
}
