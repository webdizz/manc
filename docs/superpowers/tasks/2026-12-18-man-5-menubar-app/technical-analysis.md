# Technical Research

**Task**: menubarextra smappservice cpumonitor matrixrenderer
**Generated**: 2026-12-18
**Research path**: filesystem

---

## 1. Original Context

task_context: MAN-5 "T5a: MenuBarExtra app, menu and Launch at Login". Files: Sources/Manc/MancApp.swift, Sources/Manc/MenuContent.swift, Sources/Manc/LaunchAtLogin.swift. Consumes CPUMonitor (Task 4) and MatrixRenderer.image(loads:) (Task 3). Do: `MancApp: App` with `@State monitor = CPUMonitor()`, `@State login = LaunchAtLogin()`; `MenuBarExtra { MenuContent(...) } label: { Image(nsImage: MatrixRenderer.image(loads: monitor.loads)) }.menuBarExtraStyle(.menu)`; `LaunchAtLogin` (@MainActor @Observable) wraps SMAppService.mainApp; setEnabled → register/unregister, errors → lastError, ALWAYS re-read isEnabled from status afterwards. Menu order: Toggle "Launch at Login" (+ "Login item: <error>" text when lastError) → Divider → "Quit Manc" (⌘Q). Acceptance: `swift build` and `swift test` pass, no Swift 6 concurrency warnings. Full plan: docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md (Task 5, steps 1-2 only; packaging/Info.plist belong to later tasks).

---

## 2. Codebase Findings

### Existing Implementations

**Purpose: show per-core CPU load as a menu-bar image**
- `Sources/MancCore/MatrixRenderer.swift:10` `public static func image(loads: [Double]) -> NSImage` — template image, per-cell alpha from mean load of grouped cores. Imports AppKit. Only consumer today: tests (`MatrixRendererTests`); none in `Sources/Manc`.
- `Sources/MancCore/CPUMonitor.swift` — `@MainActor @Observable public final class CPUMonitor`; `public private(set) var loads: [Double]`, `public var total: Double` (mean of loads), `init(source: any TickSource = MachTickSource())` (samples once in init), `start(interval: .seconds(1))` (idempotent; guarded by `samplingTask == nil`), `stop()`, `sample()`. Sampling does NOT begin until `start()` is called.

**Purpose: show CPU percentage in menu text**
- `CPUMonitor.total` (0...1) exists. Nothing displays it yet. The plan's Step 2 specifies `Text("CPU: NN%")` as first menu item; task_context omits it (see Statements).

**Purpose: launch at login**
- None found. Searched `SMAppService`, `ServiceManagement`, `LaunchAtLogin` across Sources and Tests.

**Purpose: app entry point**
- `Sources/Manc/MancApp.swift` — placeholder: `@main struct MancApp { static func main() {} }` (not an `App`). Only file in the `Manc` executable target.

**Other touched code**: `Package.swift` (swift-tools 6.0, macOS .v14; targets `MancCore` library, `Manc` executable depending on MancCore, test target `MancCoreTests` depends only on MancCore). `Sources/Manc/MenuContent.swift` and `LaunchAtLogin.swift` do not exist.

### Decisions Already in the Code
- Module split: logic in `MancCore` (public API), app shell in `Manc`. CPUMonitor/MatrixRenderer are `public`, so `Manc` files need `import MancCore` (none present yet). Reason: none recorded.
- Swift 6 language mode (tools 6.0, no `swiftSettings` overrides) → strict concurrency errors by default; toolchain here Swift 6.4.4.
- State pattern: `@MainActor @Observable` classes (CPUMonitor) — the convention LaunchAtLogin is specified to follow.
- Test target covers only `MancCore`; no test target depends on `Manc` (executable).
- `TickSource: Sendable` protocol injection for testability (`MachTickSource.swift:4`).

### Task Statements Checked Against the Code
- "Consumes CPUMonitor (Task 4) and MatrixRenderer.image(loads:) (Task 3)": holds (both exist, signatures as above).
- "`@State monitor = CPUMonitor()`" in an `App`: CPUMonitor is `@MainActor`; `App` is `@MainActor`-isolated for its `body`, but property initialisers/`init` isolation is a Swift 6 concern (see Risks). Plan says to call `monitor.start()` from `App.init` or `.task`.
- "Menu order: Toggle → Divider → Quit": differs from plan Step 2, which puts `Text("CPU: NN%")` first. Plan Task 5 interface line also lists `total` as consumed. Task_context is silent on it, not contradicting explicitly.
- "no Swift 6 concurrency warnings": unverified until built; current `swift build` baseline not run here.
- "packaging/Info.plist belong to later tasks": holds — plan steps 3–8 (Info.plist, scripts/bundle.sh, README) are separate; `Resources/`, `scripts/`, README absent.
- Starting sampling (`monitor.start()`) is not in task_context's list but is in plan Step 1; without it the image never updates after init.

