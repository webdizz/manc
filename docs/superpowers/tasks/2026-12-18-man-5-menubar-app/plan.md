# MAN-5 MenuBarExtra App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans. Steps use checkbox syntax.

**Goal:** Replace the placeholder `@main` with a SwiftUI menu-bar app showing the CPU matrix icon, a CPU % line, Launch at Login toggle and Quit.

**Architecture:** Three files in `Sources/Manc` (app layer); `MancCore` consumed read-only. `LaunchAtLogin` takes a one-method service seam (like `TickSource` in `CPUMonitor`) so it can be tested if a test target is added later.

**Tech Stack:** Swift 6 (strict concurrency), SwiftUI `MenuBarExtra`, ServiceManagement `SMAppService`.

**Spec:** docs/superpowers/tasks/2026-12-18-man-5-menubar-app/spec.md

Commit per task using the repository's existing convention.

## Global Constraints

- `swift build` has zero Swift 6 concurrency warnings; `swift test` passes unchanged.
- No changes to `MancCore` or `Package.swift`; no Info.plist/LSUIElement/bundling/README.
- `Manc` files `import MancCore`.
- Menu order: `CPU: NN%` (NN = `Int((monitor.total * 100).rounded())`), "Launch at Login" toggle, `Login item: <lastError>` (only when non-nil), Divider, "Quit Manc" (⌘Q, `NSApp.terminate(nil)`).

## Review Focus

- Started monitor differs from the one the label reads → build the monitor once, start that instance (Task 3).
- `register()` throws (e.g. under `swift run`) → toggle snaps back to real status, error shown (Task 1).
- `.requiresApproval` status reads as off with no error; accepted per spec, defer to bundling task.

---

### Task 1: LaunchAtLogin

**Files:** Create `Sources/Manc/LaunchAtLogin.swift`

**Interfaces:**
- Produces:
  - `protocol LoginItemService { var isEnabled: Bool { get }; func setRegistered(_ on: Bool) throws }` (`Sendable`-safe under Swift 6; `@MainActor`-isolated is acceptable).
  - `struct SMAppLoginItemService: LoginItemService` — wraps `SMAppService.mainApp`: `isEnabled` is `status == .enabled`; `setRegistered` calls `register()` / `unregister()`.
  - `@MainActor @Observable final class LaunchAtLogin` with `private(set) var isEnabled: Bool`, `private(set) var lastError: String?`, `init(service: some LoginItemService = SMAppLoginItemService())`, `func setEnabled(_ on: Bool)`.

- [ ] **Step 0: Baseline** — run `swift build`; note any existing warnings.
- [ ] **Step 1:** Implement the types above in the file. `init` sets `isEnabled = service.isEnabled`. `setEnabled` does `do { try service.setRegistered(on); lastError = nil } catch { lastError = error.localizedDescription }`, then always `isEnabled = service.isEnabled` (including after failure).
- [ ] **Step 2:** `swift build` — expect success, no new warnings.

Test-first: no — `Manc` executable has no test target and the spec forbids adding one; verified by build, and login behaviour manually in the later bundled-app task.

### Task 2: MenuContent

**Files:** Create `Sources/Manc/MenuContent.swift`

**Interfaces:**
- Consumes: `CPUMonitor.total` (`MancCore`), `LaunchAtLogin` from Task 1.
- Produces: `struct MenuContent: View { let monitor: CPUMonitor; let login: LaunchAtLogin }`.

- [ ] **Step 1:** Implement `body` with the Global Constraints menu order. Toggle binds via `Binding(get: { login.isEnabled }, set: { login.setEnabled($0) })` (`isEnabled` is `private(set)`). Quit button uses `.keyboardShortcut("q")`.
- [ ] **Step 2:** `swift build` — expect success, no concurrency warnings.

Test-first: no — SwiftUI view in the untested executable target; verified by build.

### Task 3: MancApp entry point

**Files:** Modify `Sources/Manc/MancApp.swift` (replace the placeholder `@main struct` in full).

**Interfaces:**
- Consumes: `CPUMonitor()`, `CPUMonitor.start()`, `MatrixRenderer.image(loads:)` (`MatrixRenderer.swift:10`), `MenuContent`, `LaunchAtLogin`.
- Produces: `@main struct MancApp: App`.

- [ ] **Step 1:** Implement `MancApp` with `@State private var monitor: CPUMonitor` and `@State private var login: LaunchAtLogin`. In `init`, create `let m = CPUMonitor()`, set `_monitor = State(initialValue: m)`, call `m.start()` on that same instance (so the started and displayed monitors are identical), and set `_login = State(initialValue: LaunchAtLogin())`. Scene: `MenuBarExtra { MenuContent(monitor: monitor, login: login) } label: { Image(nsImage: MatrixRenderer.image(loads: monitor.loads)) }.menuBarExtraStyle(.menu)`.
- [ ] **Step 2:** If Swift 6 rejects `start()` in `init` (isolation error), instead keep `@State private var monitor = CPUMonitor()` and call `monitor.start()` from `.task` on the label; `start()` is idempotent so a repeat call is harmless. Note which variant was used in the commit/handoff.
- [ ] **Step 3:** Run `swift build` (zero concurrency warnings, compare to baseline) then `swift test` (existing suite passes).

Test-first: no — `MancApp` is an `App` entry in the untested executable target; verified by `swift build` and `swift test`.

---

**Negative-constraint pass:** Non-goals (no Info.plist/bundling → no task touches them; no Manc test target → Tasks 1–3 add none, seam only; no MancCore/Package.swift edits → none planned; SMAppService under `swift run` not fixed → error surfaces in `lastError`, Task 1). No arch plan_note violated: seam in Task 1, baseline in Task 1 Step 0, `.task` fallback in Task 3 Step 2.
