# Technical Research

**Task**: grid layout geometry alpha mapping (Swift, MancCore)
**Generated**: 2026-12-18T12:05:50Z
**Research path**: filesystem

---

## 1. Original Context

```
T2: Grid layout, geometry and alpha mapping

Plan: docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md — Task 2 (TDD; test code in the plan).

Files: Sources/MancCore/GridLayout.swift, Tests/MancCoreTests/GridLayoutTests.swift

Produces:
- GridLayout.forCoreCount(n): n<1→1; rows = n<=4 ? 1 : n<=16 ? 2 : n<=27 ? 3 : 4; columns = ceil(n/rows). Internal memberwise init for tests.
- MatrixGeometry (maxHeight 18, gap 1, maxCell 7; cellSize, imageSize, cellRect — row-major, row 0 at top in non-flipped coords)
- MatrixStyle.alpha(forLoad:) = 0.2 + 0.8*clamp(load), NaN → 0.2

Acceptance:
- swift test --filter GridLayoutTests passes (parameterized layouts 1…32, fit ≤18pt for 1…64, 10-core geometry 39×15, alpha mapping)
- Review focus #4 (odd core counts) covered
- Commit: "add grid layout, geometry and alpha mapping"
```

---

## 2. Codebase Findings

### Existing Implementations

Purpose A — *Turn the core count into a rows×columns matrix that fits the menu bar.*
- None found. Searched `GridLayout|MatrixStyle|MatrixGeometry|forCoreCount|alpha(` across `*.swift`: no hits.
- Nearest related code: `Sources/Manc/MancApp.swift` is a placeholder (`@main struct MancApp { static func main() {} }`), so nothing consumes a layout yet.

Purpose B — *Turn per-core load in 0...1 into a visible pixel brightness.*
- None found (same search as A). The load producer exists: `Sources/MancCore/CPUTicks.swift:24` `LoadCalculator.update(_:) -> [Double]`, which returns `busy / total` per core (`CPUTicks.swift:38`) and zeros on first sample or core-count change (`CPUTicks.swift:26-27`). Its output is `0...1` by construction; there is no explicit clamp and no NaN guard beyond `guard total > 0` (`CPUTicks.swift:37`).
- Its only consumer today is `Tests/MancCoreTests/LoadCalculatorTests.swift` (7 `@Test` functions).

Purpose C — *Geometry of cells inside the 18 pt menu bar height.*
- None found. No CGRect/CGSize geometry code in `Sources/`.

Other touched code: none. `Package.swift` declares `MancCore` (library), `Manc` (executable), `MancCoreTests` (test target), `swift-tools-version: 6.0`, `.macOS(.v14)`, no third-party dependencies. The new files `Sources/MancCore/GridLayout.swift` and `Tests/MancCoreTests/GridLayoutTests.swift` do not exist yet.

### Decisions Already in the Code

