import AppKit
import SwiftUI

/// Pure HSB <-> RGB <-> `#RRGGBB` conversion helpers for accent color customization.
enum ColorHexCodec {
    struct HSB: Equatable {
        var hue: Double        // 0...1
        var saturation: Double // 0...1
        var brightness: Double // 0...1
    }

    static func normalizeHex(_ raw: String) -> String? {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        if cleaned.count == 3 {
            cleaned = cleaned.map { "\($0)\($0)" }.joined()
        }
        guard cleaned.count == 6,
              cleaned.allSatisfy({ $0.isHexDigit }) else {
            return nil
        }
        return "#" + cleaned.uppercased()
    }

    static func rgb(fromHex hex: String) -> (r: Double, g: Double, b: Double)? {
        guard let norm = normalizeHex(hex) else { return nil }
        let digits = String(norm.dropFirst())
        guard let value = UInt64(digits, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return (r, g, b)
    }

    static func hex(r: Double, g: Double, b: Double) -> String {
        let ri = max(0, min(255, Int((r * 255.0).rounded())))
        let gi = max(0, min(255, Int((g * 255.0).rounded())))
        let bi = max(0, min(255, Int((b * 255.0).rounded())))
        return String(format: "#%02X%02X%02X", ri, gi, bi)
    }

    static func hsb(fromHex hex: String) -> HSB? {
        guard let (r, g, b) = rgb(fromHex: hex) else { return nil }
        let maxC = max(r, g, b)
        let minC = min(r, g, b)
        let delta = maxC - minC

        let brightness = maxC
        let saturation = maxC == 0 ? 0 : (delta / maxC)
        var hue: Double = 0
        if delta > 0 {
            if maxC == r {
                hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6.0)
            } else if maxC == g {
                hue = ((b - r) / delta) + 2.0
            } else {
                hue = ((r - g) / delta) + 4.0
            }
            hue /= 6.0
            if hue < 0 { hue += 1.0 }
        }
        return HSB(hue: hue, saturation: saturation, brightness: brightness)
    }

    static func hex(from hsb: HSB) -> String {
        let h = ((hsb.hue.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
        let s = max(0, min(1, hsb.saturation))
        let v = max(0, min(1, hsb.brightness))

        let c = v * s
        let x = c * (1.0 - abs((h * 6.0).truncatingRemainder(dividingBy: 2.0) - 1.0))
        let m = v - c

        let (r1, g1, b1): (Double, Double, Double)
        switch h * 6.0 {
        case 0..<1: (r1, g1, b1) = (c, x, 0)
        case 1..<2: (r1, g1, b1) = (x, c, 0)
        case 2..<3: (r1, g1, b1) = (0, c, x)
        case 3..<4: (r1, g1, b1) = (0, x, c)
        case 4..<5: (r1, g1, b1) = (x, 0, c)
        default:    (r1, g1, b1) = (c, 0, x)
        }
        return hex(r: r1 + m, g: g1 + m, b: b1 + m)
    }

    static func hex(from nsColor: NSColor) -> String? {
        guard let srgb = nsColor.usingColorSpace(.sRGB) else { return nil }
        return hex(r: Double(srgb.redComponent), g: Double(srgb.greenComponent), b: Double(srgb.blueComponent))
    }
}

/// Sculpted chromatic glass trigger orb + floating HSB/Hex/Eyedropper accent picker popover.
struct AccentColorPickerButton: View {
    let palette: ThemePalette
    let currentHex: String
    let isCustomActive: Bool
    var onSelectHex: (String) -> Void
    var onResetDefault: () -> Void

    @State private var isPresented: Bool = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            ZStack {
                if isCustomActive {
                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: .white.opacity(0.80), location: 0.0),
                                    .init(color: Color(hex: currentHex), location: 0.50),
                                    .init(color: Color.black.opacity(0.32), location: 1.0)
                                ],
                                center: UnitPoint(x: 0.32, y: 0.28),
                                startRadius: 1,
                                endRadius: 20
                            )
                        )
                        .frame(width: 32, height: 32)
                        .shadow(color: Color(hex: currentHex).opacity(0.55), radius: 8, y: 5)
                } else {
                    Circle()
                        .fill(
                            AngularGradient(
                                colors: [
                                    Color(hex: "#FF5F6D"),
                                    Color(hex: "#FFC371"),
                                    Color(hex: "#34D399"),
                                    Color(hex: "#38BDF8"),
                                    Color(hex: "#6366F1"),
                                    Color(hex: "#EC4899"),
                                    Color(hex: "#FF5F6D")
                                ],
                                center: .center
                            )
                        )
                        .overlay(
                            RadialGradient(
                                colors: [.white.opacity(0.55), .clear, Color.black.opacity(0.22)],
                                center: UnitPoint(x: 0.32, y: 0.28),
                                startRadius: 1,
                                endRadius: 19
                            )
                            .clipShape(Circle())
                        )
                        .frame(width: 32, height: 32)
                        .shadow(color: palette.accent.opacity(0.32), radius: 7, y: 4)
                }

                // Specular glass catchlight
                Ellipse()
                    .fill(LinearGradient(colors: [.white.opacity(0.86), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 11, height: 6)
                    .rotationEffect(.degrees(-24))
                    .offset(x: -5, y: -8)

                if !isCustomActive {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                }

                if isCustomActive {
                    Circle()
                        .strokeBorder(
                            AngularGradient(
                                colors: [
                                    Color(hex: "#FF5F6D"),
                                    Color(hex: "#F59E0B"),
                                    Color(hex: "#10B981"),
                                    Color(hex: "#0EA5E9"),
                                    Color(hex: "#8B5CF6"),
                                    Color(hex: "#EC4899"),
                                    Color(hex: "#FF5F6D")
                                ],
                                center: .center
                            ),
                            lineWidth: 2
                        )
                        .frame(width: 40, height: 40)
                }
            }
            .frame(width: 40, height: 40)
        }
        .buttonStyle(.plain)
        .help("自定义颜色")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            SpatialColorPickerPopover(
                palette: palette,
                initialHex: currentHex,
                isCustomActive: isCustomActive,
                onChangeHex: onSelectHex,
                onReset: {
                    onResetDefault()
                    isPresented = false
                }
            )
        }
    }
}

