# Manc (CPU Matrix Menu Bar App) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a tiny open-source SwiftUI menu bar app for Apple Silicon that replaces CPULed. It shows CPU load as a matrix where each core is one pixel, and each pixel gets brighter as that core's load goes up.

**Architecture:** A Swift package with three targets. `MancCore` is a library holding all logic: reading tick counters, computing load, laying out the grid, and rendering the image. It is fully unit-tested. `Manc` is a thin SwiftUI executable that uses `MenuBarExtra`. `MancCoreTests` uses Swift Testing. A shell script wraps the release binary into an ad-hoc-signed `Manc.app` with `LSUIElement`, so there is no Xcode project, no Apple Developer account and no notarization.

**Tech Stack:** Swift 6 (language mode 6), SwiftPM, SwiftUI `MenuBarExtra`, AppKit (`NSImage`), Mach `host_processor_info`, `ServiceManagement` (`SMAppService`), Swift Testing.

**Spec:** No separate spec document. The requirements came from the conversation and are copied verbatim into Global Constraints below.

## Global Constraints

- Project root: `/Users/webdizz/dev/projects/manc` (empty, not yet a git repo — Task 1 runs `git init`).
- Personal use plus an open-source repo. No distribution, no notarization; ad-hoc signing (`codesign --sign -`) only.
- Minimum macOS: 14.0 (`.macOS(.v14)` in Package.swift, `LSMinimumSystemVersion` 14.0). Target arch: arm64.
- Display: a matrix with **one pixel per logical core**. Pixel brightness is driven by that core's load.
- Colors: **monochrome**. The image is a template image (`isTemplate = true`), so macOS tints it for light and dark menu bars. Load is encoded only in alpha.
- Alpha mapping: `alpha = 0.2 + 0.8 * clamp(load, 0...1)`. An idle core stays visible as a dim pixel.
- Click menu, in this order: total CPU readout `"CPU: NN%"` (rounded integer), a "Launch at Login" toggle, a divider, and "Quit Manc" (⌘Q).
- Sampling interval: 1 second (fixed, not user-configurable).
- Bundle id: `com.webdizz.manc`. App name: `Manc`. Dock icon: none (`LSUIElement = true`).
- No third-party dependencies.
- Dev machine: M1 Max, 10 logical cores (8P + 2E), so the default layout there is 5×2.

## Review Focus

1. **First sample / identical samples.** With no previous baseline, or with a zero tick delta, every core must read 0.0, never NaN. A NaN alpha would draw garbage or crash. *Covered by tests in Task 1.*
2. **Tick counter wraparound.** Mach ticks are 32-bit and wrap on long uptimes. Compute the diff with wrapping subtraction (`&-`) on `UInt32`, so a wrap does not produce a huge or negative load. *Test in Task 1.*
3. **Core count mismatch between samples** (for example, after a source error that returns an empty array). Reset the baseline and return zeros sized to the new count instead of crashing on an out-of-range index. *Test in Task 1.*
4. **Odd core counts** (1, 7, 10, 12, 14, 20, 24). The layout must fit every core, keep the last row partial, and never exceed the 18 pt menu bar height. *Tests in Task 2.*
5. **Memory leak in sampling.** `host_processor_info` allocates its array in the caller's VM space and the app calls it every second, forever. It must call `vm_deallocate` on every call. *Covered by a 10,000-call loop test with a resident-memory bound in Task 4.*

---

## File Structure

```
manc/
├── Package.swift
├── README.md
├── .gitignore                       # .build/, build/, .swiftpm/
├── Resources/Info.plist             # bundle metadata, LSUIElement
├── scripts/bundle.sh                # build → build/Manc.app, ad-hoc sign, --install
├── Sources/
│   ├── MancCore/
│   │   ├── CPUTicks.swift           # tick struct + LoadCalculator
│   │   ├── GridLayout.swift         # GridLayout + MatrixGeometry + MatrixStyle
│   │   ├── MatrixRenderer.swift     # loads → template NSImage
│   │   ├── MachTickSource.swift     # TickSource protocol + host_processor_info impl
│   │   └── CPUMonitor.swift         # @Observable sampling loop
│   └── Manc/
│       ├── MancApp.swift            # @main, MenuBarExtra
│       ├── MenuContent.swift        # menu items
│       └── LaunchAtLogin.swift      # SMAppService wrapper
└── Tests/MancCoreTests/
    ├── LoadCalculatorTests.swift
    ├── GridLayoutTests.swift
    ├── MatrixRendererTests.swift
    ├── MachTickSourceTests.swift
    └── CPUMonitorTests.swift
```

