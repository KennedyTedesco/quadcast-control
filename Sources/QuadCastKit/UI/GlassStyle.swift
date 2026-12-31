import SwiftUI

enum HeroCardMood: Equatable {
    case live
    case muted
    case unavailable
}

enum CardMetrics {
    static let spacing: CGFloat = 10
    static let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
}

extension View {
    func heroCard(_ mood: HeroCardMood) -> some View {
        surface(mood == .unavailable ? .recessed : .glass(isLive: mood == .live), in: CardMetrics.shape)
    }

    func moduleCard() -> some View {
        surface(.glass(), in: CardMetrics.shape)
    }

    func statusPill() -> some View {
        surface(.glass(), in: Capsule())
    }

    func recessedCard() -> some View {
        surface(.recessed, in: CardMetrics.shape)
    }

    func hairline(in shape: some InsettableShape) -> some View {
        modifier(Hairline(shape: shape))
    }

    // The glass sits behind the content, not on it. Glass makes its own content vibrant, which washes out the red LED.
    // For the same reason there is no `GlassEffectContainer`: it lifts the glass above the content of the card.
    private func surface(_ style: SurfaceStyle, in shape: some InsettableShape) -> some View {
        background { Surface(style: style, shape: shape) }
    }
}

private enum SurfaceStyle {
    case glass(isLive: Bool = false)
    case recessed
}

private struct Surface<S: InsettableShape>: View {
    private static var crimson: Color { Color(red: 0.9, green: 0.03, blue: 0.13) }

    let style: SurfaceStyle
    let shape: S

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch style {
        case .recessed:
            shape.fill(Color.primary.opacity(0.045)).hairline(in: shape)
        case .glass(let isLive):
            if #available(macOS 26, *) {
                Color.clear.glassEffect(.regular.tint(isLive ? Self.crimson.opacity(colorScheme == .dark ? 0.08 : 0.14) : nil), in: shape)
            } else {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay { shape.fill(Self.crimson.opacity(isLive ? 0.12 : 0)) }
                    .hairline(in: shape)
            }
        }
    }
}

private struct Hairline<S: InsettableShape>: ViewModifier {
    let shape: S

    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content.overlay {
            shape.strokeBorder(Color.primary.opacity(contrast == .increased ? 0.45 : 0.1), lineWidth: 0.5)
        }
    }
}
