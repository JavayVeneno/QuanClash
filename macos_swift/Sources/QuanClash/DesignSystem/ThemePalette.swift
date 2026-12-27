import SwiftUI

struct ThemePalette {
    let mode: AppThemeMode
    let accent: Color
    var accentHex: String = AccentPreset.indigo.rawValue
    var spatialDepth: Bool = true

    var isDark: Bool { mode.isDark }

    /// Harmonious hue-shifted companion color derived from the active accent (for charts & multi-card stacks).
    var secondaryAccent: Color {
        Color(hex: DynamicBrandIconRenderer.shiftedAccentHex(from: accentHex, hueShift: 0.105, saturationScale: 0.92, brightnessScale: 1.02))
    }

    // Canvas & Chrome
    var canvasBase: Color {
        switch mode {
        case .light: return Color(hex: "#F4F5FA")
        case .dark: return Color(hex: "#0D0E14")
        case .oled: return Color.black
        }
    }

    var ambientBaseColors: [Color] {
        switch mode {
        case .light:
            return [Color(hex: "#F2F4FB"), Color(hex: "#F9FAFE"), Color(hex: "#EFF2FA")]
        case .dark:
            return [Color(hex: "#0E1019"), Color(hex: "#141827"), Color(hex: "#0B0D14")]
        case .oled:
            return [Color.black, Color(hex: "#06080E"), Color.black]
        }
    }

    var sidebarTint: Color {
        switch mode {
        case .light: return Color.white.opacity(0.80)
        case .dark: return Color(hex: "#14161F").opacity(0.82)
        case .oled: return Color(hex: "#07080B").opacity(0.94)
        }
    }

    var topbarBackground: Color {
        switch mode {
        case .light: return Color(hex: "#F8F9FD").opacity(0.76)
        case .dark: return Color(hex: "#11131B").opacity(0.78)
        case .oled: return Color(hex: "#06070A").opacity(0.90)
        }
    }

    // Surfaces
    var cardGradient: LinearGradient {
        switch mode {
        case .light:
            return LinearGradient(colors: [Color.white, Color(hex: "#FEFEFF")], startPoint: .top, endPoint: .bottom)
        case .dark:
            return LinearGradient(colors: [Color(hex: "#191C26"), Color(hex: "#151720")], startPoint: .top, endPoint: .bottom)
        case .oled:
            return LinearGradient(colors: [Color(hex: "#12141B"), Color(hex: "#0F1117")], startPoint: .top, endPoint: .bottom)
        }
    }

    var cardBorder: Color {
        switch mode {
        case .light: return Color(hex: "#0F172A").opacity(0.065)
        case .dark: return Color.white.opacity(0.08)
        case .oled: return Color.white.opacity(0.10)
        }
    }

    var cardTopCatchlight: Color {
        switch mode {
        case .light: return Color.white
        case .dark: return Color.white.opacity(0.12)
        case .oled: return Color.white.opacity(0.08)
        }
    }

    var cardShadow: Color {
        switch mode {
        case .light: return Color(hex: "#202444").opacity(0.065)
        case .dark: return Color.black.opacity(0.45)
        case .oled: return Color.black.opacity(0.75)
        }
    }

    var wellBackground: Color {
        switch mode {
        case .light: return Color(hex: "#0F172A").opacity(0.045)
        case .dark: return Color.black.opacity(0.32)
        case .oled: return Color(hex: "#07080B")
        }
    }

    var thumbBackground: Color {
        switch mode {
        case .light: return Color.white
        case .dark: return Color(hex: "#262938")
        case .oled: return Color(hex: "#20232F")
        }
    }

    var pillBackground: Color {
        switch mode {
        case .light: return Color.white.opacity(0.88)
        case .dark: return Color(hex: "#1E212E").opacity(0.90)
        case .oled: return Color(hex: "#14161F").opacity(0.94)
        }
    }

    var hairline: Color {
        switch mode {
        case .light: return Color(hex: "#0F172A").opacity(0.07)
        case .dark: return Color.white.opacity(0.08)
        case .oled: return Color.white.opacity(0.09)
        }
    }

    var hoverFill: Color {
        switch mode {
        case .light: return Color(hex: "#0F172A").opacity(0.042)
        case .dark, .oled: return Color.white.opacity(0.06)
        }
    }

    // Typography Inks (High Contrast Guaranteed)
    var ink1: Color {
        isDark ? Color(hex: "#F4F5F8") : Color(hex: "#111318")
    }

    var ink2: Color {
        isDark ? Color(hex: "#9BA2B0") : Color(hex: "#525968")
    }

    var ink3: Color {
        isDark ? Color(hex: "#6B7282") : Color(hex: "#848C9C")
    }

    // Semantic Accents
    let blue = Color(hex: "#007AFF")
    let green = Color(hex: "#34C759")
    let orange = Color(hex: "#FF9500")
    let red = Color(hex: "#FF5A5F")
    let sky = Color(hex: "#0EA5E9")
}
