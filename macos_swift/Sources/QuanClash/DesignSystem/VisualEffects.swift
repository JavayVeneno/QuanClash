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

// MARK: - Unified App-Wide Vision Pro Ambient Spatial Room Backdrop

struct SpatialAmbientCanvas: View {
    let palette: ThemePalette

    var body: some View {
        let primaryOpacity: Double = {
            if palette.spatialDepth {
                return palette.isDark ? 0.24 : 0.16
            }
            return palette.isDark ? 0.10 : 0.06
        }()
        let secondaryOpacity: Double = {
            if palette.spatialDepth {
                return palette.isDark ? 0.15 : 0.10
            }
            return palette.isDark ? 0.05 : 0.03
        }()

        ZStack {
            LinearGradient(
                colors: palette.ambientBaseColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [palette.accent.opacity(primaryOpacity), .clear],
                center: UnitPoint(x: 0.16, y: 0.08),
                startRadius: 20,
                endRadius: 540
            )
            RadialGradient(
                colors: [palette.accent.opacity(secondaryOpacity), .clear],
                center: UnitPoint(x: 0.88, y: 0.86),
                startRadius: 20,
                endRadius: 480
            )
        }
        .animation(.easeInOut(duration: 0.32), value: palette.isDark)
        .animation(.easeInOut(duration: 0.32), value: palette.spatialDepth)
    }
}

// MARK: - Architectural & VisionOS Spatial Crystal Surface Card (Global Theme-Driven)

struct SurfaceCardModifier: ViewModifier {
    let palette: ThemePalette
    var cornerRadius: CGFloat = 20
    var highlightColor: Color? = nil
    var interactiveHover: Bool = false
    @State private var isHovered = false
    @State private var hoverPoint: CGPoint? = nil

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let rimTint = highlightColor ?? palette.accent

