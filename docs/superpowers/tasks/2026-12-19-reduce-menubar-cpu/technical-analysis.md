# Technical Research

**Task**: menubar cpumonitor statusitem renderer
**Generated**: 2026-12-19
**Research path**: filesystem

---

## 1. Original Context

Reduce CPU of the manc macOS menu bar app (Swift). Requirements: (1) skip statusItem image updates when per-cell opacity quantized to ~10-16 levels is unchanged, and only update CPU menu line when whole-number percent changes (StatusMenuController.swift:59, MatrixRenderer); (2) fixed-width NSStatusItem using MatrixGeometry.imageSize(for:) instead of variableLength; (3) pause sampling on NSWorkspace screensDidSleep/sessionDidResignActive, resume on wake/becomeActive; plus CPUMonitor.swift fixes: `total` -> public private(set), drop redundant `await MainActor.run` (line 34), Task.sleep with tolerance 200ms. Tests required. Out of scope: configurable interval, menu-open-only updates.

---

## 2. Codebase Findings

### Existing Implementations
Package: SwiftPM, tools 6.0, macOS 14; targets `mancCore` (lib), `manc` (exe), `mancCoreTests`. No third-party deps.

**Purpose: avoid redundant redraws / menu text updates**
- `Sources/manc/StatusMenuController.swift:57-65` `observeLoad()`: `withObservationTracking` reads `monitor.loads` and `monitor.total`; every change (each 1 s sample) re-renders `MatrixRenderer.image(loads:)` and assigns `button.image` (line 59), and sets `cpuItem.title` (line 60, `Int((total*100).rounded())%`). No comparison with previous values. onChange re-arms via `Task { @MainActor }`.
- `Sources/mancCore/MatrixRenderer.swift:10-32` `image(loads:)`: builds a lazy-drawing `NSImage` (drawing closure), template; per cell mean of `layout.coreRange`, `MatrixStyle.alpha(forLoad:)` unquantized. Only consumer: StatusMenuController:59 (+ tests).
- `Sources/mancCore/GridLayout.swift:91-101` `MatrixStyle.alpha`: linear `idleAlpha 0.2 … 1.0`, clamps, NaN→idle. No quantization exists anywhere (grep "quantiz" none).

**Purpose: status item width**
- `StatusMenuController.swift:13` `statusItem(withLength: variableLength)`. `MatrixGeometry.imageSize(for:)` at `GridLayout.swift:65` (width depends on `GridLayout.forCoreCount`, max width const 47 declared at :55 but not used in the function). Core count is known only via `monitor.loads.count` (initially sampled in `CPUMonitor.init`).

**Purpose: stop sampling when display/session inactive**
- `CPUMonitor.start/stop` (`Sources/mancCore/CPUMonitor.swift:25-48`) already provide idempotent start/cancel. Callers: `MancApp.swift:11` `monitor.start()` only; `stop()` called only in tests. No NSWorkspace notification observers anywhere (grep Sleep/Workspace: only `NSWorkspace.shared.open` at StatusMenuController:81).
- `CPUMonitor.sample()` is also public and called by `init` (baseline).

**Other touched code**
- `CPUMonitor.swift:8` `public var total` (written only inside `sample()` line 22; tests read it at CPUMonitorTests:29,36,42). Lines 29-42: unstructured `Task { while … Task.sleep(for:) … await MainActor.run { self.sample() } }`; `Task` inherits MainActor from the `@MainActor` class so `MainActor.run` is redundant. Line 34 = the `MainActor.run`. No tolerance used today.
- `Sources/manc/MancApp.swift` — wiring (creates monitor, controller, `app.run()`).

### Decisions Already in the Code
- UI code lives in the `manc` executable target (not unit-tested); logic that is testable lives in `mancCore`. Convention: pure logic in `mancCore` with Swift Testing tests.
- Native `NSMenu` instead of SwiftUI MenuBarExtra (`StatusMenuController.swift:7-8`, recorded reason: highlight offset).
- Observation framework (`@Observable` + `withObservationTracking`) chosen over Combine/timers for UI refresh; re-arm pattern at :61-64 with comment on "before new value stored".
- `start` guard `samplingTask == nil` makes repeated start a no-op (tested).
- `Task.sleep(for:)` loop chosen over `Timer`/DispatchSource; reason none found.
- Template image, black with varying alpha (`MatrixRenderer.swift:23,30`).

### Task Statements Checked Against the Code
- "StatusMenuController.swift:59" is the image update: holds.
- "`MatrixGeometry.imageSize(for:)`": holds, but it lives in `GridLayout.swift:65`, not MatrixRenderer; takes a `GridLayout`, so needs core count.
- "`total` -> public private(set)": holds that it is currently `public var` (CPUMonitor:8); no external writers found (only `sample()`), tests only read.
- "line 34 redundant `await MainActor.run`": holds (class is `@MainActor`; Task inherits isolation).
- "Task.sleep with tolerance 200ms": `Task.sleep(for:tolerance:clock:)` API exists on macOS 13+; current code passes none. Unverified here: actual CPU impact (needs profiling).
- Out of scope "configurable interval": `start(interval:)` already has a parameter (default 1 s); MancApp doesn't pass one.
- "per-cell opacity ~10-16 levels": no existing quantization; MatrixStyle.alpha is continuous.

