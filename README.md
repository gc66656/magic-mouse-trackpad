# Magic Mouse Trackpad

<img src="docs/media/app-icon.png" width="96" height="96" alt="Magic Mouse Trackpad app icon">

[简体中文](README.zh-CN.md) · [v1.24 Downloads](https://github.com/gc66656/magic-mouse-trackpad/releases/tag/v1.24) · [Download v1.25 Beta 1](https://github.com/gc66656/magic-mouse-trackpad/releases/download/v1.25-beta.1/Magic-Mouse-Trackpad-1.25-beta.1-macOS.zip)

**December 28, 2026 update** · Experimental support for macOS 14 Sonoma and 15 Sequoia uses frosted backgrounds. macOS 26 and later retain Liquid Glass. The beta improves short two-finger swipe detection. The optional author preset now includes native momentum, short swipe assist and updated pointer speed. Applying it changes system mouse preferences. Gestures on older systems still need hardware testing. [Changelog](CHANGELOG.md) · [Report an issue](https://github.com/gc66656/magic-mouse-trackpad/issues)

Use an Apple Magic Mouse as a small trackpad. Leave the mouse on your desk and use its touch surface to move the pointer, scroll, zoom, rotate, and drag.

![Animated gesture guide. Left: slide two fingers together to pan a canvas. Right: tap once, lift, touch again, and slide with one finger to drag.](docs/media/trackpad-gestures.gif)

**Left:** Slide two fingers together to pan in a compatible design app. **Right:** Tap once, lift, then touch again and slide to drag. Lift to release.

**Two-finger right-click.** Tap lightly with both fingers together, then lift to open the context menu.

![Animation of a two-finger tap opening a right-click menu.](docs/media/two-finger-right-click.gif)

**Three-finger system gestures.** On the left, the desktop follows the swipe, then returns when the next swipe reverses before release. On the right, pinch with your thumb and two fingers to open Apps, or spread them to show the desktop. See the [changelog](CHANGELOG.md).

![Animated three-finger desktop swipe, reversal, pinch and spread.](docs/media/three-finger-system-gestures.gif)

**Three-finger vertical gestures.** The left panel starts with an upward swipe for Mission Control. The right panel starts with a downward swipe for the active app’s windows. Keep the same three fingers on the mouse and reverse direction to continue. Pinch and spread can also alternate without lifting.

![三指上下滑动示意 / Three-finger vertical swipe animation](docs/media/three-finger-vertical-gestures.gif)

## What sets Magic Mouse Trackpad apart

The upstream project already moves the pointer from touch input and passes through the Magic Mouse’s native scroll events during a two-finger gesture. Magic Mouse Trackpad builds on this with explicit single-finger double-click recognition, tap-to-drag, and two-axis scrolling that uses native deltas where available and fills in missing movement from the touch positions. Compatible design apps can use those two axes to pan freely, including diagonally. [Magic Mouse Toolkit by mori0818](https://github.com/mori0818/magic-mouse-toolkit)

- **Two-finger scrolling and canvas panning.** Swipe to produce continuous horizontal and vertical scrolling with inertia, without pressing the mouse or pausing first. Compatible design apps can use the same input to pan the canvas.
- **One-finger tap-to-drag.** Tap once, touch down again, then slide to drag. Lift your finger to release. You can select text or drag an object while the mouse stays on the desk.
- **Touch input tuned for the mouse surface.** Pointer movement adapts to how fast you slide. Scrolling filters small jitters, accumulates slow movement, and can continue if one finger briefly drops out of the touch reports.

## Install

1. Choose the beta above for experimental macOS 14 and 15 support, or download `Magic-Mouse-Trackpad-1.24-macOS.zip` from [Release v1.24](https://github.com/gc66656/magic-mouse-trackpad/releases/tag/v1.24) and extract it.
2. Move **Magic Mouse Trackpad.app** to Applications and open it. This community build is ad-hoc signed and is not Apple-notarized. If macOS blocks it, review the download and use **System Settings → Privacy & Security → Open Anyway**, or build it from source.
3. Enable the app in **System Settings → Privacy & Security → Accessibility**. Trackpad Mode starts automatically after permission is available and can be toggled from the menu bar.

Stable v1.24 requires macOS 26 or later. The beta adds experimental support for macOS 14 and 15. Both builds require a Magic Mouse, run on Apple silicon and Intel, and offer English, Japanese and Simplified Chinese.

## Gestures

| Gesture | Action |
| --- | --- |
| Slide or tap with one finger | Move the pointer or left-click |
| Tap twice, lifting both times | Double-click |
| Tap, touch again, and hold | Hold left click. Slide your finger or move the mouse body to drag. Lift to release. |
| Tap with two fingers | Right-click |
| Slide two fingers together | Continuous horizontal and vertical scrolling with inertia |
| Pinch, spread, or turn two fingers | Zoom or rotate in supported apps |

During a touch-driven drag, the app detaches the hardware pointer from the cursor until touch movement stops or the drag is released. This prevents the mouse body from interrupting finger-based positioning. Two-finger gestures lock to one action for the duration of the gesture. Zoom and rotation use private macOS gesture fields, so support can vary by app or macOS version.

## Build from source

Use Xcode or the Command Line Tools with a macOS 26 SDK or newer.

```sh
./build.sh
open "build/Magic Mouse Toolkit.app"
```

For Command Line Tools that default to a macOS 27 SDK without the SwiftUI macro plugin, select an installed 26.5 SDK with `SDKROOT="$(xcrun --sdk macosx26.5 --show-sdk-path)" ./build.sh`. Use `SIGN_ID` to specify a signing identity for your own builds.

## License and credits

GPL-3.0-only. This project builds on [Magic Mouse Toolkit](https://github.com/mori0818/magic-mouse-toolkit) by mori0818. See the [license](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).
