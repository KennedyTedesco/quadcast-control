import SwiftUI

/// The QuadCast 2 on its stand. The grille glows red while the mic is live, like the LED of the real mic.
struct MicIllustration: View {
    private static let height: CGFloat = 136

    private let isLive: Bool
    private let isConnected: Bool
    private let gain: Double
    private let animated: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A closed `MenuBarExtra` window keeps its views, and a repeating animation in them keeps using the CPU.
    @State private var isOnScreen = false

    init(isLive: Bool, isConnected: Bool, gain: Double = 0.72, animated: Bool = true) {
        self.isLive = isLive
        self.isConnected = isConnected
        self.gain = gain
        self.animated = animated
    }

    var body: some View {
        QuadCastDrawing(liveness: isLive ? 1 : 0, gain: gain)
            .frame(width: Self.height * QuadCastDrawing.aspectRatio, height: Self.height)
            .overlay(alignment: .top) {
                if isConnected && !isLive {
                    MuteBadge()
                        .offset(y: Self.height * QuadCastDrawing.grilleCenter - MuteBadge.size / 2)
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                }
            }
            .background {
                if isLive {
                    glow.transition(.opacity)
                }
            }
            .saturation(isConnected ? 1 : 0)
            .opacity(isConnected ? 1 : 0.45)
            .accessibilityHidden(true)
            .onAppear { isOnScreen = true }
            .onDisappear { isOnScreen = false }
    }

    @ViewBuilder private var glow: some View {
        let halo = LiveHalo().opacity(QuadCastDrawing.intensity(gain: gain))
        if animated && !reduceMotion && isOnScreen {
            halo.phaseAnimator([0.65, 1.0]) { content, phase in
                content.opacity(phase)
            } animation: { _ in
                .easeInOut(duration: 1.4)
            }
        } else {
            halo
        }
    }
}

private struct MuteBadge: View {
    static let size: CGFloat = 30

    var body: some View {
        Image(systemName: "mic.slash.fill")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: Self.size, height: Self.size)
            .background {
                Circle()
                    .fill(LinearGradient(colors: [Color(white: 0.42), Color(white: 0.26)], startPoint: .top, endPoint: .bottom))
                    .opacity(0.92)
                    .shadow(color: .black.opacity(0.5), radius: 4, y: 1)
            }
            .overlay {
                Circle().strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.5
                )
            }
    }
}

private struct LiveHalo: View {
    var body: some View {
        EllipticalGradient(
            colors: [.red.opacity(0.6), .red.opacity(0.2), .red.opacity(0)],
            center: .center
        )
        .frame(width: 210, height: 150)
        .offset(y: -34)
    }
}

/// A vector drawing of the QuadCast 2 that stays sharp at each size.
package struct QuadCastDrawing: View, Animatable {
    package static let aspectRatio = designSize.width / designSize.height
    /// The vertical center of the grille, as a part of the height.
    static let grilleCenter = grille.midY / designSize.height

    /// From 0 (muted) to 1 (live).
    var liveness: Double
    var gain: Double
    let grillePitch: CGFloat

    package init(liveness: Double, gain: Double, grillePitch: CGFloat = 3.7) {
        self.liveness = liveness
        self.gain = gain
        self.grillePitch = grillePitch
    }

    nonisolated package var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(liveness, gain) }
        set { (liveness, gain) = (newValue.first, newValue.second) }
    }

    nonisolated static func intensity(gain: Double) -> Double { 0.55 + 0.45 * gain }

    package var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / Self.designSize.width, y: size.height / Self.designSize.height)
            drawStand(in: context)
            drawBody(in: context)
            drawGrille(in: context)
            drawShockMount(in: context)
            drawDial(in: context)
        }
    }
}

