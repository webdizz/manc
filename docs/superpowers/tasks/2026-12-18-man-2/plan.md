# MAN-2 Grid Layout, Geometry and Alpha Mapping Implementation Plan

> **For agentic workers:** Steps use checkbox (`- [ ]`) syntax for tracking. Implement tasks in order; they share two files.

**Goal:** Turn a logical core count into a capped rows × columns grid, size it to the 18 pt menu bar and a 47 pt width budget, and map 0…1 load to pixel alpha — all pure `MancCore` arithmetic.

**Architecture:** One new file `Sources/MancCore/GridLayout.swift` (`GridLayout`, `MatrixGeometry`, `MatrixStyle`) and one new test file `Tests/MancCoreTests/GridLayoutTests.swift`. No existing file changes. `import CoreGraphics` only; no AppKit.

**Tech Stack:** Swift 6 (swift-tools-version 6.0), macOS 14, Swift Testing (`import Testing`, `@testable import MancCore`).

**Spec:** `docs/superpowers/tasks/2026-12-18-man-2/spec.md` (supersedes the plan's `forCoreCount` table: 6-column cap and core-sharing via `coreRange`).

## Global Constraints

- Swift 6 language mode, macOS 14, no third-party dependencies.
- Row thresholds `n <= 4 ? 1 : n <= 16 ? 2 : n <= 27 ? 3 : 4`; `maxHeight = 18`, `gap = 1`, `maxCell = 7`, `maxWidth = 47`; `idleAlpha = 0.2`.
- Columns: `min(6, (n + rows − 1) / rows)`; `maxColumns = 6`.
- Commit per task using the repository's existing convention; the ticket commit is `add grid layout, geometry and alpha mapping`, staging the two new files with `git add` (not `git commit -am`, which skips untracked files).

## Review Focus

1. Odd counts 1, 7, 10: last row is partial (`columns·rows − n < columns`). Test in T1.
2. Counts above capacity (13–16, 19–24, 25–32, 128): every core lands in some cell via `coreRange`, no core dropped. Test in T1.
3. Fit at every count 1…64 and 128: height ≤ 18, width ≤ 47. Test in T2.
4. Load NaN, below 0, above 1: alpha in `[0.2, 1.0]`, NaN → 0.2. Test in T3.
5. `n = 0` (and negative): treated as one cell. Test in T1.

## Negative constraints

- No change to `CPUTicks.swift`, `LoadCalculator`, `Package.swift`, `Sources/Manc` — honored by T1–T3 (two new files only).
- No AppKit/`NSImage` in `GridLayout.swift` — honored by T1–T3 (`import CoreGraphics` only).
- Row thresholds and `maxHeight`/`gap`/`maxCell` not changed — honored by T1, T2.
- No drop of cores and no cell below 3 pt to fit — honored by T1 (`coreRange`) and T2 (sizes from the formula).
- No P/E grouping; host order only — honored by T1 (`coreRange` slices by index).
- No `git commit -am` — honored by T3 final step.
- NaN not clamped by `min`/`max` first — honored by T3 (guard before clamp).

## Tasks

### T1 — Grid layout rule and cell-to-core ranges

**Files:**
- Create: `Sources/MancCore/GridLayout.swift`
- Create: `Tests/MancCoreTests/GridLayoutTests.swift`

**Interfaces:**
- Produces: `public struct GridLayout: Equatable, Sendable` with `public let columns: Int`, `public let rows: Int`, internal `init(columns: Int, rows: Int)`, `public static let maxColumns = 6`, `public static func forCoreCount(_ n: Int) -> GridLayout`, `public var capacity: Int` (`columns * rows`), `public func coreRange(forCell c: Int, coreCount n: Int) -> Range<Int>`.

- [ ] **Step 1: Write the failing tests** — parameterized `@Test(arguments:)` over `(n, columns, rows)`: 1→1×1, 4→4×1, 7→4×2, 10→5×2, 12→6×2, 14→6×2, 16→6×2, 20→6×3, 24→6×3, 32→6×4. Add: `forCoreCount(0) == GridLayout(columns: 1, rows: 1)`; partial-row check for 1, 7, 10 (`columns·rows − n < columns`); for 10 cores every cell `c` in `0..<10` gives `coreRange == c..<c+1`; for 14 cores cell 0 → `0..<1`, cell 11 → `12..<14`, union over `0..<12` equals `0..<14`.
- [ ] **Step 2: Run to verify failure** — `swift test --filter GridLayoutTests`. Expected: compile failure, `GridLayout` not defined.
- [ ] **Step 3: Implement** `GridLayout` in `GridLayout.swift` per the spec's `forCoreCount` and `coreRange` rules (integer ceiling for columns; `k = min(max(n,1), capacity)`, `lo = c·n'/k`, `hi = (c+1)·n'/k`, empty range for `c ≥ k`). Doc comments on public API (`///`), matching `CPUTicks.swift` style.
- [ ] **Step 4: Run to verify pass** — `swift test --filter GridLayoutTests`. Expected: T1 tests PASS.

Test-first: yes — parameterized layout table (1…32 cases) and `coreRange` 14-core union fail until `GridLayout` exists.

### T2 — Matrix geometry

**Files:**
- Modify: `Sources/MancCore/GridLayout.swift` (add `MatrixGeometry`)
- Modify: `Tests/MancCoreTests/GridLayoutTests.swift` (add geometry tests)

**Interfaces:**
- Consumes: `GridLayout` (T1).
- Produces: `public enum MatrixGeometry` with `static let maxHeight: CGFloat = 18`, `gap: CGFloat = 1`, `maxCell: CGFloat = 7`, `maxWidth: CGFloat = 47`; `static func cellSize(rows: Int) -> CGFloat`; `static func imageSize(for layout: GridLayout) -> CGSize`; `static func cellRect(index: Int, layout: GridLayout) -> CGRect`.

- [ ] **Step 1: Write the failing tests** — fit sweep over `1…64` and `128`: `imageSize(for: .forCoreCount(n))` has height ≤ 18 and width ≤ 47, and `coreRange` over cells `0..<capacity` covers `0..<n` exactly once. 10-core geometry: `imageSize` = 39×15; `cellRect(index: 0)` = (0, 8, 7, 7); `cellRect(index: 6)` = (8, 0, 7, 7).
- [ ] **Step 2: Run to verify failure** — `swift test --filter GridLayoutTests`. Expected: compile failure, `MatrixGeometry` not defined.
- [ ] **Step 3: Implement** `MatrixGeometry` in `GridLayout.swift`: `cellSize = min(maxCell, floor((maxHeight − (rows−1)·gap) / rows))`; width `columns·cell + (columns−1)·gap`; height `rows·cell + (rows−1)·gap`; `cellRect` row-major with `x = col·(cell + gap)`, `y = height − (row+1)·cell − row·gap`.
- [ ] **Step 4: Run to verify pass** — `swift test --filter GridLayoutTests`. Expected: T1 and T2 tests PASS.

Test-first: yes — fit sweep (1…64, 128) and 10-core 39×15 geometry fail until `MatrixGeometry` exists.

### T3 — Alpha mapping

**Files:**
- Modify: `Sources/MancCore/GridLayout.swift` (add `MatrixStyle`)
- Modify: `Tests/MancCoreTests/GridLayoutTests.swift` (add alpha tests)

**Interfaces:**
- Produces: `public enum MatrixStyle` with `public static let idleAlpha: Double = 0.2`; `public static func alpha(forLoad load: Double) -> Double`.

- [ ] **Step 1: Write the failing tests** — `alpha(forLoad:)`: 0 → 0.2; 1 → 1.0 (exact `==`); 0.5 → 0.6 (tolerance 1e-9); −1 → 0.2; 2 → 1.0; `Double.nan` → 0.2.
- [ ] **Step 2: Run to verify failure** — `swift test --filter GridLayoutTests`. Expected: compile failure, `MatrixStyle` not defined.
- [ ] **Step 3: Implement** `MatrixStyle.alpha`: `guard !load.isNaN else { return idleAlpha }`, then `idleAlpha + (1 − idleAlpha)·min(max(load, 0), 1)`. NaN check must precede the clamp because `min`/`max` propagate NaN.
- [ ] **Step 4: Run to verify pass** — `swift test --filter GridLayoutTests`. Expected: all GridLayoutTests PASS. If `alpha(forLoad: 1) == 1.0` fails on rounding, change only that assertion to a tolerance.
- [ ] **Step 5: Commit** — stage with `git add Sources/MancCore/GridLayout.swift Tests/MancCoreTests/GridLayoutTests.swift` and commit with message `add grid layout, geometry and alpha mapping`.

Test-first: yes — alpha cases (0, 1, 0.5, −1, 2, NaN) fail until `MatrixStyle` exists.
