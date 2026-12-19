# Reduce manc menu bar CPU — Implementation Plan

Spec: `spec.md`. Swift Testing, `swift build`/`swift test` gates (run by the calling flow, not tasks here).
Commit per task using the repository's existing convention.

### Task 1: CPUMonitor cleanups and tolerance

**Files:** `Sources/mancCore/CPUMonitor.swift:8,25-48`; `Tests/mancCoreTests/CPUMonitorTests.swift:45-56`

- [ ] Make `total` `public private(set)`.
- [ ] Change `start(interval:)` to `start(interval:tolerance:)`, default `.milliseconds(200)`; loop calls `sample()` directly (drop `await MainActor.run`) and uses `Task.sleep(for: interval, tolerance: tolerance)`.
- [ ] Update the existing start/stop test to pass `tolerance: .zero`; add a test that `start()` with defaults still samples (existing callers compile).

Test-first: yes — start/stop test calling `start(interval: .milliseconds(20), tolerance: .zero)` fails to compile until the parameter exists.

### Task 2: Change detector (mancCore)

**Files:** Create `Sources/mancCore/LoadChangeDetector.swift`, `Tests/mancCoreTests/LoadChangeDetectorTests.swift`

- [ ] New `public struct LoadChangeDetector` with `levels = 12`. `mutating func evaluate(loads: [Double], total: Double) -> (iconChanged: Bool, percentChanged: Bool)`.
- [ ] Per cell: reuse `GridLayout.forCoreCount` / `coreRange(forCell:coreCount:)` and mean as in `MatrixRenderer.swift:15-20`, apply `MatrixStyle.alpha(forLoad:)`, quantize to `Int((alpha*levels).rounded())`; key is `[Int]`. Percent is `Int((total*100).rounded())`. Store last accepted key/percent independently; first call reports both changed.
- [ ] Add `public static func statusItemWidth(coreCount:) -> CGFloat` = `MatrixGeometry.imageSize(for: GridLayout.forCoreCount(coreCount)).width` (used by Task 4).

Test-first: yes — tests for AC1 (identical → no change), AC2 (sub-level change no icon change; boundary crossing changes), AC3 (percent), AC4 (first call both), AC5 (width helper equals `imageSize` width for several core counts).

### Task 3: Sampling gate (mancCore)

**Files:** Create `Sources/mancCore/SamplingGate.swift`, `Tests/mancCoreTests/SamplingGateTests.swift`

- [ ] New `public struct SamplingGate` with two flags (screensAsleep, sessionResigned) and `isActive`. Mutators `screensDidSleep/Wake`, `sessionDidResign/BecomeActive` each return `Bool` — true only if `isActive` changed, so the caller stops/starts on transitions only.

Test-first: yes — sleep → inactive; wake after sleep+resign stays inactive until become-active; repeated same event returns false and leaves state (AC6).

### Task 4: Wire controller

**Files:** `Sources/manc/StatusMenuController.swift:13,57-65` and deinit/init; no tests (executable has no test target, per spec non-goals)

- [ ] Replace `variableLength` at line 13: create the item in `init` with `statusItemWidth(coreCount: monitor.loads.count)` as fixed length, computed once.
- [ ] Hold a `LoadChangeDetector`; in `observeLoad()` call `evaluate` inside the tracking closure (still reading `monitor.loads` and `monitor.total`), assign `button.image = MatrixRenderer.image(loads:)` only if `iconChanged`, set `cpuItem.title` only if `percentChanged`.
- [ ] Hold a `SamplingGate`; register four observers on `NSWorkspace.shared.notificationCenter` (`screensDidSleepNotification`, `screensDidWakeNotification`, `sessionDidResignActiveNotification`, `sessionDidBecomeActiveNotification`) with block-based `addObserver(forName:object:queue: .main)` whose closures hop via `Task { @MainActor }`. On a transition, call `monitor.stop()` (inactive) or `monitor.start()` (active). Retain tokens; remove in `deinit` (use `MainActor.assumeIsolated` or nonisolated token storage for Swift 6).

Test-first: no — AppKit wiring in the untested executable target; behavior is covered by Tasks 2–3.

## Negative-constraint pass

- No configurable interval: Task 1 only adds `tolerance`; `MancApp` unchanged and keeps default interval.
- No menu-open-only updates: Task 4 keeps continuous observation.
- No change to rendering/alpha/layout: Task 2 only reads them; image still from unquantized `MatrixRenderer.image(loads:)` (Task 4).
- No tests for AppKit wiring, no profiling: Task 4 is `Test-first: no`; no benchmark task.
- No resume forced sample: Task 4 only calls `start()`.
