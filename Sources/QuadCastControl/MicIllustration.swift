import SwiftUI

/// A drawing of the QuadCast 2. The head glows red while the mic is live, like the LED of the real mic.
struct MicIllustration: View {
    let isLive: Bool
    let isConnected: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            head
            neck
            base
        }
        .saturation(isConnected ? 1 : 0)
        .opacity(isConnected ? 1 : 0.45)
    }

    private var head: some View {
        ZStack {
            Capsule()
                .fill(LinearGradient(colors: [Color(white: 0.30), Color(white: 0.07)], startPoint: .leading, endPoint: .trailing))
            glow
            Grille(dotColor: isLive ? .black.opacity(0.45) : .white.opacity(0.14))
                .clipShape(Capsule())
                .padding(5)
            Capsule()
                .strokeBorder(isLive ? Color.red.opacity(0.9) : Color.white.opacity(0.12), lineWidth: 1.5)
            if isConnected && !isLive {
                Image(systemName: "mic.slash.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .offset(y: -22)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .frame(width: 78, height: 140)
        .overlay { shockMount }
        .shadow(color: .red.opacity(isLive ? 0.55 : 0), radius: isLive ? 22 : 0)
    }

    private var glow: some View {
        Capsule()
            .fill(RadialGradient(colors: [.red, .red.opacity(0.35), .clear], center: .center, startRadius: 4, endRadius: 85))
            .phaseAnimator([0.7, 1.0]) { content, phase in
                content.opacity(isLive ? (reduceMotion ? 1 : phase) : 0)
            } animation: { _ in
                .easeInOut(duration: 1.4)
            }
    }

    private var shockMount: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(LinearGradient(colors: [Color(white: 0.35), Color(white: 0.15)], startPoint: .top, endPoint: .bottom))
            .frame(width: 98, height: 9)
            .offset(y: 18)
    }

    private var neck: some View {
        Rectangle()
            .fill(LinearGradient(colors: [Color(white: 0.30), Color(white: 0.12)], startPoint: .leading, endPoint: .trailing))
            .frame(width: 14, height: 22)
    }

    private var base: some View {
        Ellipse()
            .fill(LinearGradient(colors: [Color(white: 0.32), Color(white: 0.10)], startPoint: .top, endPoint: .bottom))
            .frame(width: 92, height: 16)
    }
}

private struct Grille: View {
    let dotColor: Color

    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 5
            let dot: CGFloat = 1.6
            var row = 0
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = row.isMultiple(of: 2) ? 0 : spacing / 2
                while x < size.width {
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: dot, height: dot)), with: .color(dotColor))
                    x += spacing
                }
                y += spacing * 0.87
                row += 1
            }
        }
    }
}

#Preview {
    HStack(spacing: 40) {
        MicIllustration(isLive: true, isConnected: true)
        MicIllustration(isLive: false, isConnected: true)
        MicIllustration(isLive: false, isConnected: false)
    }
    .padding(40)
}