---

### Task 1: Package scaffold + load calculation

**Files:**
- Create: `Package.swift`, `.gitignore`, `Sources/MancCore/CPUTicks.swift`, `Sources/Manc/MancApp.swift` (placeholder so the package builds), `Tests/MancCoreTests/LoadCalculatorTests.swift`

**Interfaces:**
- Produces:
  - `public struct CPUTicks: Equatable, Sendable { public var user, system, idle, nice: UInt32; public init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) }`
  - `public struct LoadCalculator: Sendable { public init(); public mutating func update(_ current: [CPUTicks]) -> [Double] }`. It returns one load in `0...1` per core. Busy = user + system + nice; total = busy + idle. All deltas use `&-`.

- [ ] **Step 1: Scaffold.** Run `git init`. Write `Package.swift` with swift-tools-version 6.0, platforms `.macOS(.v14)`, a library target `MancCore`, an executable target `Manc` depending on `MancCore`, and a test target `MancCoreTests`. The placeholder `MancApp.swift` contains only `@main struct MancApp { static func main() {} }`. In `.gitignore`, list `.build/`, `build/` and `.swiftpm/`.

- [ ] **Step 2: Write the failing tests** in `LoadCalculatorTests.swift` (`import Testing`, `@testable import MancCore`):

```swift
@Test func firstSampleIsAllZero() {
    var c = LoadCalculator()
    #expect(c.update([t(10, 10, 80), t(5, 5, 90)]) == [0, 0])
}
@Test func computesPerCoreLoad() {
    var c = LoadCalculator()
    _ = c.update([t(0, 0, 0), t(0, 0, 0)])
    #expect(c.update([t(30, 20, 50), t(0, 0, 100)]) == [0.5, 0.0])   // busy 50/100, 0/100
}
@Test func niceCountsAsBusy() {
    var c = LoadCalculator()
    _ = c.update([CPUTicks(user: 0, system: 0, idle: 0, nice: 0)])
    #expect(c.update([CPUTicks(user: 0, system: 0, idle: 75, nice: 25)]) == [0.25])
}
@Test func identicalSamplesGiveZeroNotNaN() {
    var c = LoadCalculator()
    _ = c.update([t(10, 10, 10)])
    let r = c.update([t(10, 10, 10)])
    #expect(r == [0]); #expect(!r[0].isNaN)
}
@Test func handlesUInt32Wraparound() {
    var c = LoadCalculator()
    _ = c.update([t(UInt32.max - 9, 0, UInt32.max - 9)])
    #expect(c.update([t(10, 0, 10)]) == [0.5])   // +20 busy, +20 idle
}
@Test func coreCountChangeResetsBaseline() {
    var c = LoadCalculator()
    _ = c.update([t(0, 0, 0), t(0, 0, 0)])
    #expect(c.update([t(50, 0, 50)]) == [0])
    #expect(c.update([t(100, 0, 100)]) == [0.5])
}
@Test func emptyInputReturnsEmpty() {
    var c = LoadCalculator()
    #expect(c.update([]) == [])
}
private func t(_ u: UInt32, _ s: UInt32, _ i: UInt32) -> CPUTicks {
    CPUTicks(user: u, system: s, idle: i, nice: 0)
}
```

- [ ] **Step 3: Run** `swift test --filter LoadCalculatorTests`. Expected: FAIL to compile (`cannot find 'LoadCalculator'`).
- [ ] **Step 4: Implement** `CPUTicks` and `LoadCalculator` in `Sources/MancCore/CPUTicks.swift`. Keep `previous: [CPUTicks]?`. If it is nil or its count differs from the new input, store the input and return zeros of the input's count. Clamp each result to `0...1`.
- [ ] **Step 5: Run** `swift test --filter LoadCalculatorTests`. Expected: all 7 tests pass. Also run `swift build`, which should succeed.
- [ ] **Step 6: Commit:** `git add -A && git commit -m "scaffold package, add per-core load calculator"`

