# Changelog

## v1.24 · 2026-12-25

- Switch the app between Simplified Chinese, Japanese and English from Advanced Settings. Wrap longer labels and make the main settings scrollable.
- Add the GitHub project link and Star invitation to the About window.

- 在高级设置中即时切换简体中文、日语和英语。较长标签会换行，主界面的设置列表可滚动。
- 关于窗口新增 GitHub 项目入口和 Star 提示。

- Swipe up with three fingers for Mission Control, or down for the active app’s windows. Reverse either vertical motion or alternate pinch and spread while the same three fingers stay on the mouse. Horizontal Space swipes and two-finger scrolling keep their existing behavior.
- Update the in-app animations and README GIFs to show continuous motion. Add the centered mouse and translucent pinch gesture app icon.

- 三指上滑打开调度中心，下滑查看当前 App 窗口。上下滑、捏合和张开都可以保持三指接触并反向切换。三指横扫和双指滚动沿用原有逻辑。
- 更新内置动画和 README 动图，演示不抬手的连续操作。加入侧视鼠标与半透明捏合手势的新图标。

## v1.23 · 2026-12-23

### Added

- Switch between adjacent desktops and full-screen apps with a three-finger horizontal swipe. The Dock follows the measured finger displacement and handles the release animation. Reverse the stroke before lifting to cancel.
- Pinch with a thumb and two fingers to open Apps. Spread the same three fingers to show the desktop.
- Add animated onboarding and a permanent Gesture Guide button. The guide demonstrates the desktop moving with the swipe and returning when the swipe is cancelled.
- Add an author-recommended preset and a macOS mouse settings panel. The preset enables three-finger space switching, saves the native two-finger space swipe as off, and keeps horizontal and vertical scrolling and momentum on. You can check the native gesture in **Mouse → More Gestures**.

### Fixed

- Report Magic Mouse battery levels from supported Apple mouse devices. Keep the live touch panel updating in Trackpad Mode and show raw contact rows separately from confirmed contacts.
- Default to a normal left-click when physically pressing with two fingers. Two-finger middle-click remains available as an option.
- Require deliberate motion before a resting single finger moves the pointer in Trackpad Mode. Preserve the existing tap-and-drag thresholds.

### 中文开发日志

- 三指横扫切换桌面和全屏 App，画面随手指移动，松手后由 Dock 完成过渡。往回滑可以取消。
- 拇指加两指捏合打开 App 列表，张开显示桌面。内置教程动画已加入跟手切换和取消示范，主界面可随时重看。
- 「作者推荐设置」启用三指切换，将系统双指切换保存为关闭，并保留双指横纵滚动及惯性。系统鼠标面板显示电量、跟踪速度、指针加速等设置。
- 修正电量识别与触控板模式下的实时触点显示。双指实际按下默认用左键，可在设置中改为中键。
- 触控板模式下，单指需要明确滑动才会移动指针，并保留原有轻点拖拽参数。

## v1.22 · 2026-12-21

### Fixed

- Prevent accidental two-finger scrolling when the Magic Mouse itself moves with two fingers resting on its surface. A fresh finger stroke can scroll once the mouse stops moving.

## v1.21 · 2026-12-18

### Changed

- Two-finger scrolling uses the native Magic Mouse deltas and momentum whenever macOS supplies them. When an axis is missing, supplement it from the measured finger movement. As the angle changes, blend the missing component gradually so shallow diagonals can pan in both directions.
- Recognize short horizontal and diagonal strokes with uneven fingertip movement and tolerate a brief missing contact during a two-finger stroke.
- Lock tap-and-drag to the first deliberate input source for the duration of the gesture. Give optical mouse motion priority when both sources qualify within 12 ms. Preserve the existing touch-drag thresholds, filtering, and acceleration.

### Fixed

- Pause touch-driven pointer motion while a physical mouse button is held so the native left-button drag can select text.

## v1.20 · 2026-11-30

### Changed

- Make short two-finger slides easier to start in both vertical directions. The scroll gain increases when the fingers start near the edge they are moving toward, while horizontal motion keeps its own response.
- Estimate momentum from touch-frame timestamps, recent velocity, and changes in speed. Slow strokes end with little or no momentum, and quick flicks coast farther.
- Pair continuous pixel scrolling with macOS gesture phases and keep the pixel and fixed-point deltas on the same scale. Preserve contact tracking through brief one-finger dropouts.
- Make ordinary single-finger pointer movement respond to smaller strokes, with extra vertical assistance near the front and rear edges.
- Retain the original start threshold, motion filtering, and acceleration for single-finger tap-and-drag.

## v1.19 · 2026-11-26

### Changed

- Generate continuous, two-axis pixel scrolling directly from Magic Mouse touch frames. Include the initial movement that triggered scroll recognition. Compatible apps can use the same input to pan a canvas.
- Filter small touch-coordinate fluctuations while accumulating slow intentional movement. Preserve an active scroll through a brief missing-finger report of up to 35 ms, and resume from a fresh position when the contact returns.
- Keep the cursor from moving when one finger remains after a two-finger gesture.
- Generate a momentum tail from recent touch movement and cancel it when a new gesture starts.
- Close scroll events when the utility quits, touch monitoring stops, or Accessibility access is revoked.
