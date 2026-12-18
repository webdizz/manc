<div align="center">

<img src="docs/images/icon.png" alt="manc app icon" width="128" height="128">

# **manc**

**A tiny macOS menu bar app that shows per-core CPU load as a pixel matrix.**

</div>

**manc** puts one pixel per logical CPU core into your menu bar. The busier the core, the brighter its pixel. The menu also shows the total load as `CPU: NN%`.

> [!NOTE]
> **manc** targets Apple Silicon Macs (arm64). It is built and bundled for that architecture only.

## Requirements

- macOS 14 (Sonoma) or later
- Apple Silicon (arm64)
- Xcode Command Line Tools: `xcode-select --install`

## Quick start

Build the app bundle:

```sh
./scripts/bundle.sh
```

This produces `build/**manc**.app`. To also install it to `~/Applications` and launch it:

```sh
./scripts/bundle.sh --install
```

**manc** runs as a menu bar agent, so it has no Dock icon. Open the menu to toggle **Launch at Login** or to quit (⌘Q).

## Gatekeeper

The app is ad-hoc signed, not notarized. If macOS blocks the first launch, either right-click the app and choose **Open**, or remove the quarantine flag:

```sh
xattr -dr com.apple.quarantine ~/Applications/**manc**.app
```

> [!WARNING]
> Only remove the quarantine flag for builds you have built or trust yourself.

## Development

```sh
swift build                     # debug build
swift test                      # run the **manc**Core test suite
swift scripts/make-icon.swift   # redraw Resources/AppIcon.icns
```

### Project layout

| Path | Purpose |
| --- | --- |
| `Sources/**manc**Core/` | Platform-independent core: tick sampling, load calculation, grid layout, and matrix rendering |
| `Sources/**manc**/` | SwiftUI app entry point and menu bar UI |
| `Tests/**manc**CoreTests/` | Unit tests for `**manc**Core` |
| `Resources/` | `Info.plist` and the app icon |
| `scripts/` | `bundle.sh` (build and package) and `make-icon.swift` (icon generator) |

`**manc**Core` holds the logic, and the `**manc**` target wires it to SwiftUI. Keep new logic in `**manc**Core` so it stays testable with `swift test`.

> [!TIP]
> The `.build/` and `build/` directories are generated. Both are git-ignored.