---

### Task 2: Grid layout, geometry and alpha mapping

**Files:**
- Create: `Sources/MancCore/GridLayout.swift`, `Tests/MancCoreTests/GridLayoutTests.swift`

**Interfaces:**
- Produces:
  - `public struct GridLayout: Equatable, Sendable { public let columns: Int; public let rows: Int; public static func forCoreCount(_ n: Int) -> GridLayout }`. Rule: treat `n < 1` as 1. `rows = n <= 4 ? 1 : n <= 16 ? 2 : n <= 27 ? 3 : 4`, and `columns = ceil(n / rows)`.
  - `public enum MatrixGeometry { public static let maxHeight: CGFloat = 18; public static let gap: CGFloat = 1; public static let maxCell: CGFloat = 7; public static func cellSize(rows: Int) -> CGFloat; public static func imageSize(for layout: GridLayout) -> CGSize; public static func cellRect(index: Int, layout: GridLayout) -> CGRect }`
    - `cellSize = min(maxCell, floor((maxHeight - CGFloat(rows - 1) * gap) / CGFloat(rows)))`
    - `imageSize`: width = `columns*cell + (columns-1)*gap`, height = `rows*cell + (rows-1)*gap`
    - Cells are filled row-major: `row = index / columns`, `col = index % columns`. Row 0 is the **top** row in non-flipped AppKit coordinates, so `y = height - CGFloat(row + 1) * cell - CGFloat(row) * gap`.
  - `public enum MatrixStyle { public static let idleAlpha: Double = 0.2; public static func alpha(forLoad load: Double) -> Double }`. It returns `idleAlpha + (1 - idleAlpha) * clamp(load)` and maps NaN to `idleAlpha`.

- [ ] **Step 1: Write the failing tests:**

```swift
@Test(arguments: [(1, 1, 1), (4, 4, 1), (7, 4, 2), (10, 5, 2), (12, 6, 2),
                  (14, 7, 2), (16, 8, 2), (20, 7, 3), (24, 8, 3), (32, 8, 4)])
func layoutForCoreCount(n: Int, cols: Int, rows: Int) {
    #expect(GridLayout.forCoreCount(n) == GridLayout(columns: cols, rows: rows))
}
@Test func zeroCoresTreatedAsOne() { #expect(GridLayout.forCoreCount(0) == GridLayout(columns: 1, rows: 1)) }
@Test(arguments: [1, 7, 10, 14, 24, 32, 64])
func layoutFitsAllCoresAndMenuBar(n: Int) {
    let l = GridLayout.forCoreCount(n)
    #expect(l.columns * l.rows >= n)
    #expect(MatrixGeometry.imageSize(for: l).height <= MatrixGeometry.maxHeight)
}
@Test func tenCoreGeometry() {
    let l = GridLayout.forCoreCount(10)                       // 5x2, cell 7
    #expect(MatrixGeometry.imageSize(for: l) == CGSize(width: 39, height: 15))
    #expect(MatrixGeometry.cellRect(index: 0, layout: l) == CGRect(x: 0, y: 8, width: 7, height: 7))
    #expect(MatrixGeometry.cellRect(index: 6, layout: l) == CGRect(x: 8, y: 0, width: 7, height: 7))
}
@Test func alphaMapping() {
    #expect(MatrixStyle.alpha(forLoad: 0) == 0.2)
    #expect(MatrixStyle.alpha(forLoad: 1) == 1.0)
    #expect(abs(MatrixStyle.alpha(forLoad: 0.5) - 0.6) < 1e-9)
    #expect(MatrixStyle.alpha(forLoad: -1) == 0.2)
    #expect(MatrixStyle.alpha(forLoad: 2) == 1.0)
    #expect(MatrixStyle.alpha(forLoad: .nan) == 0.2)
}
```

(The tests use the memberwise initializer, so give `GridLayout` an internal `init(columns:rows:)`, which `@testable` can see.)

- [ ] **Step 2: Run** `swift test --filter GridLayoutTests`. Expected: FAIL to compile.
- [ ] **Step 3: Implement** everything in `GridLayout.swift` (`import CoreGraphics`).
- [ ] **Step 4: Run** `swift test --filter GridLayoutTests`. Expected: PASS.
- [ ] **Step 5: Commit:** `git commit -am "add grid layout, geometry and alpha mapping"` (use `git add` for the new files first)