nonisolated private extension QuadCastDrawing {
    static let designSize = CGSize(width: 88, height: 136)
    static let centerX: CGFloat = 44
    static let radius: CGFloat = 20
    static let housing = CGRect(x: centerX - radius, y: 2, width: radius * 2, height: 104)
    static let capHeight: CGFloat = 7.5
    static let grille = CGRect(x: centerX - radius, y: 12, width: radius * 2, height: 44)
    static let plates = [CGRect(x: 4, y: 61.5, width: 80, height: 5), CGRect(x: 4, y: 73.5, width: 80, height: 5)]
    static let dialCenter = CGPoint(x: centerX, y: 92.5)
    static let dialSweep = 135.0
    static let dialLEDs = 11

    /// Light that falls on a dark anodized cylinder from the front left.
    static let anodized = Gradient(stops: [
        .init(color: Color(white: 0.30), location: 0),
        .init(color: Color(white: 0.16), location: 0.08),
        .init(color: Color(white: 0.44), location: 0.27),
        .init(color: Color(white: 0.24), location: 0.45),
        .init(color: Color(white: 0.13), location: 0.75),
        .init(color: Color(white: 0.09), location: 0.93),
        .init(color: Color(white: 0.28), location: 1),
    ])

    static func across(_ rect: CGRect, _ gradient: Gradient) -> GraphicsContext.Shading {
        .linearGradient(gradient, startPoint: CGPoint(x: rect.minX, y: 0), endPoint: CGPoint(x: rect.maxX, y: 0))
    }

    static func down(_ rect: CGRect, _ colors: [Color]) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY))
    }

    static func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    func drawStand(in context: GraphicsContext) {
        let top = CGRect(x: 5, y: 120, width: 78, height: 10)

        var shadow = context
        shadow.addFilter(.blur(radius: 2))
        shadow.fill(Path(ellipseIn: top.offsetBy(dx: 0, dy: 4)), with: .color(.black.opacity(0.4)))

        context.fill(Path(ellipseIn: top.offsetBy(dx: 0, dy: 2.5)), with: Self.across(top, Self.anodized))
        context.fill(Path(ellipseIn: top), with: Self.down(top, [Color(white: 0.17), Color(white: 0.30)]))
        context.stroke(
            Path(ellipseIn: top.insetBy(dx: 0.25, dy: 0.25)),
            with: Self.down(top, [.white.opacity(0.05), .white.opacity(0.35)]),
            lineWidth: 0.5
        )

        let foot = CGRect(x: Self.centerX - 11, y: 122, width: 22, height: 4.5)
        context.fill(Path(ellipseIn: foot), with: .color(.black.opacity(0.45)))

        let neck = CGRect(x: Self.centerX - 8.5, y: 104, width: 17, height: 20.5)
        let tapered = Path { path in
            path.move(to: CGPoint(x: neck.minX + 1.5, y: neck.minY))
            path.addLine(to: CGPoint(x: neck.maxX - 1.5, y: neck.minY))
            path.addLine(to: CGPoint(x: neck.maxX, y: neck.maxY - 1))
            path.addQuadCurve(
                to: CGPoint(x: neck.minX, y: neck.maxY - 1),
                control: CGPoint(x: neck.midX, y: neck.maxY + 1.5)
            )
            path.closeSubpath()
        }
        context.fill(tapered, with: Self.across(neck, Self.anodized))
        let slot = CGRect(x: Self.centerX - 2, y: 109, width: 4, height: 9.5)
        context.fill(Path(roundedRect: slot, cornerRadius: 2), with: .color(.black.opacity(0.75)))
    }

    func drawBody(in context: GraphicsContext) {
        let housing = Self.housing
        let shape = Path(roundedRect: housing, cornerRadii: .init(topLeading: 5, bottomLeading: 3, bottomTrailing: 3, topTrailing: 5), style: .continuous)
        context.fill(shape, with: Self.across(housing, Self.anodized))
        context.stroke(shape, with: .color(.white.opacity(0.14)), lineWidth: 0.5)

        var cap = context
        cap.clip(to: shape)
        let capRect = CGRect(x: housing.minX, y: housing.minY, width: housing.width, height: Self.capHeight)
        cap.fill(Path(capRect), with: Self.down(capRect, [.white.opacity(0.22), .white.opacity(0.02)]))
        cap.fill(Path(CGRect(x: housing.minX, y: capRect.maxY, width: housing.width, height: 0.7)), with: .color(.black.opacity(0.7)))
        cap.fill(Path(CGRect(x: housing.minX, y: capRect.maxY + 0.7, width: housing.width, height: 0.4)), with: .color(.white.opacity(0.18)))
        let bevel = Path { path in
            path.move(to: CGPoint(x: housing.minX + 4, y: housing.minY + 0.5))
            path.addLine(to: CGPoint(x: housing.maxX - 4, y: housing.minY + 0.5))
        }
        cap.stroke(
            bevel,
            with: Self.across(housing, Gradient(colors: [.white.opacity(0.1), .white.opacity(0.75), .white.opacity(0.1)])),
            lineWidth: 0.8
        )
    }

    func drawGrille(in context: GraphicsContext) {
        let holes = grilleHoles()
        context.fill(holes, with: .color(.black.opacity(0.6)))
        guard liveness > 0 else { return }

        let light = liveness * Self.intensity(gain: gain)
        let center = CGPoint(x: Self.grille.midX, y: Self.grille.midY)

        var lit = context
        lit.opacity = light
        lit.fill(holes, with: .radialGradient(
            Gradient(colors: [
                Color(red: 1, green: 0.42, blue: 0.36),
                Color(red: 1, green: 0.16, blue: 0.17),
                Color(red: 0.72, green: 0.02, blue: 0.08),
            ]),
            center: center, startRadius: 0, endRadius: 32
        ))

        lit.blendMode = .plusLighter
        lit.fill(Path(Self.grille.insetBy(dx: 0, dy: -4)), with: .radialGradient(
            Gradient(colors: [Color(red: 0.6, green: 0.06, blue: 0.07), .clear]),
            center: center, startRadius: 0, endRadius: 27
        ))
    }

    /// Hexagonal holes at equal angles around the cylinder, so they get narrower near the edges.
    func grilleHoles() -> Path {
        let grille = Self.grille
        let hole = grillePitch * 0.41
        let angleStep = grillePitch / Self.radius
        let columns = Int(1.32 / angleStep)
        let rowStep = grillePitch * 0.866
        let rows = Int((grille.height - 2 * hole) / rowStep)
        let firstRow = grille.midY - CGFloat(rows) * rowStep / 2

        return Path { path in
            for row in 0...rows {
                let y = firstRow + CGFloat(row) * rowStep
                let shift = row.isMultiple(of: 2) ? 0 : 0.5
                for column in -columns...columns {
                    let angle = (CGFloat(column) + shift) * angleStep
                    guard abs(angle) < 1.36 else { continue }
                    let x = grille.midX + Self.radius * sin(angle)
                    let halfWidth = hole * cos(angle)
                    path.move(to: CGPoint(x: x, y: y - hole * 1.1))
                    path.addLine(to: CGPoint(x: x + halfWidth, y: y - hole * 0.55))
                    path.addLine(to: CGPoint(x: x + halfWidth, y: y + hole * 0.55))
                    path.addLine(to: CGPoint(x: x, y: y + hole * 1.1))
                    path.addLine(to: CGPoint(x: x - halfWidth, y: y + hole * 0.55))
                    path.addLine(to: CGPoint(x: x - halfWidth, y: y - hole * 0.55))
                    path.closeSubpath()
                }
            }
        }
    }

    func drawShockMount(in context: GraphicsContext) {
        let upper = Self.plates[0]
        let lower = Self.plates[1]

        let yoke = Path { path in
            for side in [-1.0, 1.0] {
                func x(_ offset: CGFloat) -> CGFloat { Self.centerX + side * offset }
                path.move(to: CGPoint(x: x(Self.radius - 1), y: upper.minY - 7))
                path.addLine(to: CGPoint(x: x(Self.radius + 5), y: upper.minY - 6))
                path.addLine(to: CGPoint(x: x(Self.radius + 12), y: upper.minY + 1))
                path.move(to: CGPoint(x: x(Self.radius + 12), y: lower.maxY - 1))
                path.addLine(to: CGPoint(x: x(Self.radius + 5), y: lower.maxY + 6))
                path.addLine(to: CGPoint(x: x(Self.radius - 1), y: lower.maxY + 7))
                path.move(to: CGPoint(x: x(Self.radius + 9), y: upper.maxY - 1))
                path.addLine(to: CGPoint(x: x(Self.radius + 9), y: lower.minY + 1))
            }
        }
        context.stroke(yoke, with: .color(Color(white: 0.09)), style: .init(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
        context.stroke(yoke, with: .color(Color(white: 0.30)), style: .init(lineWidth: 1, lineCap: .round, lineJoin: .round))

        for plate in Self.plates {
            var shadow = context
            shadow.clip(to: Path(Self.housing))
            shadow.fill(
                Path(CGRect(x: Self.housing.minX, y: plate.maxY, width: Self.housing.width, height: 3)),
                with: Self.down(CGRect(x: 0, y: plate.maxY, width: 1, height: 3), [.black.opacity(0.55), .clear])
            )
            let shape = Path(roundedRect: plate, cornerRadius: 2.2, style: .continuous)
            context.fill(shape, with: Self.across(plate, Self.anodized))
            context.fill(shape, with: Self.down(plate, [.white.opacity(0.16), .clear, .black.opacity(0.35)]))
            context.stroke(
                Path { path in
                    path.move(to: CGPoint(x: plate.minX + 2, y: plate.minY + 0.35))
                    path.addLine(to: CGPoint(x: plate.maxX - 2, y: plate.minY + 0.35))
                },
                with: Self.across(plate, Gradient(colors: [.white.opacity(0.15), .white.opacity(0.55), .white.opacity(0.15)])),
                lineWidth: 0.5
            )
        }
    }

    func drawDial(in context: GraphicsContext) {
        let center = Self.dialCenter
        let bezel = CGRect(x: center.x - 11, y: center.y - 11, width: 22, height: 22)
        context.fill(Self.circle(center, 11), with: Self.down(bezel, [Color(white: 0.03), Color(white: 0.10)]))
        context.stroke(Self.circle(center, 10.8), with: Self.down(bezel, [.white.opacity(0.08), .white.opacity(0.35)]), lineWidth: 0.4)

        func point(at angle: Double, radius: CGFloat) -> CGPoint {
            let radians = angle * .pi / 180
            return CGPoint(x: center.x + radius * sin(radians), y: center.y - radius * cos(radians))
        }

        for index in 0..<Self.dialLEDs {
            let fraction = Double(index) / Double(Self.dialLEDs - 1)
            let led = Self.circle(point(at: Self.dialSweep * (2 * fraction - 1), radius: 8.6), 0.8)
            // Each LED fades in over its own part of the range, so the arc follows a small change of the gain.
            let level = min(max((gain - fraction) * Double(Self.dialLEDs - 1) + 1, 0), 1)
            context.fill(led, with: .color(.white.opacity(0.16)))
            context.fill(led, with: .color(.white.opacity(0.85 * level * (1 - liveness))))
            context.fill(led, with: .color(Color(red: 1, green: 0.3, blue: 0.28).opacity(level * liveness)))
        }

        let knob = CGRect(x: center.x - 6.2, y: center.y - 6.2, width: 12.4, height: 12.4)
        context.fill(Self.circle(center, 6.2), with: Self.down(knob, [Color(white: 0.42), Color(white: 0.14)]))
        context.fill(Self.circle(center, 5.4), with: Self.down(knob, [Color(white: 0.20), Color(white: 0.27)]))

        let angle = Self.dialSweep * (2 * gain - 1)
        let marker = Path { path in
            path.move(to: point(at: angle, radius: 2.4))
            path.addLine(to: point(at: angle, radius: 4.8))
        }
        context.stroke(marker, with: .color(.white.opacity(0.95)), style: .init(lineWidth: 1.2, lineCap: .round))
    }
}

#Preview {
    HStack(spacing: 40) {
        MicIllustration(isLive: true, isConnected: true)
        MicIllustration(isLive: false, isConnected: true, gain: 0.3)
        MicIllustration(isLive: false, isConnected: false, gain: 0)
    }
    .padding(40)
}