### Consumers of Changed Contracts
None found. No existing code changes; `CPUMonitor`/`MatrixRenderer` are consumed read-only. Searched `CPUMonitor(`, `MatrixRenderer.` in Sources: only within MancCore and tests.

### Architecture and Layers Affected
App/UI layer (`Sources/Manc`): App scene, menu view, login-item service wrapper. Core layer untouched.

### Integration Points
- `ServiceManagement.SMAppService.mainApp` (`register()`/`unregister()` throw; `.status == .enabled`). Registration generally only works from a bundled, signed `.app`; under `swift run` it will likely error into `lastError` (Speculative).
- SwiftUI `MenuBarExtra` with `.menuBarExtraStyle(.menu)`; `NSApp.terminate(nil)` for Quit (plan).

### Patterns and Conventions
`@MainActor @Observable` state classes; `@State private var` ownership in `App` per plan; `public` surface from MancCore.

---

## 3. Documentation Findings

### Guides and Architecture Docs
`.ai-run/guides/quality-gates.md` — gates: `swift build`, `swift test`. Plan: `docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md` Task 5 (lines ~302–328).

### Architectural Decisions
None recorded beyond the plan.

### Derived Conventions
See Patterns above. Plan specifies `isEnabled` re-read from `SMAppService.mainApp.status == .enabled` after every set; error text format `Login item: <lastError>`.

---

## 4. Testing Landscape

### Existing Coverage
`Tests/MancCoreTests`: MatrixRenderer, MachTickSource, LoadCalculator, CPUMonitor, GridLayout tests.

### Testing Framework and Patterns
Test target depends only on MancCore; (framework not verified beyond file names — likely XCTest/Swift Testing).

### Coverage Gaps
No tests exist for `Manc` target; no test target can import an executable-target's types today. Plan Task 5 specifies manual checks (step 6) rather than automated tests for the UI.

---

## 5. Configuration and Environment

### Environment Variables
None.

### Configuration Files
`Package.swift` only. No Info.plist, `Resources/`, `scripts/`, entitlements present.

### Feature Flags and Deployment Concerns
None. `LSUIElement`/bundle id are deferred to later tasks (plan Step 3).

---

## 6. Risk Indicators

- Speculative: `@State private var monitor = CPUMonitor()` with a `@MainActor` init under Swift 6 mode may produce isolation diagnostics; acceptance requires zero concurrency warnings.
- Menu contents divergence: task_context omits the plan's `CPU: NN%` line (see Statements).
- Sampling start location (`App.init` vs `.task` on label) is undecided in the plan; without `start()` the icon is static.
- Speculative: `SMAppService.mainApp` behaves differently outside a bundled app; `swift build/test` cannot exercise it, so no automated verification of login behaviour.
- `MancApp.swift` placeholder uses a non-`App` `@main`; replacing it affects only the `Manc` executable.
- No test coverage possible for `Manc` target without a package change.

---

## 7. Summary for Complexity Assessment

Change surface is three files in `Sources/Manc` (one replace, two new), all in the app/UI layer; `MancCore` is consumed read-only and already exposes the needed public API (`CPUMonitor.loads/total/start`, `MatrixRenderer.image(loads:)`). No schema, config or dependency changes; Package.swift already has the `Manc` executable depending on `MancCore`.

Technical novelty is modest: SwiftUI `MenuBarExtra` and `SMAppService` are new to the repo (no prior use), but the `@MainActor @Observable` pattern is established. The main subtlety is Swift 6 strict-concurrency cleanliness with `@State` and a main-actor-isolated model, and where to call `start()`.

Test posture: existing tests cover MancCore thoroughly; nothing covers the `Manc` target and acceptance is build + test passing, with login behaviour verifiable only manually in a bundled app (a later task). Small task, low-to-moderate risk.

---

## 8. External References

None named by the task (the plan file was read: docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md, Task 5 lines 302–328).
