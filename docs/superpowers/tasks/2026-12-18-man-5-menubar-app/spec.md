# MAN-5 T5a: MenuBarExtra app, menu and Launch at Login

## Goal
Replace the placeholder `@main` in `Sources/Manc/MancApp.swift` (not an `App` today) with a SwiftUI menu-bar app that shows the per-core CPU matrix as its icon, a menu with CPU %, a Launch at Login toggle and Quit. Plan: `docs/superpowers/plans/2026-12-18-manc-cpu-matrix.md` Task 5 steps 1-2.

## Behavior
- **App** (`MancApp.swift`): `MancApp: App` owns `@State private var monitor = CPUMonitor()` and `@State private var login = LaunchAtLogin()`. Scene is a `MenuBarExtra` whose label is `Image(nsImage: MatrixRenderer.image(loads: monitor.loads))` (`MatrixRenderer.swift:10`), with `.menuBarExtraStyle(.menu)`. `monitor.start()` is called exactly once (`CPUMonitor.start` is idempotent, so a repeat call is harmless); without it the icon never updates (analysis §2).
- **LaunchAtLogin.swift**: `@MainActor @Observable final class LaunchAtLogin` with `isEnabled: Bool`, `lastError: String?`, `setEnabled(_:)`. It wraps `SMAppService.mainApp`. `isEnabled` is initialised from `status == .enabled`. `setEnabled` calls `register()` or `unregister()`, stores a thrown error's description in `lastError` (cleared on success), and always re-reads `isEnabled` from `status == .enabled` afterwards, so the toggle shows the real state.
- **MenuContent.swift**: `struct MenuContent: View` taking `CPUMonitor` and `LaunchAtLogin`. Items in order:
  1. `CPU: NN%`, where NN = `Int((monitor.total * 100).rounded())`
  2. Toggle "Launch at Login", bound to `login.isEnabled` / `login.setEnabled`
  3. `Login item: <lastError>` text, only when `lastError` is non-nil
  4. Divider
  5. Button "Quit Manc", ⌘Q, calls `NSApp.terminate(nil)`
- `Manc` files `import MancCore`. No change to `MancCore` or `Package.swift`.

## Acceptance criteria
1. `swift build` succeeds with no Swift 6 concurrency warnings.
2. `swift test` passes (existing MancCore suite unchanged).
3. `MancApp` is a real `App` with a `MenuBarExtra` using the `.menu` style; the label renders `MatrixRenderer.image(loads: monitor.loads)`.
4. The monitor is started once at app launch.
5. Menu order is: CPU line, Launch at Login toggle (+ error text when set), Divider, Quit Manc (⌘Q).
6. `LaunchAtLogin.setEnabled` routes errors to `lastError` and re-reads `isEnabled` from the service status in every case, including failure.

## Non-goals
- Info.plist, `LSUIElement`, `scripts/bundle.sh`, README, signing and manual bundle checks (plan Task 5 steps 3-8, later tasks).
- Automated tests for the `Manc` executable target or a new test target. Login behaviour is verified manually in a bundled app later.
- Changes to `MancCore` (`CPUMonitor`, `MatrixRenderer`) or `Package.swift`.
- Making `SMAppService` work under `swift run`; an error shown in `lastError` there is expected (assumption: registration needs a bundled app).

## Decisions
- Include the `CPU: NN%` line first in the menu, per the plan and the kanboard task, over the shorter list in the dispatch context.
- Start sampling from `MancApp.init`, with `.task` on the label as the fallback if Swift 6 isolation rejects it, over starting in `MenuContent`. The kanboard task allows either.
- Show the raw error description in `lastError`, with no custom mapping.

## Risks
- Swift 6 isolation of `@State` initialisers with `@MainActor` types may need adjustment; the acceptance criterion requires zero warnings.