### Consumers of Changed Contracts
- `CPUMonitor.total`: read by StatusMenuController:60 and CPUMonitorTests:29,36,42; no writers outside the class. Tests use `@testable import`, reads unaffected.
- `MatrixRenderer.image(loads:)`: StatusMenuController:59; MatrixRendererTests:44,54,63,68,76.
- `MatrixStyle.alpha(forLoad:)`: MatrixRenderer:20; GridLayout tests/renderer tests (pixel alpha check at MatrixRendererTests:49).
- `CPUMonitor.start/stop`: MancApp:11; CPUMonitorTests:45-56 (relies on real sleeping 20 ms interval, ~150 ms window; a 200 ms tolerance could alter timing in that test and its `readCount <= calls + 1` assertion).
- `statusItem.length`: only set at creation (:13).

### Architecture and Layers Affected
App/UI layer (`manc`: StatusMenuController, MancApp) and core layer (`mancCore`: CPUMonitor, MatrixRenderer, GridLayout/MatrixStyle).

### Integration Points
AppKit `NSStatusItem`/`NSMenu`/`NSWorkspace` (new notifications would be on `NSWorkspace.shared.notificationCenter`), Observation framework, `host_processor_info` via MachTickSource.

### Patterns and Conventions
`@MainActor` classes, `@Observable`, `public private(set)` for `loads`, Swift Testing (`@Test`, `#expect`), FakeSource `TickSource` stub for injecting ticks.

---

## 3. Documentation Findings

### Guides and Architecture Docs
`.ai-run/guides/quality-gates.md` (gates: `swift build`, `swift test`); `ticket-tracker.md`. Prior plan: `docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md`; reviews in `docs/superpowers/reviews/`.

### Architectural Decisions
No ADRs found.

### Derived Conventions
Doc comments (`///`) on public API; small files per concern.

---

## 4. Testing Landscape

### Existing Coverage
`CPUMonitorTests` (baseline, sample, empty, start/stop), `MatrixRendererTests` (size, template, pixel alpha, partial rows, empty, grouping), `GridLayoutTests`, `LoadCalculatorTests`, `MachTickSourceTests`.

### Testing Framework and Patterns
Swift Testing; `FakeSource` (`@unchecked Sendable`, counts reads); render tests inspect bitmap pixels.

### Coverage Gaps
`StatusMenuController` and `MancApp` (executable target) have no tests; no test target depends on `manc`. No tests for quantization, sleep/wake handling, or fixed width. Start/stop test is timing-based.

---

## 5. Configuration and Environment

### Environment Variables
None found.

### Configuration Files
`Package.swift`; `Resources/` (app bundle assets); `scripts/` (icon, packaging).

### Feature Flags and Deployment Concerns
None found. App is `.accessory` policy (no Dock icon).

---

## 6. Risk Indicators

- Speculative: change-detection logic (quantized key, last percent) has no home in tested `mancCore` unless placed there; StatusMenuController is untested.
- Speculative: `withObservationTracking` re-arms on any change of `loads` or `total`; skipping image/title work is separate from the observation firing.
- Speculative: fixed width needs core count, known only after first sample; layout can't change at runtime in practice but code doesn't assume that.
- Speculative: NSWorkspace observers need removal/retention and main-actor handling under Swift 6 strict concurrency (Sendable notification closures).
- Speculative: tolerance of 200 ms vs 20 ms test interval may make `startSamplesPeriodically` flaky.
- Image is a lazily drawn `NSImage` closure; test pixel checks force draw — equality of quantized state must not rely on image identity.
- Pause/resume pairs (sleep + resignActive, wake + becomeActive) can overlap; `start` is idempotent, `stop` is safe when nil.

---

## 7. Summary for Complexity Assessment

Small, local change: two layers (executable's StatusMenuController/MancApp and mancCore's CPUMonitor/MatrixRenderer/GridLayout), roughly 4–5 source files, no new dependencies, config or schema. All required APIs (idempotent start/stop, `imageSize(for:)`, `MatrixStyle.alpha`) already exist; quantization and workspace observers are new code with no existing precedent.

Test posture: mancCore is well covered with Swift Testing and a FakeSource; the UI controller has no tests and no test target, so notification handling and menu-title/image skipping are only testable if logic sits in mancCore or a new target is added. The existing timing-based start/stop test is sensitive to sleep tolerance.

Key risks: Swift 6 concurrency in observer closures, no existing quantization, untested controller, timing flakiness.

---

## 8. External References

None named by the task