---

### Task 3: Matrix renderer

**Files:**
- Create: `Sources/MancCore/MatrixRenderer.swift`, `Tests/MancCoreTests/MatrixRendererTests.swift`

**Interfaces:**
- Consumes: `GridLayout.forCoreCount`, `MatrixGeometry.imageSize/cellRect`, `MatrixStyle.alpha(forLoad:)`
- Produces: `public enum MatrixRenderer { public static func image(loads: [Double]) -> NSImage }`. The image size is `MatrixGeometry.imageSize`, and `isTemplate == true`. Each cell is filled with `NSColor.black.withAlphaComponent(alpha)`. Unused cells in the last row are left transparent. Draw with `NSImage(size:flipped: false) { ... }`, which keeps the image crisp at any backing scale.

- [ ] **Step 1: Write the failing tests.** Add a test helper `alphaAt(_ image: NSImage, _ point: CGPoint) -> Double`. It draws the image into a 1× `NSBitmapImageRep` of the image's point size (via `NSGraphicsContext(bitmapImageRep:)`) and returns `colorAt(x:y:)?.alphaComponent`. Note that bitmap y is top-down.

```swift
@Test func imageIsTemplateAndSized() {
    let img = MatrixRenderer.image(loads: Array(repeating: 0, count: 10))
    #expect(img.isTemplate)
    #expect(img.size == CGSize(width: 39, height: 15))
}
@Test func pixelAlphaFollowsLoad() {
    // 10 cores, 5x2: index 0 top-left, index 9 bottom-right
    var loads = Array(repeating: 0.0, count: 10); loads[0] = 1.0; loads[9] = 0.5
    let img = MatrixRenderer.image(loads: loads)
    #expect(abs(alphaAt(img, CGPoint(x: 3, y: 3)) - 1.0) < 0.02)     // cell 0 (bitmap top-left)
    #expect(abs(alphaAt(img, CGPoint(x: 35, y: 11)) - 0.6) < 0.02)   // cell 9
    #expect(abs(alphaAt(img, CGPoint(x: 11, y: 3)) - 0.2) < 0.02)    // cell 1 idle
    #expect(alphaAt(img, CGPoint(x: 7, y: 3)) < 0.01)                // gap column
}
@Test func partialLastRowLeavesTransparentCells() {
    let img = MatrixRenderer.image(loads: Array(repeating: 1, count: 7))  // 4x2, 1 empty
    #expect(alphaAt(img, CGPoint(x: 27, y: 11)) < 0.01)
}
@Test func emptyLoadsRendersSingleIdlePixel() {
    let img = MatrixRenderer.image(loads: [])
    #expect(img.size == CGSize(width: 7, height: 7))
}
```

For empty loads, render a 1×1 layout with no filled cell. The size assertion is enough; the image just must not crash.

- [ ] **Step 2: Run** `swift test --filter MatrixRendererTests`. Expected: FAIL to compile.
- [ ] **Step 3: Implement** `MatrixRenderer.image(loads:)` (`import AppKit`).
- [ ] **Step 4: Run** `swift test --filter MatrixRendererTests`. Expected: PASS.
- [ ] **Step 5: Commit:** `git add -A && git commit -m "render core matrix as template image"`

---

### Task 4: Mach tick source + CPU monitor

**Files:**
- Create: `Sources/MancCore/MachTickSource.swift`, `Sources/MancCore/CPUMonitor.swift`, `Tests/MancCoreTests/MachTickSourceTests.swift`, `Tests/MancCoreTests/CPUMonitorTests.swift`