        content
            .background(
                GeometryReader { geo in
                    ZStack {
                        if palette.spatialDepth {
                            shape.fill(
                                LinearGradient(
                                    colors: palette.isDark
                                        ? (palette.mode == .oled
                                            ? [Color(hex: "#171A24").opacity(0.84), Color(hex: "#0D0F16").opacity(0.92)]
                                            : [Color(hex: "#25293D").opacity(0.76), Color(hex: "#141623").opacity(0.86)])
                                        : [Color.white.opacity(0.86), Color(hex: "#F8F9FF").opacity(0.72)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            shape.fill(
                                LinearGradient(
                                    colors: [Color.clear, rimTint.opacity(palette.isDark ? 0.11 : 0.055)],
                                    startPoint: .center,
                                    endPoint: .bottom
                                )
                            )
                            if interactiveHover, let pt = hoverPoint {
                                RadialGradient(
                                    colors: [
                                        Color.white.opacity(palette.isDark ? 0.10 : 0.58),
                                        Color.clear
                                    ],
                                    center: UnitPoint(
                                        x: max(0, min(1, pt.x / max(geo.size.width, 1))),
                                        y: max(0, min(1, pt.y / max(geo.size.height, 1)))
                                    ),
                                    startRadius: 6,
                                    endRadius: max(geo.size.width * 0.52, 140)
                                )
                                .clipShape(shape)
                                .allowsHitTesting(false)
                            }
                        } else {
                            shape.fill(palette.cardGradient)
                        }

                        if let highlightColor {
                            shape.fill(highlightColor.opacity(palette.isDark ? 0.12 : 0.055))
                        }
                    }
                }
            )
            .overlay(
                Group {
                    if palette.spatialDepth {
                        shape.strokeBorder(
                            LinearGradient(
                                stops: palette.isDark
                                    ? [
                                        .init(color: .white.opacity(0.40), location: 0.0),
                                        .init(color: rimTint.opacity(0.24), location: 0.28),
                                        .init(color: .white.opacity(0.05), location: 0.54),
                                        .init(color: rimTint.opacity(0.28), location: 0.82),
                                        .init(color: .white.opacity(0.22), location: 1.0)
                                    ]
                                    : [
                                        .init(color: .white.opacity(0.95), location: 0.0),
                                        .init(color: rimTint.opacity(0.24), location: 0.28),
                                        .init(color: .white.opacity(0.14), location: 0.54),
                                        .init(color: rimTint.opacity(0.28), location: 0.82),
                                        .init(color: .white.opacity(0.72), location: 1.0)
                                    ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: highlightColor != nil ? 1.25 : 1.05
                        )
                    } else {
                        shape.strokeBorder(
                            highlightColor?.opacity(palette.isDark ? 0.65 : 0.55)
                                ?? (isHovered && interactiveHover ? palette.accent.opacity(palette.isDark ? 0.36 : 0.25) : palette.cardBorder),
                            lineWidth: highlightColor != nil ? 1.15 : 0.65
                        )
                    }
                }
            )
            .overlay(
                Group {
                    if let highlightColor, palette.spatialDepth {
                        shape.strokeBorder(highlightColor.opacity(palette.isDark ? 0.72 : 0.60), lineWidth: 1.35)
                    } else if !palette.spatialDepth {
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
                    }
                }
            )
            .shadow(
                color: highlightColor?.opacity(palette.isDark ? 0.28 : 0.18)
                    ?? (palette.spatialDepth
                        ? (isHovered && interactiveHover
                            ? palette.accent.opacity(palette.isDark ? 0.22 : 0.16)
                            : (palette.isDark ? Color.black.opacity(0.52) : palette.accent.opacity(0.09)))
                        : (isHovered && interactiveHover ? palette.accent.opacity(palette.isDark ? 0.14 : 0.12) : palette.cardShadow)),
                radius: isHovered && interactiveHover ? (palette.spatialDepth ? 20 : 16) : (palette.spatialDepth ? 15 : 12),
                x: 0,
                y: isHovered && interactiveHover ? (palette.spatialDepth ? 10 : 8) : (palette.spatialDepth ? 7 : 5)
            )
            .offset(y: isHovered && interactiveHover ? (palette.spatialDepth ? -2.2 : -1.2) : 0)
            .animation(.spring(response: 0.28, dampingFraction: 0.82), value: isHovered)
            .onContinuousHover { phase in
                guard interactiveHover else { return }
                switch phase {
                case .active(let loc):
                    hoverPoint = loc
                    if !isHovered { isHovered = true }
                case .ended:
                    hoverPoint = nil
                    isHovered = false
                }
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
        let rimTint = selectedAccent ?? palette.accent
        let useDepth = palette.spatialDepth

        content()
            .background(
                GeometryReader { geo in
                    ZStack {
                        if useDepth {
                            shape.fill(
                                LinearGradient(
                                    colors: palette.isDark
                                        ? (palette.mode == .oled
                                            ? [Color(hex: "#181B26").opacity(0.84), Color(hex: "#0D0F16").opacity(0.92)]
                                            : [Color(hex: "#262A3E").opacity(0.76), Color(hex: "#141623").opacity(0.86)])
                                        : [Color.white.opacity(0.88), Color(hex: "#F7F8FF").opacity(0.74)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            shape.fill(
                                LinearGradient(
                                    colors: [Color.clear, rimTint.opacity(palette.isDark ? 0.13 : 0.065)],
                                    startPoint: .center,
                                    endPoint: .bottom
                                )
                            )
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
                        } else {
                            shape.fill(palette.cardGradient)
                        }
                    }
                }
            )
            // Continuous diagonal chamfered visionOS optical edge rim (driven by global Accent Color)
            .overlay(
                Group {
                    if useDepth {
                        shape.strokeBorder(
                            LinearGradient(
                                stops: palette.isDark
                                    ? [
                                        .init(color: .white.opacity(0.46), location: 0.0),
                                        .init(color: rimTint.opacity(0.28), location: 0.26),
                                        .init(color: .white.opacity(0.05), location: 0.50),
                                        .init(color: rimTint.opacity(0.32), location: 0.78),
                                        .init(color: .white.opacity(0.26), location: 1.0)
                                    ]
                                    : [
                                        .init(color: .white.opacity(0.96), location: 0.0),
                                        .init(color: rimTint.opacity(0.28), location: 0.26),
                                        .init(color: .white.opacity(0.12), location: 0.52),
                                        .init(color: rimTint.opacity(0.32), location: 0.78),
                                        .init(color: .white.opacity(0.74), location: 1.0)
                                    ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.25
                        )
                    } else {
                        shape.strokeBorder(palette.cardBorder, lineWidth: 0.7)
                    }
                }
            )
            .overlay(
                Group {
                    if let selectedAccent {
                        shape.strokeBorder(selectedAccent.opacity(0.78), lineWidth: 1.6)
                    }
                }
            )
            .shadow(
                color: selectedAccent?.opacity(palette.isDark ? 0.36 : 0.22)
                    ?? (useDepth
                        ? (palette.isDark ? Color.black.opacity(0.56) : palette.accent.opacity(0.12))
                        : palette.cardShadow),
                radius: isHovered && hoverFloat && useDepth ? 26 : (useDepth ? 18 : 12),
                x: 0,
                y: isHovered && hoverFloat && useDepth ? 14 : (useDepth ? 9 : 5)
            )
            .scaleEffect(isHovered && hoverFloat && useDepth ? 1.015 : 1.0)
            .offset(y: isHovered && hoverFloat && useDepth ? -3.0 : 0)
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

// MARK: - Authentic Windows-Consistent QuanClash Brand Icon (`assets/images/icon.png`)

enum QuanClashBrandImage {
    private static let cachedImage: NSImage? = {
        if let mainURL = Bundle.main.url(forResource: "icon", withExtension: "png"),
           let img = NSImage(contentsOf: mainURL) {
            return img
        }
        if let modURL = Bundle.module.url(forResource: "icon", withExtension: "png"),
           let img = NSImage(contentsOf: modURL) {
            return img
        }
        return nil
    }()

    static func image() -> NSImage? { cachedImage }
}

struct QuanClashBrandIcon: View {
    let accent: Color
    var size: CGFloat = 34

    var body: some View {
        Group {
            if let nsImage = QuanClashBrandImage.image() {
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.7)
                    )
                    .shadow(color: accent.opacity(0.32), radius: size * 0.22, y: size * 0.10)
            } else {
                let radius = size * 0.28
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [accent, accent.opacity(0.74)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.38), lineWidth: 0.8)
                    Image(systemName: "cloud.fill")
                        .font(.system(size: size * 0.48, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: size, height: size)
                .shadow(color: accent.opacity(0.38), radius: size * 0.24, y: size * 0.12)
            }
        }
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
