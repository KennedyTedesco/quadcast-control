import QuadCastKit
import SwiftUI

/// The app icon. It fills the largest square that fits, on the macOS icon grid: a 1024 canvas with an 824 plate.
struct AppIconView: View {
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            icon(unit: side / 1024, isCloseUp: side < 64)
                .frame(width: side, height: side)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("QuadCast Control icon")
    }

    /// The close-up crops the stand, so the grille stays readable at the smallest icon sizes.
    private func icon(unit: CGFloat, isCloseUp: Bool) -> some View {
        let plate = RoundedRectangle(cornerRadius: 185.4 * unit, style: .continuous)
        let micHeight = (isCloseUp ? 1180 : 690) * unit
        return ZStack {
            plate
                .fill(RadialGradient(
                    colors: [Color(white: 0.24), Color(red: 0.10, green: 0.10, blue: 0.115), Color(red: 0.03, green: 0.03, blue: 0.04)],
                    center: UnitPoint(x: 0.5, y: 0.3),
                    startRadius: 0,
                    endRadius: 640 * unit
                ))
                .shadow(color: .black.opacity(0.35), radius: 14 * unit, y: 12 * unit)
            RadialGradient(
                colors: [Color(red: 1, green: 0.15, blue: 0.17).opacity(0.75), Color(red: 0.8, green: 0.03, blue: 0.1).opacity(0.28), .clear],
                center: UnitPoint(x: 0.5, y: isCloseUp ? 0.5 : 0.36),
                startRadius: 0,
                endRadius: 400 * unit
            )
            .clipShape(plate)
            QuadCastDrawing(liveness: 1, gain: 0.8, grillePitch: 4.9)
                .frame(width: micHeight * QuadCastDrawing.aspectRatio, height: micHeight)
                .offset(y: (isCloseUp ? 296 : 6) * unit)
                .frame(width: 824 * unit, height: 824 * unit)
                .clipShape(plate)
            plate
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.5), .white.opacity(0.08), .white.opacity(0.16)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 3 * unit
                )
        }
        .frame(width: 824 * unit, height: 824 * unit)
    }
}

#Preview {
    HStack(alignment: .bottom, spacing: 24) {
        ForEach([512, 128, 64, 32, 16] as [CGFloat], id: \.self) { side in
            AppIconView().frame(width: side, height: side)
        }
    }
    .padding(40)
}
