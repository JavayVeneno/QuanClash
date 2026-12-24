import AppKit
import SwiftUI

// MARK: - Native NSVisualEffectView Bridge

struct VisualEffectBackdrop: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    let isDark: Bool

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.state = .active
        view.material = material
        view.blendingMode = blendingMode
        view.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    }
}

// MARK: - Architectural Surface Card (Windows QuanClash 20pt Harmony + macOS Craft)

struct SurfaceCardModifier: ViewModifier {
    let palette: ThemePalette
    var cornerRadius: CGFloat = 20
    var highlightColor: Color? = nil
    var interactiveHover: Bool = false
    @State private var isHovered = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(
                ZStack {
                    shape.fill(palette.cardGradient)
                    if let highlightColor {
                        shape.fill(highlightColor.opacity(palette.isDark ? 0.12 : 0.05))
                    }
                }
            )
            .overlay(
                shape.strokeBorder(
                    highlightColor?.opacity(palette.isDark ? 0.65 : 0.55)
                        ?? (isHovered && interactiveHover ? palette.accent.opacity(palette.isDark ? 0.36 : 0.25) : palette.cardBorder),
                    lineWidth: highlightColor != nil ? 1.15 : 0.65
                )
            )
            .overlay(
                shape
                    .inset(by: 0.7)
                    .stroke(
                        LinearGradient(
                            colors: [palette.cardTopCatchlight, Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        ),
                        lineWidth: 0.6
                    )
            )
            .shadow(
                color: highlightColor?.opacity(palette.isDark ? 0.24 : 0.16)
                    ?? (isHovered && interactiveHover ? palette.accent.opacity(palette.isDark ? 0.14 : 0.12) : palette.cardShadow),
                radius: isHovered && interactiveHover ? 16 : 12,
                x: 0,
                y: isHovered && interactiveHover ? 8 : 5
            )
            .offset(y: isHovered && interactiveHover ? -1.5 : 0)
            .animation(.spring(response: 0.28, dampingFraction: 0.82), value: isHovered)
            .onHover { hovering in
                if interactiveHover { isHovered = hovering }
            }
    }
}

extension View {
    func surfaceCard(
        palette: ThemePalette,
        cornerRadius: CGFloat = 20,
        highlight: Color? = nil,
        hoverLift: Bool = false
    ) -> some View {
        modifier(SurfaceCardModifier(
            palette: palette,
            cornerRadius: cornerRadius,
            highlightColor: highlight,
            interactiveHover: hoverLift
        ))
    }
}

// MARK: - True Apple Vision Pro Optical 3D Crystal Card (Continuous Chamfer Bevel + Cursor Sheen)

struct SpatialCrystalCard<Content: View>: View {
    let palette: ThemePalette
    var cornerRadius: CGFloat = 24
    var selectedAccent: Color? = nil
    var enableCursorSheen: Bool = true
    var hoverFloat: Bool = false
    @ViewBuilder let content: () -> Content

    @State private var hoverPoint: CGPoint? = nil
    @State private var isHovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content()
            .background(
                GeometryReader { geo in
                    ZStack {
                        // Frosted glass body
                        shape.fill(
                            LinearGradient(
                                colors: palette.isDark
                                    ? [Color(hex: "#262A3E").opacity(0.76), Color(hex: "#141623").opacity(0.86)]
                                    : [Color.white.opacity(0.88), Color(hex: "#F6F7FF").opacity(0.74)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        // Subtle bottom refraction inner tint
                        shape.fill(
                            LinearGradient(
                                colors: [Color.clear, palette.accent.opacity(palette.isDark ? 0.12 : 0.06)],
                                startPoint: .center,
                                endPoint: .bottom
                            )
                        )
                        // Live cursor-tracking specular sheen
                        if enableCursorSheen, let pt = hoverPoint {
                            RadialGradient(
                                colors: [
                                    Color.white.opacity(palette.isDark ? 0.11 : 0.65),
                                    Color.clear
                                ],
                                center: UnitPoint(
                                    x: max(0, min(1, pt.x / max(geo.size.width, 1))),
                                    y: max(0, min(1, pt.y / max(geo.size.height, 1)))
                                ),
                                startRadius: 6,
                                endRadius: max(geo.size.width * 0.55, 160)
                            )
                            .clipShape(shape)
                            .allowsHitTesting(false)
                        }
                    }
                }
            )
            // Continuous 1.25pt diagonal chamfered visionOS optical edge rim
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        stops: palette.isDark
                            ? [
                                .init(color: .white.opacity(0.46), location: 0.0),
                                .init(color: Color(hex: "#7DD3FC").opacity(0.24), location: 0.25),
                                .init(color: .white.opacity(0.05), location: 0.50),
                                .init(color: Color(hex: "#A78BFA").opacity(0.28), location: 0.78),
                                .init(color: .white.opacity(0.28), location: 1.0)
                            ]
                            : [
                                .init(color: .white.opacity(0.96), location: 0.0),
                                .init(color: Color(hex: "#BAE6FD").opacity(0.40), location: 0.26),
                                .init(color: .white.opacity(0.10), location: 0.52),
                                .init(color: Color(hex: "#A78BFA").opacity(0.32), location: 0.78),
                                .init(color: .white.opacity(0.72), location: 1.0)
                            ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.25
                )
            )
            .overlay(
                Group {
                    if let selectedAccent {
                        shape.strokeBorder(selectedAccent.opacity(0.75), lineWidth: 1.6)
                    }
                }
            )
            .shadow(
                color: selectedAccent?.opacity(palette.isDark ? 0.36 : 0.22)
                    ?? (palette.isDark ? Color.black.opacity(0.58) : Color(hex: "#382E92").opacity(0.13)),
                radius: isHovered && hoverFloat ? 26 : 20,
                x: 0,
                y: isHovered && hoverFloat ? 14 : 10
            )
            .scaleEffect(isHovered && hoverFloat ? 1.018 : 1.0)
            .offset(y: isHovered && hoverFloat ? -3.5 : 0)
            .animation(.spring(response: 0.30, dampingFraction: 0.80), value: isHovered)
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    hoverPoint = location
                    if !isHovered { isHovered = true }
                case .ended:
                    hoverPoint = nil
                    isHovered = false
                }
            }
    }
}