private struct SpatialColorPickerPopover: View {
    let palette: ThemePalette
    let initialHex: String
    let isCustomActive: Bool
    var onChangeHex: (String) -> Void
    var onReset: () -> Void

    @State private var hsb: ColorHexCodec.HSB
    @State private var hexInput: String
    @State private var hexInvalid: Bool = false

    private let curatedSwatches: [(name: String, hex: String)] = [
        ("紫罗兰", "#5856D6"),
        ("晴空蓝", "#007AFF"),
        ("冰川青", "#06B6D4"),
        ("青瓷绿", "#14B8A6"),
        ("翡翠绿", "#10B981"),
        ("琥珀金", "#F59E0B"),
        ("珊瑚红", "#F43F5E"),
        ("樱花粉", "#EC4899"),
    ]

    init(
        palette: ThemePalette,
        initialHex: String,
        isCustomActive: Bool,
        onChangeHex: @escaping (String) -> Void,
        onReset: @escaping () -> Void
    ) {
        self.palette = palette
        self.initialHex = initialHex
        self.isCustomActive = isCustomActive
        self.onChangeHex = onChangeHex
        self.onReset = onReset
        let parsed = ColorHexCodec.hsb(fromHex: initialHex)
            ?? ColorHexCodec.HSB(hue: 0.69, saturation: 0.60, brightness: 0.91)
        _hsb = State(initialValue: parsed)
        _hexInput = State(initialValue: ColorHexCodec.normalizeHex(initialHex) ?? "#6C5CE7")
    }

    private var activeHex: String {
        ColorHexCodec.hex(from: hsb)
    }

