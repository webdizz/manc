# MAN-2 — Grid layout, geometry and alpha mapping

**Plan:** `docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md` — Task 2 (TDD; test code in the plan, updated by this spec where noted).
**Ticket:** kanboard manc-4317a6 / MAN-2.
**Analysis:** `technical-analysis.md` (Stage 1). Size: S (11).
**Review:** `arch-review/arch-review.local.json` (AR-1 … AR-3), rewrite for AR-3 (width bound).

## Intent

The menu bar shows one cell per logical CPU core. Turning a core count into a
rows × columns grid, sizing that grid to fit the 18 pt menu bar and a fixed width
budget, and turning a 0…1 load into a pixel alpha are pure arithmetic with no UI or
Mach dependency. This task delivers that arithmetic in `MancCore` so the renderer
(Task 3) can consume it.

## Scope

New files only; no existing file changes.

- `Sources/MancCore/GridLayout.swift` (`import CoreGraphics`)
  - `public struct GridLayout: Equatable, Sendable` with `public let columns: Int`,
    `public let rows: Int`, an **internal** memberwise-style `init(columns:rows:)`
    for tests, and `public static func forCoreCount(_ n: Int) -> GridLayout`.
  - `public static let maxColumns = 6` (the width cap, see Decisions).
  - `forCoreCount`: `n < 1` is treated as 1. `rows = n <= 4 ? 1 : n <= 16 ? 2 : n <= 27 ? 3 : 4`;
    `columns = min(maxColumns, (n + rows − 1) / rows)` (integer ceiling; `n / rows` would truncate).
    The last row may be partial.
  - `capacity = columns · rows` (at most 24 cells). When `n ≤ capacity` every core has its own cell.
  - `public func coreRange(forCell c: Int, coreCount n: Int) -> Range<Int>`: the host-order core
    indices shown in cell `c`. Let `n' = max(n, 1)` and `k = min(n', capacity)`. For `c < k`:
    `lo = c·n' / k`, `hi = (c+1)·n' / k` (integer division); for `c ≥ k` the range is empty.
    When `n' ≤ capacity` this is `c..<c+1`. Above capacity, consecutive slices cover `0..<n'` exactly once.
- `public enum MatrixGeometry` with `maxHeight = 18`, `gap = 1`, `maxCell = 7`, and
  `maxWidth = 47` (CGFloat):
  - `cellSize(rows:)` = `min(maxCell, floor((maxHeight − (rows−1)·gap) / rows))`.
  - `imageSize(for:)`: width = `columns·cell + (columns−1)·gap`; height = `rows·cell + (rows−1)·gap`.
    Because columns ≤ 6 and rows ≤ 4, width ≤ `maxWidth` for every core count (the maximum,
    47 pt, is the two-row layout with six 7 pt cells).
  - `cellRect(index:layout:)`: filled row-major (`row = index / columns`, `col = index % columns`).
    `x = col·(cell + gap)`. Row 0 is the top row in non-flipped AppKit coordinates:
    `y = height − (row+1)·cell − row·gap`.
- `public enum MatrixStyle` with `idleAlpha: Double = 0.2` and `alpha(forLoad:)` =
  `idleAlpha + (1 − idleAlpha)·clamp(load, 0, 1)`. NaN is tested first and maps to `idleAlpha`
  (`min`/`max` propagate NaN, so the guard must come before the clamp).
- `Tests/MancCoreTests/GridLayoutTests.swift` (Swift Testing, `@testable import MancCore`):
  - layout table (see Acceptance 2);
  - `forCoreCount(0)` equals 1×1;
  - fit sweep over 1…64 and 128 (Acceptance 3);
  - partial-row check for 1, 7, 10 (Acceptance 4);
  - 10-core geometry: image 39×15, `cellRect(0)` = (0,8,7,7), `cellRect(6)` = (8,0,7,7);
  - `coreRange` for 10 cores (each cell one core) and for 14 cores (cell 0 = 0..<1, cell 11 = 12..<14, union = 0..<14);
  - alpha mapping: 0 → 0.2, 1 → 1.0, 0.5 → 0.6 (tolerance), −1 → 0.2, 2 → 1.0, NaN → 0.2.

Out of scope: any `NSImage`/`MatrixRenderer` work (Task 3, which averages each cell's
`coreRange` loads), Mach sampling (Task 4), app bundling (Task 5).

## Acceptance criteria

