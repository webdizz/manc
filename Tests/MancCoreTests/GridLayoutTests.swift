import CoreGraphics
import Testing
@testable import MancCore

@Test(arguments: [
    (1, 1, 1), (4, 4, 1), (7, 4, 2), (10, 5, 2), (12, 6, 2),
    (14, 6, 2), (16, 6, 2), (20, 6, 3), (24, 6, 3), (32, 6, 4),
])
func layoutForCoreCount(n: Int, columns: Int, rows: Int) {
    #expect(GridLayout.forCoreCount(n) == GridLayout(columns: columns, rows: rows))
}

@Test func zeroCoresTreatedAsOneCell() {
    #expect(GridLayout.forCoreCount(0) == GridLayout(columns: 1, rows: 1))
}

@Test(arguments: [1, 7, 10])
func partialRowsHoldFewerThanOneRowOfEmptyCells(n: Int) {
    let layout = GridLayout.forCoreCount(n)
    #expect(layout.columns * layout.rows - n < layout.columns)
}

@Test func tenCoresMapOneCellPerCore() {
    let layout = GridLayout.forCoreCount(10)
    for c in 0..<10 {
        #expect(layout.coreRange(forCell: c, coreCount: 10) == c..<(c + 1))
    }
}

@Test func fourteenCoresSpreadAcrossTwelveCells() {
    let layout = GridLayout.forCoreCount(14)
    #expect(layout.coreRange(forCell: 0, coreCount: 14) == 0..<1)
    #expect(layout.coreRange(forCell: 11, coreCount: 14) == 12..<14)
    var covered: [Int] = []
    for c in 0..<12 {
        covered += Array(layout.coreRange(forCell: c, coreCount: 14))
    }
    #expect(covered == Array(0..<14))
}

@Test(arguments: [13, 16, 19, 24, 25, 32, 128])
func overCapacityCoresAreAllCovered(n: Int) {
    let layout = GridLayout.forCoreCount(n)
    var covered: [Int] = []
    for c in 0..<layout.capacity {
        covered += Array(layout.coreRange(forCell: c, coreCount: n))
    }
    #expect(covered == Array(0..<n))
}

@Test(arguments: Array(1...64) + [128])
func matrixFitsMenuBarForCoreCount(n: Int) {
    let layout = GridLayout.forCoreCount(n)
    let size = MatrixGeometry.imageSize(for: layout)
    #expect(size.height <= MatrixGeometry.maxHeight)
    #expect(size.width <= MatrixGeometry.maxWidth)
    var covered: [Int] = []
    for c in 0..<layout.capacity {
        covered += Array(layout.coreRange(forCell: c, coreCount: n))
    }
    #expect(covered == Array(0..<n))
}

@Test func tenCoreMatrixImageSize() {
    let size = MatrixGeometry.imageSize(for: GridLayout.forCoreCount(10))
    #expect(size == CGSize(width: 39, height: 15))
}

@Test func tenCoreFirstCellAtTopLeft() {
    let rect = MatrixGeometry.cellRect(index: 0, layout: GridLayout.forCoreCount(10))
    #expect(rect == CGRect(x: 0, y: 8, width: 7, height: 7))
}

@Test func tenCoreCellIndexSixIsSecondRowSecondColumn() {
    let rect = MatrixGeometry.cellRect(index: 6, layout: GridLayout.forCoreCount(10))
    #expect(rect == CGRect(x: 8, y: 0, width: 7, height: 7))
}

@Test func negativeCoreCountTreatedAsOneCell() {
    let layout = GridLayout.forCoreCount(-3)
    #expect(layout == GridLayout(columns: 1, rows: 1))
    #expect(layout.coreRange(forCell: 0, coreCount: -3) == 0..<1)
}

@Test func alphaIdleLoadUsesIdleAlpha() {
    #expect(MatrixStyle.alpha(forLoad: 0) == 0.2)
}

@Test func alphaFullLoadIsOpaque() {
    #expect(MatrixStyle.alpha(forLoad: 1) == 1.0)
}

@Test func alphaHalfLoadIsMidpoint() {
    #expect(abs(MatrixStyle.alpha(forLoad: 0.5) - 0.6) < 1e-9)
}

@Test func alphaClampsBelowZero() {
    #expect(MatrixStyle.alpha(forLoad: -1) == 0.2)
}

@Test func alphaClampsAboveOne() {
    #expect(MatrixStyle.alpha(forLoad: 2) == 1.0)
}

@Test func alphaNaNFallsBackToIdle() {
    #expect(MatrixStyle.alpha(forLoad: Double.nan) == 0.2)
}
