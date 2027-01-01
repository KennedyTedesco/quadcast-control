import SwiftUI

/// A capsule slider in the style of Control Center.
struct GainSlider: View {
    private static let trackHeight: CGFloat = 26
    private static let thumbSize: CGFloat = 22
    private static let ticks = [0.25, 0.5, 0.75]
    private static let step = 0.05

    let value: Double
    let isLive: Bool
    let onChange: @MainActor (Double) -> Void
    let onEditingChanged: @MainActor (Bool) -> Void

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDragging = false
    @State private var grabOffset: CGFloat = 0
    @GestureState private var isPressed = false

    var body: some View {
        GeometryReader { proxy in
            track(width: proxy.size.width)
                .contentShape(Capsule())
                .gesture(drag(width: proxy.size.width))
        }
        .frame(height: Self.trackHeight)
        .allowsHitTesting(isEnabled)
        .animation(isDragging || reduceMotion ? nil : .snappy(duration: 0.25), value: value)
        .animation(.easeInOut(duration: 0.25), value: isLive)
        .onChange(of: isPressed) { _, isPressed in
            // A cancelled gesture resets the gesture state, but it never calls `onEnded`.
            if !isPressed { finishDrag() }
        }
        .sensoryFeedback(trigger: Zone(value)) { old, new in
            isDragging && Zone.isDetent(from: old, to: new) ? .alignment : nil
        }
        .contentShape(.focusEffect, Capsule())
        .focusable(isEnabled, interactions: .activate)
        .onKeyPress(.leftArrow) { nudge(by: -Self.step) }
        .onKeyPress(.rightArrow) { nudge(by: Self.step) }
        .accessibilityRepresentation {
            // Wrap `onChange` in a closure to avoid a Swift 6.3.3 (Xcode 26.6) IRGen crash on `@MainActor` reabstraction thunks.
            Slider(value: Binding(get: { value }, set: { onChange($0) }), in: 0...1, step: Self.step) {
                Text("Pickup gain")
            }
            .accessibilityValue(isEnabled ? Text(value, format: .percent.precision(.fractionLength(0))) : Text("Unavailable"))
            .disabled(!isEnabled)
        }
    }

    private func track(width: CGFloat) -> some View {
        let thumbX = position(of: value, width: width)
        return ZStack(alignment: .leading) {
            Capsule()
                .fill(Color.primary.opacity(0.09).shadow(.inner(color: .black.opacity(0.2), radius: 1.5, y: 0.5)))
            if isEnabled && value > 0 {
                Capsule()
                    .fill(fill)
                    .frame(width: thumbX + Self.trackHeight / 2)
            }
            ForEach(Self.ticks, id: \.self) { tick in
                Capsule()
                    .fill(isEnabled && tick < value ? Color.white.opacity(0.45) : Color.primary.opacity(0.22))
                    .frame(width: 1.5, height: 7)
                    .offset(x: position(of: tick, width: width) - 0.75)
            }
            Image(systemName: "mic.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isEnabled ? Color.white : Color.primary.opacity(0.3))
                .shadow(color: .black.opacity(isEnabled ? 0.25 : 0), radius: 1, y: 0.5)
                .frame(width: Self.trackHeight)
                .opacity(isEnabled ? iconOpacity(thumbX: thumbX) : 1)
        }
        .frame(height: Self.trackHeight)
        .clipShape(Capsule())
        .hairline(in: Capsule())
        .overlay(alignment: .leading) {
            if isEnabled {
                thumb.offset(x: thumbX - Self.thumbSize / 2)
            }
        }
    }

    private var thumb: some View {
        Circle()
            .fill(LinearGradient(colors: [.white, Color(white: 0.93)], startPoint: .top, endPoint: .bottom))
            .strokeBorder(Color.black.opacity(0.1), lineWidth: 0.5)
            .frame(width: Self.thumbSize, height: Self.thumbSize)
            .shadow(color: .black.opacity(0.3), radius: isDragging ? 3.5 : 2, y: 1)
            .scaleEffect(isDragging ? 1.08 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isDragging)
    }

    private var fill: LinearGradient {
        let colors = isLive
            ? [Color(red: 0.72, green: 0.05, blue: 0.13), Color(red: 1, green: 0.23, blue: 0.22)]
            : [Color(white: 0.45), Color(white: 0.58)]
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }

    /// Hides the icon before the thumb touches it.
    private func iconOpacity(thumbX: CGFloat) -> Double {
        let gap = thumbX - Self.thumbSize / 2 - Self.trackHeight * 0.75
        return min(max(gap / 8, 0), 1)
    }

    private func position(of value: Double, width: CGFloat) -> CGFloat {
        Self.trackHeight / 2 + value * (width - Self.trackHeight)
    }

    private func drag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isPressed) { _, isPressed, _ in isPressed = true }
            .onChanged { gesture in
                if !isDragging { startDrag(at: gesture.startLocation.x, width: width) }
                move(to: gesture.location.x, width: width)
            }
            .onEnded { gesture in
                move(to: gesture.location.x, width: width)
                finishDrag()
            }
    }

    private func startDrag(at x: CGFloat, width: CGFloat) {
        // A press on the thumb keeps its offset, so the thumb does not jump under the pointer.
        let offset = x - position(of: value, width: width)
        grabOffset = abs(offset) <= Self.thumbSize / 2 ? offset : 0
        isDragging = true
        onEditingChanged(true)
    }

    private func move(to x: CGFloat, width: CGFloat) {
        guard isDragging, width > Self.trackHeight else { return }
        let fraction = (x - grabOffset - Self.trackHeight / 2) / (width - Self.trackHeight)
        onChange(min(max(fraction, 0), 1))
    }

    private func finishDrag() {
        guard isDragging else { return }
        isDragging = false
        onEditingChanged(false)
    }

    private func nudge(by delta: Double) -> KeyPress.Result {
        onChange(min(max(value + delta, 0), 1))
        return .handled
    }
}

private enum Zone: Equatable {
    case minimum
    case lowerHalf
    case upperHalf
    case maximum

    init(_ value: Double) {
        self = switch value {
        case ...0: .minimum
        case 1...: .maximum
        case ..<0.5: .lowerHalf
        default: .upperHalf
        }
    }

    static func isDetent(from old: Zone, to new: Zone) -> Bool {
        switch (old, new) {
        case (_, .minimum), (_, .maximum), (.lowerHalf, .upperHalf), (.upperHalf, .lowerHalf): true
        default: false
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        GainSlider(value: 0.72, isLive: true, onChange: { _ in }, onEditingChanged: { _ in })
        GainSlider(value: 0.4, isLive: false, onChange: { _ in }, onEditingChanged: { _ in })
        GainSlider(value: 0, isLive: false, onChange: { _ in }, onEditingChanged: { _ in })
            .disabled(true)
    }
    .padding(30)
    .frame(width: 300)
}