1. `swift test --filter GridLayoutTests` passes.
2. Layouts (columns × rows): 1→1×1, 4→4×1, 7→4×2, 10→5×2, 12→6×2, 14→6×2, 16→6×2, 20→6×3, 24→6×3, 32→6×4.
   (The plan's values 14→7×2, 16→8×2, 20→7×3, 24→8×3, 32→8×4 exceed the cap and are replaced.)
3. For every n in 1…64 and for n = 128: the image height is ≤ 18 pt, the image width is ≤ 47 pt,
   and `coreRange` over cells `0..<capacity` covers `0..<n` exactly once.
4. Review focus #4 (odd counts), narrowed by the cap: for 1, 7 and 10 (all cores fit) the last row is
   partial (`columns·rows − n < columns`). For 12, 14, 20 and 24 the grid is full; 14, 20 and 24 share
   cells through `coreRange`, so every core is still displayed.
5. The 10-core geometry is 39×15 with the two stated cell rects, and each of its cells maps to one core.
6. Alpha mapping matches the formula, clamps out-of-range loads, and maps NaN to 0.2.
7. Commit with message `add grid layout, geometry and alpha mapping`, staging the two new files with `git add`
   (the plan's `git commit -am` would omit untracked files).

## Non-goals

- No change to `CPUTicks.swift`, `LoadCalculator`, `Package.swift` or `Sources/Manc`.
- No rendering, no `NSImage`, no AppKit import in `GridLayout.swift`.
- No change to the row thresholds (4 / 16 / 27) or to `maxHeight`, `gap`, `maxCell`.
- No grouping of cores by performance or efficiency type; cores are shown in host order.
- No configurable thresholds, cap or geometry constants; they are fixed by this spec.
- No handling of +∞/−∞ loads beyond what the clamp already gives.

## Decisions

- Bound the menu bar width with a column cap (47 pt for any core count) over leaving the width unbounded above 64 cores — user, answers AR-3.
- Cap at 6 columns over 4 (31 pt; cannot show the 10-core dev machine), 5 (39 pt; shows 10 cores but 11–16 cores would share 10 cells) and 8 (63 pt; barely bounds the 64-core width) — the widest cap that keeps the two-row layout at its 7 pt cell. The requester can change it to 5 by one constant if 39 pt is preferred.
- Above the cap, cores that do not get their own cell share cells as contiguous host-order slices (the renderer averages them) over dropping cores or shrinking cells below 3 pt.
- Row thresholds unchanged over raising them to reduce sharing (e.g. 3 rows from 13 cores). Thresholds were not changed, so no confirmation is needed; the cap leaves 13–16, 19–27 and 25+ cores sharing cells.
- Layout is a function of the core count only; cores are shown in host order, not grouped by performance/efficiency type (AR-1, root).
- Core identity is position: `loads[i]` is logical core `i` in host order and fills `cellRect(index: i)` when `n ≤ capacity` (AR-1, root).
- Exact `==` for the `alpha(forLoad: 1) == 1.0` assertion, over a tolerance — `0.2 + 0.8·1.0` rounds to 1.0 in IEEE double; if the run disagrees, switch that single assertion to a tolerance (implementation fallback, not a design change).
- Partial-row assertion for 1, 7, 10 only, over every odd count — 14, 20 and 24 are full under the cap (AR-2, narrowed by the cap).
- Fit sweep over 1…64 plus 128 (ticket acceptance names 1…64; 128 checks the width bound beyond the ticket) (AR-2).
- Internal `init(columns:rows:)` on `GridLayout`, over a public initializer — the plan specifies internal and tests use `@testable`.
- Public types follow `CPUTicks.swift:2` (`public struct … Sendable`) and Swift Testing style — the only convention in the repo.
- Commit with `git add` for the two new files, over the plan's `git commit -am`.

## Constraints

- Swift 6 language mode, macOS 14, no third-party dependencies (`Package.swift`).
- Pure value logic; no I/O.
- The cap changes the plan's Task 2 `forCoreCount` table; Task 2 of the plan must follow this spec.

## Open risks

- Exact float equality at `alpha(forLoad: 1)` may fail on rounding (see Decisions; fallback is in place).
- The renderer (Task 3) must leave unused cells of a partial last row transparent and average each cell's `coreRange`; this task only exposes the geometry and the mapping.
- Cells are shared above 12 cores (two rows), 18 (three rows) and 24 (four rows); a requester may prefer raising the row thresholds (a threshold change, which needs confirmation).
- The 47 pt width is computed from the geometry; it is not measured on macOS 14.
