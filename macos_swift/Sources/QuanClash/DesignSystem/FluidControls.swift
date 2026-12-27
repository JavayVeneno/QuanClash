import SwiftUI

/// Visual style presets for `FluidSegmentedControl` (04 Frosted Refractive Lens + 08 Top Spotlight Beam).
enum FluidSegmentStyle {
    /// Large full-height segmented bar (e.g. Dashboard Outbound Mode).
    case prominent
    /// Compact rounded-rectangle segmented control (e.g. Settings & Menu Bar Popover).
    case regular
    /// Pill-shaped capsule filter bar (e.g. Proxies Group Mode & Connections Filters).
    case capsule

    var outerCornerRadius: CGFloat {
        switch self {
        case .prominent: return 13
        case .regular: return 10.5
        case .capsule: return 999
        }
    }

    var thumbCornerRadius: CGFloat {
        switch self {
        case .prominent: return 10
        case .regular: return 7.5
        case .capsule: return 999
        }
    }

    var trackPadding: CGFloat {
        switch self {
        case .prominent: return 4
        case .regular: return 3.5
        case .capsule: return 3
        }
    }

    var fontSize: CGFloat {
        switch self {
        case .prominent: return 13.5
        case .regular: return 12
        case .capsule: return 12
        }
    }

    var spotlightWidth: CGFloat {
        switch self {
        case .prominent: return 28
        case .regular: return 20
        case .capsule: return 18
        }
    }

    var spotlightHeight: CGFloat {
        switch self {
        case .prominent: return 2.5
        case .regular: return 2.1
        case .capsule: return 2.0
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .prominent: return 12
        case .regular: return 12
        case .capsule: return 12
        }
    }

    var verticalPadding: CGFloat {
        switch self {
        case .prominent: return 0
        case .regular: return 6.5
        case .capsule: return 5.5
        }
    }
}

/// Reusable tactile segmented switcher fusing:
/// - **04 Frosted Refractive Lens**: optical frosted glass sliding capsule with diagonal specular chamfer rim.
/// - **08 Top Spotlight Tracking**: luminous top-edge accent light bar casting a soft conical spotlight beam onto the active item.
struct FluidSegmentedControl<Item: Hashable>: View {
    let items: [Item]
    let selection: Item
    let palette: ThemePalette
    var style: FluidSegmentStyle = .regular
    var isEqualWidth: Bool = false
    var isMonospaced: Bool = false
    var title: (Item) -> String
    var symbol: ((Item) -> String?)? = nil
    var onSelect: (Item) -> Void

    @Namespace private var lensNamespace
    @State private var hoveredItem: Item? = nil