- **Public value types, `Sendable`, `Equatable`** — `CPUTicks.swift:2` (`public struct CPUTicks: Equatable, Sendable`), `CPUTicks.swift:17` (`public struct LoadCalculator: Sendable`). Convention: library types are `public` with explicit `public init`, as in `CPUTicks.swift:10-12`. The plan's `GridLayout` follows this shape; its test-only initializer is internal by default because the plan specifies it as internal.
- **Wrapping arithmetic for counters** — `CPUTicks.swift:30-34` uses `&-` with a comment. Convention for 32-bit counters; the grid code has no counters.
- **Defensive zeros over optionals / throws** — `CPUTicks.swift:26-27` returns zeros sized to input rather than failing when there is no baseline. Recorded as a review-focus item in the plan (Review Focus #1 and #3), not as an ADR.
- **Test framework** — Swift Testing (`import Testing`, `@Test`, `#expect`), `@testable import MancCore`, file-private helper `private func ticks(...)` (`LoadCalculatorTests.swift` end). A new test file would follow the same pattern.
- Alternative for layout rules: none in code. Row thresholds (`4 / 16 / 27`) and `maxHeight`/`gap`/`maxCell` exist only in the plan.

### Task Statements Checked Against the Code

- "Task 1 runs `git init`" (plan Task 1, Step 1) — **holds**. Branch `man-2` at commit `03ea1b1 scaffold package, add per-core load calculator` (5 files; `git show --stat HEAD`).
- "Commit: `add grid layout, geometry and alpha mapping`" (ticket) — **unverified** for this run; no commit exists yet. Plan Task 2 Step 5 literally says `git commit -am`, which does **not** stage new untracked files (`GridLayout.swift`, `GridLayoutTests.swift`); the plan's own parenthetical says to `git add` first. Settle by running `git add` on the two new files before committing.
- Plan Task 2 expected geometry for 10 cores (5×2, cell 7, size 39×15) — **holds by hand-check**: cell = `min(7, floor((18-1)/2)) = 7`; width = `5·7 + 4·1 = 39`; height = `2·7 + 1 = 15`. `cellRect(0)` = (0, 8, 7, 7) and `cellRect(6)` = (8, 0, 7, 7) under the stated y-formula.
- Plan rule "fit ≤18 pt for 1…64" — **holds by hand-check** for the row thresholds in the ticket: cell size per row count gives heights r=1 → 7, r=2 → 15, r=3 → 17, r=4 → 15 (all ≤ 18). Not yet executed.
- Plan `alpha(forLoad: 1) == 1.0` with exact `==` — **unverified by run**. Depends on floating rounding of `0.2 + (1 - 0.2) * 1`; see Risk Indicators.
- Ticket "Review focus #4 covered" — **unverified**; plan Review Focus #4 lists odd counts (1, 7, 10, 12, 14, 20, 24). The plan's layout test covers 1, 7, 10, 14, 24 (fit test) and 10, 12, 14, 20, 24 (layout test); 1 and 7 are covered by the fit test. The plan has no explicit test for "last row partial" beyond column count arithmetic.

### Consumers of Changed Contracts

- `GridLayout`, `MatrixGeometry`, `MatrixStyle` — new symbols. Searched repository-wide: **none found** (no existing dependents). Downstream consumers are planned by the plan, not present: `MatrixRenderer` (Task 3) per plan Interfaces, which is not in this ticket.
- `LoadCalculator.update` output (`[Double]`) — the input the alpha mapping will consume in Task 3. Existing consumer: `LoadCalculatorTests.swift` only. Still gets what it expects (unchanged by this task).

### Architecture and Layers Affected

- Layer: `MancCore` pure logic (no UI, no Mach). Components: new `GridLayout.swift` (`GridLayout`, `MatrixGeometry`, `MatrixStyle`). Imports `CoreGraphics` only (plan). No I/O.
- `Manc` executable untouched (placeholder).

### Integration Points

- None in this ticket. The plan's later tasks connect this layer to `MatrixRenderer` (AppKit `NSImage`) and `CPUMonitor` (Mach).

### Patterns and Conventions

- Pure value types with memberwise/explicit init; `static` helpers on `enum` namespaces (plan's `MatrixGeometry`, `MatrixStyle` as caseless enums; `LoadCalculator` uses a struct with state). Swift 6 language mode per `Package.swift` (`swift-tools-version: 6.0`).

---

## 3. Documentation Findings

### Guides and Architecture Docs

- No `.ai-run/guides/` directory found. The only design doc is the plan `docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md` (read in full; see Section 8).

### Architectural Decisions

- Plan Global Constraints: monochrome template image, alpha-only load encoding, 18 pt max height, minimum macOS 14. Recorded in the plan only; no ADR files.

### Derived Conventions

- Derived from `CPUTicks.swift` and `LoadCalculatorTests.swift`: `public` types, doc comments on public API (`///`), Swift Testing, file-private test helpers.

---

## 4. Testing Landscape

### Existing Coverage

- `Tests/MancCoreTests/LoadCalculatorTests.swift` — 7 tests covering first sample, per-core load, nice-as-busy, identical samples (no NaN), UInt32 wraparound, core-count change, empty input.
- No test covers `GridLayout`, `MatrixGeometry`, or `MatrixStyle` (symbols do not exist).

### Testing Framework and Patterns

- Swift Testing (`import Testing`). Parameterized tests via `@Test(arguments:)` are used in the plan's Task 2 (not yet in the repo). Helper: `private func ticks(...)` in `LoadCalculatorTests.swift`.
- Toolchain/Xcode version not verified in this run.

### Coverage Gaps

- All of Task 2's surface: layout rule per count, geometry, alpha. The plan's test list for this task is the only coverage planned.
- Not in plan Task 2: an explicit `n = 0` geometry assertion beyond `forCoreCount(0)`; no test of `cellSize` at `rows = 4` for the 3 pt case; no test for a `load` of `+infinity` or `-infinity` (clamp handles them, untested).

---

## 5. Configuration and Environment

### Environment Variables

- None found in or adjacent to this feature area (no `getenv`/`ProcessInfo.environment` in `Sources/`).

### Configuration Files

- `Package.swift` — targets and platform (`.macOS(.v14)`, tools 6.0). Governs the test target `MancCoreTests` that will run `swift test --filter GridLayoutTests`.
- `.gitignore` — `.build/`, `build/`, `.swiftpm/`.

### Feature Flags and Deployment Concerns

- None found. Deployment is out of scope for this ticket (plan Task 5 bundling).

---

## 6. Risk Indicators

- **Exact float equality in alpha test.** Plan asserts `MatrixStyle.alpha(forLoad: 1) == 1.0` and `alpha(forLoad: 0) == 0.2` with `==`; the 0.5 case uses tolerance. Speculative: `0.2 + (1 - 0.2) * 1.0` may not round to exactly `1.0` in IEEE double, so the test could fail for rounding reasons. See Section 2 (Task Statements).
- **Commit step does not stage new files.** Plan Task 2 Step 5 uses `git commit -am` (Section 2, Task Statements). New `GridLayout.swift` and `GridLayoutTests.swift` would be left out of the commit.
- **Odd-count coverage is by arithmetic, not by a partial-row assertion.** Review Focus #4 asks that the last row stay partial. The plan checks `columns*rows >= n` only; a partial row is not asserted for n = 7, 10, 14, 20, 24 beyond column counts.
- **Downstream clamp dependence.** `LoadCalculator` returns `busy/total` with no clamp (`CPUTicks.swift:38`). `alpha(forLoad:)` must clamp (plan) to keep alpha in range; the test list covers -1, 2 and NaN for alpha only.
- **Row thresholds are spec-fixed.** `rows = n<=4 ? 1 : n<=16 ? 2 : n<=27 ? 3 : 4` is given in the ticket; no code precedent. Speculative: layouts such as n = 5 yield a 2-row grid with a partial last row (`forCoreCount(5)` → 3 columns × 2 rows, one empty cell), which the renderer's transparent-cell rule (plan Task 3) must handle.
- **No `.ai-run/guides`.** Conventions are derived from two source files only; limited precedent.

---

## 7. Summary for Complexity Assessment

This task touches one layer (`MancCore` pure logic) and adds two new source files (`GridLayout.swift` and `GridLayoutTests.swift`) with three public enum/struct surfaces (`GridLayout`, `MatrixGeometry`, `MatrixStyle`). Change surface is small: no existing file changes, no dependents, no I/O, no third-party code. The layout arithmetic is closed-form and was hand-checked for the ticket's 10-core geometry (39×15) and the 1…64 fit bound (max height 17 pt at 3 rows).

Technical novelty is low. The codebase has one precedent for the style (`CPUTicks.swift`, Swift Testing, `public` value types), and the plan supplies the full test code. Test coverage posture is good for the scope: parameterized layout tests, a geometry check, and alpha mapping cases including NaN. Gaps are a partial-row assertion for odd counts and the exact-equality float assertion in the alpha test.

Key risk factors: the commit command in the plan would silently omit the new files; the exact `== 1.0` alpha assertion may fail on rounding and need a tolerance; Review Focus #4 relies on arithmetic rather than an explicit partial-row check. No external services, flags, or environment variables are involved.

---

## 8. External References

- `docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md` (named by the ticket; in repository, resolved at `/Users/webdizz/dev/projects/manc/docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md`) — **resolved**. Facts used: Task 2 interfaces (`GridLayout.forCoreCount` rule; `MatrixGeometry` constants `maxHeight 18`, `gap 1`, `maxCell 7`, `cellSize = min(maxCell, floor((maxHeight-(rows-1)*gap)/rows))`, `imageSize`, `cellRect` with `y = height - (row+1)*cell - row*gap`; `MatrixStyle.idleAlpha 0.2`, `alpha = idle + (1-idle)*clamp(load)`, NaN → idle); test code for `layoutForCoreCount` (10 parameterized cases), `layoutFitsAllCoresAndMenuBar` (1, 7, 10, 14, 24, 32, 64), `tenCoreGeometry`, `alphaMapping`; Review Focus #4 (odd counts 1, 7, 10, 12, 14, 20, 24); Global Constraints (macOS 14, arm64, monochrome template, `alpha = 0.2 + 0.8*clamp`).
- Addendum-named facts reference `/Users/webdizz/dev/projects/sandbox/codemie-public-skills/ai-packages/sdlc-factory/references/architecture/facts.md` — read; it governs the four facts-layer subsections above. Not a task-named source.
- No other paths or URLs named by the task.