**Interfaces:**
- Consumes: `CPUTicks`, `LoadCalculator`
- Produces:
  - `public protocol TickSource: Sendable { func read() -> [CPUTicks] }`
  - `public struct MachTickSource: TickSource { public init() }`. It calls `host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, ...)` and reads `CPU_STATE_MAX` (= 4) `integer_t` values per CPU at the offsets `CPU_STATE_USER/SYSTEM/IDLE/NICE`, converting each with `UInt32(bitPattern:)`. It **must** `vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), vm_size_t(count) * vm_size_t(MemoryLayout<integer_t>.stride))` on every call (use `defer`). On a non-`KERN_SUCCESS` result it returns `[]`.
  - `@MainActor @Observable public final class CPUMonitor { public private(set) var loads: [Double]; public var total: Double; public init(source: any TickSource = MachTickSource()); public func sample(); public func start(interval: Duration = .seconds(1)); public func stop() }`
    - `init` calls `sample()` once, so after init `loads` holds zeros with one entry per core.
    - `total` is the mean of `loads`, or 0 when `loads` is empty.
    - `start` keeps a `Task` that loops `try await Task.sleep(for: interval); sample()` until cancelled. Calling `start` twice must not create two loops. `stop` cancels the task.

- [ ] **Step 1: Write the failing tests.**

`MachTickSourceTests.swift`:
```swift
@Test func returnsOneEntryPerLogicalCPU() {
    #expect(MachTickSource().read().count == ProcessInfo.processInfo.processorCount)
}
@Test func ticksAdvance() async throws {
    let s = MachTickSource(); let a = s.read()
    try await Task.sleep(for: .milliseconds(200))
    let b = s.read()
    let sum: ([CPUTicks]) -> UInt64 = { $0.reduce(0) { $0 + UInt64($1.user) + UInt64($1.system) + UInt64($1.idle) + UInt64($1.nice) } }
    #expect(sum(b) > sum(a))
}
@Test func repeatedReadsDoNotLeak() {
    let s = MachTickSource()
    for _ in 0..<1_000 { _ = s.read() }          // warm-up
    let before = residentBytes()
    for _ in 0..<10_000 { _ = s.read() }
    #expect(residentBytes() - before < 4 * 1024 * 1024)   // a leak costs ≥1 VM page (16 KB) per call ≈ 160 MB per 10k
}
```
`residentBytes()` is a test helper that reads `task_info(MACH_TASK_BASIC_INFO).resident_size` as `Int`. If this bound turns out flaky, measure the real leak size by temporarily removing `vm_deallocate`, then set the bound at half of that and note the measured numbers in a comment.

`CPUMonitorTests.swift`, using a `final class FakeSource: TickSource, @unchecked Sendable` that returns queued arrays:
```swift
@MainActor @Test func initEstablishesBaseline() {
    let m = CPUMonitor(source: FakeSource([[t(0,0,0), t(0,0,0)]]))
    #expect(m.loads == [0, 0]); #expect(m.total == 0)
}
@MainActor @Test func sampleUpdatesLoadsAndTotal() {
    let m = CPUMonitor(source: FakeSource([[t(0,0,0), t(0,0,0)], [t(100,0,0), t(0,0,100)]]))
    m.sample()
    #expect(m.loads == [1.0, 0.0]); #expect(m.total == 0.5)
}
@MainActor @Test func emptySourceGivesZeroTotal() {
    let m = CPUMonitor(source: FakeSource([[]]))
    #expect(m.loads.isEmpty); #expect(m.total == 0)
}
@MainActor @Test func startSamplesPeriodically() async throws {
    let src = FakeSource(repeating: [t(0,0,0)])     // counts read() calls
    let m = CPUMonitor(source: src)
    m.start(interval: .milliseconds(20)); m.start(interval: .milliseconds(20))  // second call is a no-op
    try await Task.sleep(for: .milliseconds(150))
    m.stop()
    let calls = src.readCount
    #expect(calls >= 3 && calls <= 10)              // 1 init + ~7 ticks, a double loop would give ~14
    try await Task.sleep(for: .milliseconds(60))
    #expect(src.readCount == calls)                 // stopped
}
```

- [ ] **Step 2: Run** `swift test --filter "MachTickSourceTests|CPUMonitorTests"`. Expected: FAIL to compile.
- [ ] **Step 3: Implement** `MachTickSource` (`import Darwin`) and `CPUMonitor` (`import Observation`).
- [ ] **Step 4: Run** `swift test`. Expected: the whole suite passes, with no Swift 6 concurrency warnings.
- [ ] **Step 5: Commit:** `git add -A && git commit -m "add mach tick source and cpu monitor"`

---

### Task 5: Menu bar app, launch at login, bundling

