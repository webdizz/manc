# Manc

A tiny macOS menu bar app that shows per-core CPU load as a pixel matrix, in the style of CPULed, for Apple Silicon Macs. Each core is one pixel; the busier the core, the brighter the pixel. Opening the menu shows the overall `CPU: NN%`.

## Requirements

- macOS 14 or later
- Apple Silicon (arm64)
- Xcode Command Line Tools (`xcode-select --install`)

## Build and install

```sh
./scripts/bundle.sh            # builds build/Manc.app
./scripts/bundle.sh --install  # also installs to ~/Applications and launches
```

Manc runs as a menu bar agent: no Dock icon. Use the menu to toggle **Launch at Login** or quit (⌘Q).

## Gatekeeper note

The app is ad-hoc signed, not notarized. If macOS blocks the first launch, right-click the app and choose **Open**, or remove the quarantine flag:

```sh
xattr -dr com.apple.quarantine ~/Applications/Manc.app
```

## Development

```sh
swift build
swift test
swift scripts/make-icon.swift   # redraws Resources/AppIcon.icns
```
