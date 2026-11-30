# Changelog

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