// MARK: - Bespoke Layered 3D Brand App Icon

struct QuanClashBrandIcon: View {
    let accent: Color
    var size: CGFloat = 34

    var body: some View {
        let radius = size * 0.28
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [accent, Color(hex: "#3B82F6")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.36), lineWidth: 0.8)
            Image(systemName: "cloud.fill")
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, Color(hex: "#E0E7FF").opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .shadow(color: Color.black.opacity(0.16), radius: 3, y: 1.5)
        }
        .frame(width: size, height: size)
        .shadow(color: accent.opacity(0.35), radius: size * 0.24, y: size * 0.12)
    }
}

// MARK: - Borderless Tinted Icon Badge

struct TintedIconBadge: View {
    let color: Color
    let systemName: String
    let isDark: Bool
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(color.opacity(isDark ? 0.17 : 0.11))
            Image(systemName: systemName)
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Rising 6-Bar Equalizer (Windows QuanClash KPI Signature)

struct MicroSparkBars: View {
    let color: Color
    private let heights: [CGFloat] = [0.34, 0.56, 0.42, 0.78, 0.62, 1.0]

    var body: some View {
        HStack(alignment: .bottom, spacing: 2.5) {
            ForEach(Array(heights.enumerated()), id: \.offset) { _, frac in
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.85), color.opacity(0.24)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 3, height: max(4, frac * 20))
            }
        }
        .frame(height: 20)
    }
}

// MARK: - 4-Bar Latency Signal Strength

struct SignalStrengthBars: View {
    let delayMs: Int
    let isDark: Bool

    var body: some View {
        let level = delayMs < 65 ? 4 : (delayMs < 105 ? 3 : (delayMs < 145 ? 2 : 1))
        let activeColor: Color = delayMs < 100 ? Color(hex: "#34C759") : Color(hex: "#FF9500")
        let inactiveColor: Color = isDark ? Color.white.opacity(0.14) : Color(hex: "#0F172A").opacity(0.10)
        let heights: [CGFloat] = [5, 8, 11, 14]

        HStack(alignment: .bottom, spacing: 2) {
            ForEach(0..<4, id: \.self) { idx in
                Capsule()
                    .fill(idx < level ? activeColor : inactiveColor)
                    .frame(width: 2.5, height: heights[idx])
            }
        }
        .frame(height: 14)
    }
}

// MARK: - Machined Pill Toggle Switch

struct MachinedSwitch: View {
    @Binding var isOn: Bool
    var onChange: ((Bool) -> Void)? = nil

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.74)) {
                isOn.toggle()
            }
            onChange?(isOn)
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(
                        isOn
                            ? LinearGradient(colors: [Color(hex: "#34D058"), Color(hex: "#28B84E")], startPoint: .top, endPoint: .bottom)
                            : LinearGradient(colors: [Color.gray.opacity(0.28), Color.gray.opacity(0.24)], startPoint: .top, endPoint: .bottom)
                    )
                    .shadow(color: isOn ? Color(hex: "#34C759").opacity(0.32) : .clear, radius: 6, y: 2)

                Circle()
                    .fill(LinearGradient(colors: [.white, Color(hex: "#F2F4F8")], startPoint: .top, endPoint: .bottom))
                    .frame(width: 19, height: 19)
                    .shadow(color: .black.opacity(0.22), radius: 2.5, y: 1)
                    .padding(2.5)
            }
            .frame(width: 42, height: 24)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Animated Optical Fiber Beam

struct OpticalFiberBridge: View {
    let color: Color
    let endpointColor: Color
    let active: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !active)) { timeline in
            let phase = active ? CGFloat(timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.5)) * -24.0 : 0
            Canvas { ctx, size in
                let midY = size.height / 2
                let endX = size.width - 6

                var baseLine = Path()
                baseLine.move(to: CGPoint(x: 4, y: midY))
                baseLine.addLine(to: CGPoint(x: endX, y: midY))
                ctx.stroke(baseLine, with: .color(color.opacity(0.22)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

                ctx.stroke(
                    baseLine,
                    with: .color(color),
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round, dash: [10, 26], dashPhase: phase)
                )

                let dotRect = CGRect(x: endX - 3.5, y: midY - 3.5, width: 7, height: 7)
                ctx.fill(Path(ellipseIn: dotRect), with: .color(endpointColor))
            }
        }
        .frame(height: 14)
    }
}

// MARK: - Native App Icon View (Real NSImage or Sculpted Monogram Fallback)

struct AppIconSquare: View {
    let bundlePath: String
    let monogram: String
    let accentHex: String
    var size: CGFloat = 34

    var body: some View {
        if let nsImage = MacAppDiscovery.shared.icon(for: bundlePath) {
            Image(nsImage: nsImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: accentHex), Color(hex: accentHex).opacity(0.78)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text(monogram)
                    .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
        }
    }
}
