import SwiftUI

struct MouseGestureGuide: View {
    static let automaticDisplayKey = "mmt.guide.hideAutomaticDisplay"

    @Binding var hideAutomaticGuide: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(appLocalizedString("Gesture Guide", comment: "Gesture guide title"))
                .font(.title2.bold())

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    gesture("One-finger slide to move the pointer", demo: .pointer,
                            instruction: "In Trackpad Mode, slide one finger across the surface to move the pointer while the mouse stays still.")
                    gesture("One-finger double-tap and drag", demo: .drag,
                            instruction: "In Trackpad Mode, lightly tap twice. Keep your finger down on the second tap and slide to drag. Lift to release.")
                    gesture("Two-finger scroll and pan", demo: .pan,
                            instruction: "Slide two fingers together to scroll. On a canvas that supports two-axis scrolling, slide in any direction to pan.")
                    gesture("Two-finger tap for right-click", demo: .rightClick,
                            instruction: "In Trackpad Mode, lightly tap with both fingers at the same time, without pressing the mouse.")
                    gesture("Two-finger press for left-click", demo: .leftClick,
                            instruction: "Rest two fingers on the surface and press the mouse down. This defaults to left-click unless two-finger middle-click is enabled.")
                    gesture("Three-finger swipe between spaces", demo: .spaces,
                            instruction: "Swipe three fingers to move between desktops and full-screen apps. Slide back before lifting to cancel.")
                    gesture("Three-finger swipe up: Mission Control", demo: .missionControl,
                            instruction: "Slide three fingers toward the front for Mission Control. Reverse toward your wrist to switch gestures without lifting.")
                    gesture("Three-finger swipe down: App windows", demo: .appWindows,
                            instruction: "Slide three fingers toward your wrist for the current app’s windows. Reverse toward the front without lifting.")
                    gesture("Three-finger pinch and spread", demo: .pinch,
                            instruction: "Rest your thumb below two fingers. Pinch to view apps, then spread to show the desktop without lifting.")
                }
            }
            .frame(height: 390)

            Divider()

            Toggle(appLocalizedString("Never show automatically", comment: "Tutorial visibility"), isOn: $hideAutomaticGuide)
            HStack {
                Spacer()
                Button(appLocalizedString("Done", comment: "Close tutorial")) { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 570)
    }

    private func gesture(_ title: String, demo: GestureDemo.Kind, instruction: String) -> some View {
        HStack(spacing: 16) {
            GestureDemo(kind: demo).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(appLocalizedString(title, comment: "Gesture title")).font(.headline)
                Text(appLocalizedString(instruction, comment: "Gesture instructions")).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct GestureDemo: View {
    enum Kind {
        case pointer, drag, pan, rightClick, leftClick, spaces, missionControl, appWindows, pinch
    }

    let kind: Kind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { tick in
            let time = reduceMotion ? 1.55 : max(0, tick.date.timeIntervalSince(start)).truncatingRemainder(dividingBy: 3)
            let dragProgress = progress(time, from: 0.95, to: 1.95)
            let panProgress = progress(time, from: 0.55, to: 1.95)
            let movement = kind == .drag ? dragProgress : panProgress
            let isPress = kind == .leftClick && (0.74..<1.12).contains(time)
            let isClick = kind == .leftClick || kind == .rightClick
            let returningSwipe = time >= 1.5
            let spaceProgress = returningSwipe
                ? 0.42 * (progress(time, from: 1.68, to: 2.04) - progress(time, from: 2.04, to: 2.48))
                : 0.73 * progress(time, from: 0.20, to: 0.98) + 0.27 * progress(time, from: 0.98, to: 1.28)
            let spaceDirection = returningSwipe ? 1.0 : -1.0
            let spaceOffset = -70 * (returningSwipe ? 1 - spaceProgress : spaceProgress)
            let reversing = time >= 1.5
            let pinchProgress = reversing ? progress(time, from: 1.75, to: 2.48) : 1 - progress(time, from: 0.28, to: 1.0)
            let verticalWindowDemo = kind == .missionControl || kind == .appWindows
            let verticalProgress = progress(time, from: 0.31, to: 0.98)
            let verticalReverse = progress(time, from: 1.33, to: 2.35)
            let reverseOverview = verticalReverse > 0.54
            let showsOverview = (kind == .missionControl) != reverseOverview
            let windowProgress = max(verticalProgress, verticalReverse)
            let verticalOffset = (kind == .missionControl ? -1.0 : 1.0) * (18 * verticalProgress - 36 * verticalReverse)
            let touching = switch kind {
            case .missionControl, .appWindows: (0.18..<2.64).contains(time)
            case .spaces: (0.12..<0.98).contains(time) || (1.60..<2.49).contains(time)
            case .pinch: (0.15..<2.63).contains(time)
            case .pointer, .pan: (0.38..<2.06).contains(time)
            case .leftClick: (0.40..<1.24).contains(time)
            case .drag: (0.28..<0.56).contains(time) || (0.80..<2.06).contains(time)
            case .rightClick: (0.59..<0.97).contains(time)
            }

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.45))
                RoundedRectangle(cornerRadius: 20)
                    .fill(.background)
                    .strokeBorder(.secondary.opacity(0.35))
                    .frame(width: 52, height: 76)
                    .scaleEffect(isPress ? 0.91 : 1)
                    .position(x: 35, y: 48 + (isPress ? 3 : 0))
                RoundedRectangle(cornerRadius: 7)
                    .fill(.background)
                    .strokeBorder(.secondary.opacity(0.35))
                    .frame(width: 83, height: 64)
                    .position(x: 111, y: 48)

                Group {
                    switch kind {
                    case .spaces:
                        ZStack(alignment: .topLeading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.accentColor.opacity(0.2))
                                .frame(width: 64, height: 47)
                                .position(x: 41 + spaceOffset, y: 31)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.accentColor.opacity(0.5))
                                .frame(width: 64, height: 47)
                                .position(x: 111 + spaceOffset, y: 31)
                        }
                        .frame(width: 81, height: 62)
                        .clipped()
                        .position(x: 111, y: 48)
                    case .missionControl, .appWindows:
                        if showsOverview {
                            HStack(spacing: 3) {
                                ForEach(0..<3) { index in
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(Color.accentColor.opacity(index == 0 ? 0.65 : 0.20))
                                        .frame(width: 16, height: 9)
                                }
                            }
                            .opacity(windowProgress)
                            .position(x: 111, y: 27)
                        }
                        ForEach(0..<3) { index in
                            let distance = Double(index - 1) * 22 * windowProgress
                            let color = showsOverview && index != 1 ? Color.teal : Color.accentColor
                            RoundedRectangle(cornerRadius: 4)
                                .fill(color.opacity(0.22 + 0.13 * Double(index)))
                                .strokeBorder(color.opacity(0.65))
                                .frame(width: 34 - 13 * windowProgress, height: 24 - 7 * windowProgress)
                                .position(x: 111 + distance, y: 47 + 6 * windowProgress)
                        }
                    case .pinch:
                        Image(systemName: time >= 2.13 ? "macwindow" : "square.grid.3x3.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(Color.accentColor)
                            .opacity(progress(time, from: 0.6, to: 1.0))
                            .position(x: 111, y: 48)
                    case .pointer:
                        Image(systemName: "cursorarrow")
                            .font(.system(size: 15, weight: .semibold))
                            .position(x: 88 + 43 * movement, y: 30 + 28 * movement)
                    case .leftClick:
                        if (0.74..<1.55).contains(time) {
                            Circle().strokeBorder(Color.accentColor, lineWidth: 2)
                                .frame(width: 25, height: 25)
                                .position(x: 106, y: 44)
                        }
                        Image(systemName: "cursorarrow")
                            .font(.system(size: 15, weight: .semibold))
                            .position(x: 110, y: 48)
                    case .drag:
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.accentColor.opacity(0.25))
                            .overlay {
                                RoundedRectangle(cornerRadius: 4).strokeBorder(Color.accentColor)
                            }
                            .frame(width: 27, height: 20)
                            .position(x: 91 + 37 * movement, y: 39 + 15 * movement)
                        Image(systemName: "cursorarrow")
                            .font(.system(size: 13, weight: .semibold))
                            .position(x: 101 + 37 * movement, y: 49 + 15 * movement)
                    case .pan:
                        Canvas { context, _ in
                            let shiftX = 26 * panProgress
                            let shiftY = 17 * panProgress
                            for index in -2...6 {
                                let x = Double(index) * 15 + shiftX
                                let y = Double(index) * 15 + shiftY
                                var line = Path()
                                line.move(to: CGPoint(x: x, y: 0))
                                line.addLine(to: CGPoint(x: x, y: 62))
                                line.move(to: CGPoint(x: 0, y: y))
                                line.addLine(to: CGPoint(x: 81, y: y))
                                context.stroke(line, with: .color(.secondary.opacity(0.25)))
                            }
                            let card = CGRect(x: 10 + shiftX, y: 11 + shiftY, width: 24, height: 19)
                            context.fill(Path(roundedRect: card, cornerRadius: 4), with: .color(.accentColor.opacity(0.65)))
                        }
                        .frame(width: 81, height: 62)
                        .clipShape(.rect(cornerRadius: 6))
                        .position(x: 111, y: 48)
                    case .rightClick:
                        Image(systemName: "cursorarrow")
                            .font(.system(size: 13, weight: .semibold))
                            .position(x: 94, y: 31)
                        if time >= 0.97 {
                            Image(systemName: "list.bullet.rectangle")
                                .font(.system(size: 25))
                                .foregroundStyle(Color.accentColor)
                                .position(x: 116, y: 53)
                        }
                    }
                }

                if kind == .spaces {
                    ForEach(0..<3) { index in
                        contact(touching)
                            .position(x: 25 + spaceDirection * min(12, 16 * spaceProgress) + 11 * Double(index), y: 43)
                    }
                } else if verticalWindowDemo {
                    ForEach(0..<3) { index in
                        contact(touching)
                            .position(x: 24 + 11 * Double(index),
                                      y: 47 + verticalOffset)
                    }
                } else if kind == .pinch {
                    let spread = 9 + 4 * pinchProgress
                    ForEach(0..<2) { index in
                        contact(touching)
                            .position(x: 35 + (index == 0 ? -spread : spread),
                                      y: 39 - 11 * pinchProgress)
                    }
                    contact(touching)
                        .position(x: 31 - 6 * pinchProgress, y: 55 + 13 * pinchProgress)
                } else {
                    contact(touching)
                    .position(x: 25 + (isClick ? 0 : 12 * movement),
                              y: 31 + (isClick ? (isPress ? 3 : 0) : 20 * movement))
                    if kind == .pan || isClick {
                        contact(touching)
                            .position(x: 40 + (kind == .pan ? 12 * movement : 0),
                                      y: 31 + (kind == .pan ? 20 * movement : (isPress ? 3 : 0)))
                    }
                }
            }
        }
        .frame(width: 162, height: 96)
    }

    private func progress(_ time: Double, from start: Double, to end: Double) -> Double {
        min(1, max(0, (time - start) / (end - start)))
    }

    private func contact(_ touching: Bool) -> some View {
        Circle()
            .fill(touching ? Color.accentColor : Color.clear)
            .strokeBorder(touching ? Color.accentColor : Color.secondary.opacity(0.5), lineWidth: 1.5)
            .frame(width: 11, height: 11)
    }
}
