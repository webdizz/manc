import Testing
import AppKit
@testable import MancCore

struct MatrixRendererTests {
    // MARK: - Test Helpers

    private func alphaAt(_ image: NSImage, _ point: CGPoint) -> Double {
        let size = image.size
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width),
            pixelsHigh: Int(size.height),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )
        guard let bitmap else { return 0 }

        let context = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        image.draw(at: .zero, from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()

        let pixelX = Int(point.x)
        let pixelY = Int(point.y)
        guard pixelX >= 0, pixelY >= 0, pixelX < Int(size.width), pixelY < Int(size.height) else {
            return 0
        }

        // Bitmap coordinates are top-down, matching point coordinates.
        guard let color = bitmap.colorAt(x: pixelX, y: pixelY) else { return 0 }
        return color.alphaComponent
    }

    // MARK: - Tests

    @Test func imageIsTemplateAndSized() {
        let img = MatrixRenderer.image(loads: Array(repeating: 0, count: 10))
        #expect(img.isTemplate)
        #expect(img.size == CGSize(width: 39, height: 15))
    }

    @Test func pixelAlphaFollowsLoad() {
        // 10 cores, 5x2: index 0 top-left, index 9 bottom-right
        var loads = Array(repeating: 0.0, count: 10)
        loads[0] = 1.0
        loads[9] = 0.5
        let img = MatrixRenderer.image(loads: loads)

        #expect(abs(alphaAt(img, CGPoint(x: 3, y: 3)) - 1.0) < 0.02)      // cell 0 (top-left)
        #expect(abs(alphaAt(img, CGPoint(x: 35, y: 11)) - 0.6) < 0.02)    // cell 9 (bottom-right)
        #expect(abs(alphaAt(img, CGPoint(x: 11, y: 3)) - 0.2) < 0.02)     // cell 1 idle
        #expect(alphaAt(img, CGPoint(x: 7, y: 3)) < 0.01)                 // gap column
    }

    @Test func partialLastRowLeavesTransparentCells() {
        let img = MatrixRenderer.image(loads: Array(repeating: 1, count: 7))  // 4x2, 1 empty
        #expect(alphaAt(img, CGPoint(x: 27, y: 11)) < 0.01)
    }

    @Test func emptyLoadsRendersSingleIdlePixel() {
        let img = MatrixRenderer.image(loads: [])
        #expect(img.size == CGSize(width: 7, height: 7))
    }

    @Test func coresBeyondCellCapacityAreAveragedIntoCells() {
        // 14 cores -> 6x2 grid (12 cells); cores 12 and 13 share the last cells.
        var loads = Array(repeating: 0.0, count: 14)
        loads[13] = 1.0
        let img = MatrixRenderer.image(loads: loads)
        // Last cell (bottom-right) averages cores 12 and 13: load 0.5 -> alpha 0.6.
        let size = img.size
        #expect(abs(alphaAt(img, CGPoint(x: size.width - 3, y: size.height - 3)) - 0.6) < 0.02)
    }
}