    private var activeColor: Color {
        Color(hex: activeHex)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header: Preview + Hex + Native Eyedropper
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: .white.opacity(0.75), location: 0.0),
                                    .init(color: activeColor, location: 0.52),
                                    .init(color: Color.black.opacity(0.28), location: 1.0)
                                ],
                                center: UnitPoint(x: 0.30, y: 0.28),
                                startRadius: 1,
                                endRadius: 15
                            )
                        )
                        .frame(width: 26, height: 26)
                        .shadow(color: activeColor.opacity(0.45), radius: 6, y: 3)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("自定义强调色")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.ink1)
                    Text(activeHex)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(palette.ink3)
                }

                Spacer()

                // Native macOS screen color eyedropper
                Button {
                    pickColorFromScreen()
                } label: {
                    Image(systemName: "eyedropper")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(palette.ink1)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.wellBackground)
                        )
                }
                .buttonStyle(.plain)
                .help("从屏幕吸取颜色")

                if isCustomActive {
                    Button {
                        onReset()
                    } label: {
                        Text("重置")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(palette.ink2)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(palette.wellBackground)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            // 2D Saturation x Brightness Interactive Canvas
            GeometryReader { geo in
                let w = max(geo.size.width, 1)
                let h = max(geo.size.height, 1)
                let thumbX = CGFloat(hsb.saturation) * w
                let thumbY = CGFloat(1.0 - hsb.brightness) * h

                ZStack {
                    Color(hue: hsb.hue, saturation: 1.0, brightness: 1.0)
                    LinearGradient(
                        colors: [.white, .white.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    LinearGradient(
                        colors: [.clear, .black],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    Circle()
                        .fill(activeColor)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
                        .shadow(color: .black.opacity(0.38), radius: 4, y: 2)
                        .position(x: thumbX, y: thumbY)
                }
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(palette.cardBorder, lineWidth: 0.8)
                )
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let s = max(0, min(1, Double(value.location.x / w)))
                            let b = max(0, min(1, Double(1.0 - value.location.y / h)))
                            updateHSB(ColorHexCodec.HSB(hue: hsb.hue, saturation: s, brightness: b))
                        }
                )
            }
            .frame(height: 146)

            // Continuous Rainbow Hue Spectrum Slider
            GeometryReader { geo in
                let w = max(geo.size.width, 1)
                let thumbX = max(8, min(w - 8, CGFloat(hsb.hue) * w))

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(hue: 0.0, saturation: 1, brightness: 1),
                                    Color(hue: 1.0 / 6.0, saturation: 1, brightness: 1),
                                    Color(hue: 2.0 / 6.0, saturation: 1, brightness: 1),
                                    Color(hue: 3.0 / 6.0, saturation: 1, brightness: 1),
                                    Color(hue: 4.0 / 6.0, saturation: 1, brightness: 1),
                                    Color(hue: 5.0 / 6.0, saturation: 1, brightness: 1),
                                    Color(hue: 1.0, saturation: 1, brightness: 1),
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 12)
                        .overlay(Capsule().strokeBorder(.black.opacity(0.10), lineWidth: 0.5))

                    Circle()
                        .fill(Color(hue: hsb.hue, saturation: 1, brightness: 1))
                        .frame(width: 18, height: 18)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
                        .shadow(color: .black.opacity(0.28), radius: 3, y: 1.5)
                        .position(x: thumbX, y: geo.size.height / 2)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let hue = max(0, min(0.999, Double(value.location.x / w)))
                            updateHSB(ColorHexCodec.HSB(hue: hue, saturation: hsb.saturation, brightness: hsb.brightness))
                        }
                )
            }
            .frame(height: 20)

            // 8 Curated Swatches
            HStack(spacing: 8) {
                ForEach(curatedSwatches, id: \.hex) { swatch in
                    let isSel = activeHex.caseInsensitiveCompare(swatch.hex) == .orderedSame
                    Button {
                        applyHexString(swatch.hex)
                    } label: {
                        Circle()
                            .fill(Color(hex: swatch.hex))
                            .frame(width: 22, height: 22)
                            .overlay(
                                Circle()
                                    .strokeBorder(isSel ? Color.white : Color.white.opacity(0.35), lineWidth: isSel ? 2 : 0.8)
                            )
                            .shadow(color: Color(hex: swatch.hex).opacity(0.35), radius: 4, y: 2)
                    }
                    .buttonStyle(.plain)
                    .help(swatch.name)
                }
            }
            .frame(maxWidth: .infinity)

            // Direct Hex Input
            HStack(spacing: 8) {
                Text("HEX")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.ink3)

                TextField("#6C5CE7", text: $hexInput)
                    .font(.system(size: 12.5, design: .monospaced))
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(palette.wellBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(hexInvalid ? palette.red.opacity(0.7) : palette.cardBorder, lineWidth: 0.7)
                            )
                    )
                    .onSubmit {
                        commitHexInput()
                    }
                    .onChange(of: hexInput) { _, newValue in
                        if let norm = ColorHexCodec.normalizeHex(newValue),
                           let parsed = ColorHexCodec.hsb(fromHex: norm) {
                            hexInvalid = false
                            if norm != activeHex {
                                hsb = parsed
                                onChangeHex(norm)
                            }
                        }
                    }

                Button("应用") {
                    commitHexInput()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(activeColor))
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 276)
        .preferredColorScheme(palette.mode.preferredColorScheme)
    }

    private func updateHSB(_ next: ColorHexCodec.HSB) {
        hsb = next
        let hex = ColorHexCodec.hex(from: next)
        hexInput = hex
        hexInvalid = false
        onChangeHex(hex)
    }

    private func applyHexString(_ raw: String) {
        guard let norm = ColorHexCodec.normalizeHex(raw),
              let parsed = ColorHexCodec.hsb(fromHex: norm) else {
            return
        }
        hsb = parsed
        hexInput = norm
        hexInvalid = false
        onChangeHex(norm)
    }

    private func commitHexInput() {
        if let norm = ColorHexCodec.normalizeHex(hexInput),
           let parsed = ColorHexCodec.hsb(fromHex: norm) {
            hsb = parsed
            hexInput = norm
            hexInvalid = false
            onChangeHex(norm)
        } else {
            hexInvalid = true
        }
    }

    private func pickColorFromScreen() {
        let sampler = NSColorSampler()
        sampler.show { selected in
            guard let selected, let hex = ColorHexCodec.hex(from: selected) else { return }
            DispatchQueue.main.async {
                applyHexString(hex)
            }
        }
    }
}