    private var trackShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: style.outerCornerRadius, style: .continuous)
    }

    var body: some View {
        HStack(spacing: style == .prominent ? 4 : 3) {
            ForEach(items, id: \.self) { item in
                let isSelected = (selection == item)
                let isHovered = (hoveredItem == item && !isSelected)
                let iconName = symbol?(item)
                let labelText = title(item)

                Button {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.74)) {
                        onSelect(item)
                    }
                } label: {
                    HStack(spacing: 5) {
                        if let iconName {
                            Image(systemName: iconName)
                                .font(.system(size: style.fontSize, weight: isSelected ? .semibold : .medium))
                        }
                        if !labelText.isEmpty {
                            Text(labelText)
                                .font(.system(
                                    size: style.fontSize,
                                    weight: isSelected ? .semibold : .medium,
                                    design: isMonospaced ? .monospaced : .default
                                ))
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(isSelected ? palette.accent : (isHovered ? palette.ink1 : palette.ink2))
                    .scaleEffect(isSelected ? 1.0 : (isHovered ? 0.99 : 0.975))
                    .padding(.horizontal, isEqualWidth ? 6 : style.horizontalPadding)
                    .padding(.vertical, style.verticalPadding)
                    .frame(
                        maxWidth: isEqualWidth ? .infinity : nil,
                        maxHeight: style == .prominent ? .infinity : nil
                    )
                    .background {
                        if isSelected {
                            FluidRefractiveLens(
                                palette: palette,
                                cornerRadius: style.thumbCornerRadius,
                                spotlightWidth: style.spotlightWidth,
                                spotlightHeight: style.spotlightHeight,
                                spotlightEdge: .top
                            )
                            .matchedGeometryEffect(id: "fluidLensThumb", in: lensNamespace)
                        } else if isHovered {
                            RoundedRectangle(cornerRadius: style.thumbCornerRadius, style: .continuous)
                                .fill(palette.hoverFill)
                        }
                    }
                    .contentShape(RoundedRectangle(cornerRadius: style.thumbCornerRadius, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { inside in
                    withAnimation(.easeOut(duration: 0.16)) {
                        if inside {
                            hoveredItem = item
                        } else if hoveredItem == item {
                            hoveredItem = nil
                        }
                    }
                }
            }
        }
        .padding(style.trackPadding)
        .background(
            ZStack {
                trackShape.fill(palette.wellBackground)
                trackShape.strokeBorder(
                    palette.isDark ? Color.white.opacity(0.065) : Color(hex: "#0F172A").opacity(0.055),
                    lineWidth: 0.65
                )
            }
        )
        .animation(.spring(response: 0.36, dampingFraction: 0.74), value: selection)
    }
}

/// Sliding Frosted Refractive Lens + Directional Spotlight Beam surface used by
/// `FluidSegmentedControl`, `ProxiesView` group tabs, and `MainShellView` sidebar navigation.
struct FluidRefractiveLens: View {
    enum SpotlightEdge {
        case top
        case leading
    }

    let palette: ThemePalette
    var cornerRadius: CGFloat = 10
    var spotlightWidth: CGFloat = 22
    var spotlightHeight: CGFloat = 2.2
    var spotlightEdge: SpotlightEdge = .top

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            // 04 Frosted Refractive Glass Body
            shape.fill(
                LinearGradient(
                    colors: palette.isDark
                        ? [
                            Color.white.opacity(palette.mode == .oled ? 0.14 : 0.16),
                            palette.accent.opacity(0.14),
                            Color.white.opacity(0.05)
                        ]
                        : [
                            Color.white.opacity(0.97),
                            Color.white.opacity(0.86)
                        ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )

            // 08 Directional Conical Spotlight Beam wash
            if spotlightEdge == .top {
                RadialGradient(
                    stops: [
                        .init(color: palette.accent.opacity(palette.isDark ? 0.34 : 0.17), location: 0.0),
                        .init(color: palette.accent.opacity(palette.isDark ? 0.09 : 0.04), location: 0.56),
                        .init(color: .clear, location: 1.0)
                    ],
                    center: UnitPoint(x: 0.5, y: 0.0),
                    startRadius: 2,
                    endRadius: 56
                )
                .clipShape(shape)
            } else {
                RadialGradient(
                    stops: [
                        .init(color: palette.accent.opacity(palette.isDark ? 0.28 : 0.15), location: 0.0),
                        .init(color: palette.accent.opacity(palette.isDark ? 0.08 : 0.03), location: 0.52),
                        .init(color: .clear, location: 1.0)
                    ],
                    center: UnitPoint(x: 0.0, y: 0.5),
                    startRadius: 2,
                    endRadius: 110
                )
                .clipShape(shape)
            }

            // 04 Optical Diagonal Refractive Chamfer Rim
            shape.strokeBorder(
                LinearGradient(
                    stops: palette.isDark
                        ? [
                            .init(color: .white.opacity(0.42), location: 0.0),
                            .init(color: palette.accent.opacity(0.46), location: 0.30),
                            .init(color: .white.opacity(0.08), location: 0.62),
                            .init(color: palette.accent.opacity(0.28), location: 1.0)
                        ]
                        : [
                            .init(color: .white.opacity(0.98), location: 0.0),
                            .init(color: palette.accent.opacity(0.30), location: 0.34),
                            .init(color: .white.opacity(0.70), location: 0.72),
                            .init(color: palette.accent.opacity(0.22), location: 1.0)
                        ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.9
            )
        }
        // 08 Glowing Spotlight Filament Bar
        .overlay(alignment: spotlightEdge == .top ? .top : .leading) {
            if spotlightEdge == .top {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                palette.accent.opacity(0.75),
                                palette.isDark ? Color.white.opacity(0.88) : palette.accent,
                                palette.accent.opacity(0.75)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: spotlightWidth, height: spotlightHeight)
                    .shadow(color: palette.accent.opacity(palette.isDark ? 0.90 : 0.55), radius: 5, y: 1.5)
                    .padding(.top, 1.5)
            } else {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                palette.accent.opacity(0.78),
                                palette.isDark ? Color.white.opacity(0.82) : palette.accent,
                                palette.accent.opacity(0.78)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: spotlightHeight, height: spotlightWidth)
                    .shadow(color: palette.accent.opacity(palette.isDark ? 0.88 : 0.50), radius: 5, x: 1.5)
                    .padding(.leading, 2)
            }
        }
        .shadow(
            color: palette.isDark ? Color.black.opacity(0.42) : palette.accent.opacity(0.14),
            radius: palette.isDark ? 7 : 6,
            y: 2
        )
    }
}
