# Spec: Reduce manc menu bar CPU

## Goal
Cut idle CPU of the menu bar app by doing less work per 1 s sample and no work while the screen is off or the session is inactive. Behavior visible to the user is unchanged, except that opacity changes smaller than one of 12 steps are not redrawn.

## Current behavior (analysis §2)
- `StatusMenuController.observeLoad()` (`StatusMenuController.swift:57-65`) re-renders the image and sets `cpuItem.title` on every `loads`/`total` change, with no comparison.
- `MatrixStyle.alpha` (`GridLayout.swift:91-101`) is continuous; nothing is quantized.
- The status item uses `variableLength` (`StatusMenuController.swift:13`).
- Nothing observes NSWorkspace; `CPUMonitor.start/stop` are idempotent (`CPUMonitor.swift:25-48`).

## Requirements
1. **Change detection (mancCore, pure, tested).**
   - New type that maps `loads` to a per-cell quantized opacity key. It reuses the grouping and `MatrixStyle.alpha` that `MatrixRenderer` uses, quantized to 12 levels.
   - It exposes the whole-number CPU percent, computed as `Int((total*100).rounded())`, as today.
   - Its API reports separately whether the icon key changed and whether the percent changed against the last accepted values. The first call reports both as changed.
   - `StatusMenuController` assigns `button.image` only when the icon key changed. It sets `cpuItem.title` only when the percent changed.
   - The rendered image still uses the existing unquantized `MatrixRenderer.image(loads:)`. Quantization decides only whether to redraw.
2. **Fixed width.** The status item gets a fixed length equal to `MatrixGeometry.imageSize(for:)` width for `GridLayout.forCoreCount(monitor.loads.count)`. It is computed once at creation from the baseline sample taken in `CPUMonitor.init`. It is not recomputed afterwards. The width is measured and asserted in a test (the layout-to-size computation is exercised via mancCore).
3. **Pause/resume.**
   - New mancCore type tracks two independent inactive reasons: screens asleep and session resigned. It exposes `isActive`, which is true only when neither reason is set.
   - The controller observes `NSWorkspace.shared.notificationCenter`: `screensDidSleep` and `sessionDidResignActive` call `monitor.stop()`. `screensDidWake` and `sessionDidBecomeActive` call `monitor.start()`. `stop()` and `start()` are called only on a transition of `isActive`, so overlapping events are safe.
   - Observers are retained by the controller and removed on deinit. Handlers hop to the main actor, honoring Swift 6 strict concurrency.
4. **CPUMonitor cleanups.**
   - `total` becomes `public private(set)`.
   - The redundant `await MainActor.run` is dropped. The loop calls `sample()` directly, since the task inherits `@MainActor`.
   - `Task.sleep` uses a 200 ms tolerance. `start(interval:tolerance:)` takes `tolerance` with a default of 200 ms, so existing callers keep working.

## Acceptance criteria
- AC1: With identical loads, the change detector reports no icon change and no percent change.
- AC2: A load change that stays within one of 12 quantization levels per cell reports no icon change. A change that crosses a level boundary does.
- AC3: A change in `total` that leaves the rounded whole percent unchanged reports no percent change. Crossing a whole percent reports one.
- AC4: The first evaluation reports both icon and percent as changed.
- AC5: The status item length equals the `imageSize(for:)` width for the core count. Verified by a test of the sizing helper.
- AC6: The sampling gate is inactive after either sleep or resign. It is active again only after both the matching wake and become-active events. Repeated same-event calls do not change the state.
- AC7: The controller stops sampling on screensDidSleep and sessionDidResignActive. It resumes on screensDidWake and sessionDidBecomeActive.
- AC8: `CPUMonitor.total` cannot be assigned outside the class. `sample()` contains no `MainActor.run`. The sleep call uses a 200 ms tolerance by default.
- AC9: `swift build` and `swift test` pass. The existing start/stop test passes deterministically by passing zero tolerance.

## Non-goals
- Configurable sampling interval.
- Updating only while the menu is open.
- Changing the rendering style, alpha curve or grid layout.
- Tests for AppKit wiring in the `manc` executable (no test target depends on it). Logic is covered through mancCore types.
- Profiling or benchmarking CPU. The saving is unverified.

## Decisions
- 12 quantization levels over 10 or 16: the middle of the stated 10–16 range, with small steps in a 0.2–1.0 alpha range.
- Quantize only for the change check and render the unquantized image over rendering quantized alpha: this keeps pixel output and existing renderer tests unchanged.
- Change-detection and pause-gate types live in mancCore over the executable target: this makes them testable, per the task.
- Fixed width computed once from the initial `loads.count` over recomputing on layout change: the core count does not change at runtime.
- A two-reason gate over bare stop/start calls: sleep and session events overlap, and a naive wake would resume while the session is still inactive.
- `tolerance` as a defaulted `start` parameter over a hard-coded value: the 20 ms test can pass `.zero` and stay deterministic.
- Resume relies on the existing start loop with no forced immediate sample: the first tick after wake covers the gap.

## Open risks
- Swift 6 concurrency in the observer closures may need `@Sendable` and main-actor hops.
- The CPU saving is not measured.
- The first post-wake sample averages the whole sleep interval.