**Files:**
- Modify: `Sources/Manc/MancApp.swift` (replace the placeholder)
- Create: `Sources/Manc/MenuContent.swift`, `Sources/Manc/LaunchAtLogin.swift`, `Resources/Info.plist`, `scripts/bundle.sh`, `README.md`

**Interfaces:**
- Consumes: `CPUMonitor` (`loads`, `total`, `start()`), `MatrixRenderer.image(loads:)`
- Produces (app-internal):
  - `@MainActor @Observable final class LaunchAtLogin { var isEnabled: Bool; var lastError: String?; func setEnabled(_ on: Bool) }`. It wraps `SMAppService.mainApp`. `setEnabled` calls `register()` or `unregister()`, catches errors into `lastError`, and then **always** re-reads `isEnabled` from `SMAppService.mainApp.status == .enabled`, so the toggle shows what really happened rather than what was requested.
  - `struct MenuContent: View`, which takes `CPUMonitor` and `LaunchAtLogin`.

- [ ] **Step 1: App.** In `MancApp.swift`, the `@main struct MancApp: App` holds `@State private var monitor = CPUMonitor()` and `@State private var login = LaunchAtLogin()`. Its body is `MenuBarExtra { MenuContent(monitor:login:) } label: { Image(nsImage: MatrixRenderer.image(loads: monitor.loads)) }.menuBarExtraStyle(.menu)`. Call `monitor.start()` once from the `App`'s `init` (wrapping state access as needed) or from `.task` on the label.
- [ ] **Step 2: Menu.** `MenuContent` shows `Text("CPU: \(Int((monitor.total * 100).rounded()))%")`. Then comes `Toggle("Launch at Login", isOn: Binding(get: { login.isEnabled }, set: { login.setEnabled($0) }))`. If `lastError` is non-nil, show `Text("Login item: \(lastError)")` below the toggle. Then `Divider()` and `Button("Quit Manc") { NSApp.terminate(nil) }.keyboardShortcut("q")`.
- [ ] **Step 3: Info.plist** keys: `CFBundleIdentifier` com.webdizz.manc, `CFBundleName`/`CFBundleExecutable` Manc, `CFBundlePackageType` APPL, `CFBundleShortVersionString` 0.1.0, `CFBundleVersion` 1, `LSMinimumSystemVersion` 14.0, `LSUIElement` true.
- [ ] **Step 4: `scripts/bundle.sh`** (`set -euo pipefail`). It runs `swift build -c release --arch arm64` and recreates `build/Manc.app/Contents/{MacOS,Info.plist}`. It copies the binary from `$(swift build -c release --arch arm64 --show-bin-path)/Manc` and runs `codesign --force --sign - build/Manc.app`. With `--install`, it also quits any running Manc (`pkill -x Manc || true`), replaces `~/Applications/Manc.app`, and runs `open` on it. Make the script executable.
- [ ] **Step 5: Verify the build.** Run `swift test && ./scripts/bundle.sh && codesign -dv build/Manc.app 2>&1 | grep -E "Identifier=com.webdizz.manc"`. Expected: tests pass and the identifier line is printed.
- [ ] **Step 6: Manual check.** Run `./scripts/bundle.sh --install`, then confirm each of these:
  - A 5×2 pixel matrix appears in the menu bar, with no Dock icon.
  - Running `yes > /dev/null &` twice makes about two pixels go bright within 1–2 s. Run `killall yes` afterwards.
  - Switching System Settings between Light and Dark appearance re-tints the matrix.
  - The menu shows `CPU: NN%`, and the number updates when the menu is reopened.
  - Turning on "Launch at Login" makes Manc appear in System Settings → General → Login Items. Turning it off removes it.
  - ⌘Q in the menu quits the app.
  - Activity Monitor shows Manc using under 1% CPU and steady memory over a few minutes.
- [ ] **Step 7: README.md.** Cover what Manc is (a CPULed-style per-core matrix for Apple Silicon), the build and install command (`./scripts/bundle.sh --install`), and the requirements (macOS 14+, Xcode command line tools). Add a note that the app is ad-hoc signed for personal use: a copy downloaded from someone else must be right-click → Open, or have its quarantine attribute cleared with `xattr -dr com.apple.quarantine`.
- [ ] **Step 8: Commit:** `git add -A && git commit -m "add menu bar app, launch at login, bundling script"`
