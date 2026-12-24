import QuanClashCoreKit
import SwiftUI

// MARK: - Apple macOS 26 Tahoe Native Liquid Glass Compatibility Layer
//
// When compiled with Xcode 26 / Swift 6.2+ and running on macOS 26 (Tahoe),
// these helpers render genuine compositor-level SwiftUI Liquid Glass
// (`.glassEffect`, `GlassEffectContainer`, `.glassEffectID`, `.buttonStyle(.glass)`).
// On macOS 14/15 (or Xcode 16 SDK builds), they gracefully degrade to native
// `.ultraThinMaterial` / `.regularMaterial` with crisp specular hairline borders.

public enum LiquidGlassVariant {
    case regular
    case clear
    case tinted(Color)
}

public struct GlassContainer<Content: View>: View {
    private let spacing: CGFloat?
    private let content: Content

    public init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

public extension View {
    @ViewBuilder
    func liquidGlass<S: InsettableShape>(
        _ variant: LiquidGlassVariant = .regular,
        in shape: S,
        interactive: Bool = false
    ) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            switch variant {
            case .regular:
                self.glassEffect(
                    interactive ? .regular.interactive() : .regular,
                    in: shape
                )
            case .clear:
                self.glassEffect(
                    interactive ? .clear.interactive() : .clear,
                    in: shape
                )
            case .tinted(let tintColor):
                self.glassEffect(
                    interactive
                        ? .regular.tint(tintColor).interactive()
                        : .regular.tint(tintColor),
                    in: shape
                )
            }
        } else {
            self.legacyGlassFallback(variant, in: shape)
        }
        #else
        self.legacyGlassFallback(variant, in: shape)
        #endif
    }

    @ViewBuilder
    func liquidGlassCard(
        cornerRadius: CGFloat = 16,
        variant: LiquidGlassVariant = .regular,
        interactive: Bool = false
    ) -> some View {
        self.liquidGlass(
            variant,
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
            interactive: interactive
        )
    }

    @ViewBuilder
    func liquidGlassCapsule(
        variant: LiquidGlassVariant = .regular,
        interactive: Bool = false
    ) -> some View {
        self.liquidGlass(variant, in: Capsule(), interactive: interactive)
    }

    @ViewBuilder
    func liquidGlassID<ID: Hashable & Sendable>(
        _ id: ID,
        in namespace: Namespace.ID
    ) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.glassEffectID(id, in: namespace)
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder
    func liquidGlassButton(prominent: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            if prominent {
                self.buttonStyle(.borderedProminent)
            } else {
                self.buttonStyle(.bordered)
            }
        }
        #else
        if prominent {
            self.buttonStyle(.borderedProminent)
        } else {
            self.buttonStyle(.bordered)
        }
        #endif
    }

    @ViewBuilder
    private func legacyGlassFallback<S: InsettableShape>(
        _ variant: LiquidGlassVariant,
        in shape: S
    ) -> some View {
        switch variant {
        case .regular:
            self
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.45),
                                Color.white.opacity(0.12),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.85
                    )
                )
        case .clear:
            self
                .background(.ultraThinMaterial.opacity(0.75), in: shape)
                .overlay(
                    shape.strokeBorder(Color.white.opacity(0.32), lineWidth: 0.75)
                )
        case .tinted(let tintColor):
            self
                .background(.ultraThinMaterial, in: shape)
                .background(tintColor.opacity(0.14), in: shape)
                .overlay(
                    shape.strokeBorder(tintColor.opacity(0.38), lineWidth: 0.85)
                )
        }
    }
}

// MARK: - Monochrome SF Symbol & Semantic Status Helpers

public enum GlassTheme {
    public static var isNativeLiquidGlassRuntime: Bool {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            return true
        }
        #endif
        return false
    }

    public static func delayColor(_ delay: Int32?) -> Color {
        guard let delay, delay > 0 else { return .secondary }
        if delay < 180 { return .green }
        if delay < 450 { return .orange }
        return .red
    }

    public static func delayText(_ delay: Int32?) -> String {
        guard let delay else { return "—" }
        if delay <= 0 { return "超时" }
        return "\(delay) ms"
    }

    public static func statusColor(_ status: CoreStatus) -> Color {
        switch status {
        case .connected: return .green
        case .connecting: return .orange
        case .error: return .red
        case .disconnected: return .secondary
        }
    }
}

/// Restrained monochrome recessed SF Symbol tile (matches native macOS settings/control aesthetics).
public struct MonochromeSymbolTile: View {
    public let systemName: String
    public var size: CGFloat = 28

    public init(_ systemName: String, size: CGFloat = 28) {
        self.systemName = systemName
        self.size = size
    }

    public var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.48, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.75)
            )
    }
}
