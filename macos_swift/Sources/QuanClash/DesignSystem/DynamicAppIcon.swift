import AppKit
import CoreGraphics
import Foundation
import SwiftUI

/// Renders QuanClash's brand cloud icon dynamically tinted to the active accent color,
/// powering both in-app icons (`QuanClashBrandIcon`) and the real macOS Dock / Cmd+Tab icon.
enum DynamicBrandIconRenderer {
    enum ShapeStyle: String {
        case circle
        case macOSSquircle
    }

    private struct CacheKey: Hashable {
        let hex: String
        let pixelSize: Int
        let style: ShapeStyle
    }

    private static let cacheLock = NSLock()
    private static var renderCache: [CacheKey: NSImage] = [:]
    private static var dockDebounceWorkItem: DispatchWorkItem?
    private static var bundleIconDebounceWorkItem: DispatchWorkItem?
    private static var lastSyncedBundleHex: String?

    /// Cached pure-white anti-aliased cloud silhouette extracted once from `icon.png`.
    private static let extractedCloudMask: CGImage? = {
        guard let sourceNSImage = QuanClashBrandImage.image() else { return nil }
        return extractCloudSilhouette(from: sourceNSImage)
    }()

    /// Generates (or retrieves from bounded small-icon cache) a crisp high-DPI `NSImage`.
    /// Large 512px Dock/Bundle icons are rendered on demand and never pinned in RAM.
    static func renderIcon(
        accentHex: String,
        pixelSize: Int = 512,
        style: ShapeStyle = .circle
    ) -> NSImage {
        let normHex = ColorHexCodec.normalizeHex(accentHex) ?? AccentPreset.indigo.rawValue
        let clampedPixels = max(32, min(1024, pixelSize))
        let shouldCache = (style == .circle && clampedPixels <= 160)
        let key = CacheKey(hex: normHex, pixelSize: clampedPixels, style: style)

        if shouldCache {
            cacheLock.lock()
            if let cached = renderCache[key] {
                cacheLock.unlock()
                return cached
            }
            cacheLock.unlock()
        }

        let rendered = drawIcon(accentHex: normHex, pixelSize: clampedPixels, style: style)

        if shouldCache {
            cacheLock.lock()
            if renderCache.count >= 8 {
                renderCache.removeAll(keepingCapacity: true)
            }
            renderCache[key] = rendered
            cacheLock.unlock()
        }
        return rendered
    }

    /// Updates the live macOS Dock icon, Cmd+Tab switcher icon, AND the `.app` bundle icon
    /// displayed in `/Applications`, Finder, Launchpad, and Spotlight.
    /// Set `immediate: false` during high-frequency color-wheel dragging to debounce gently.
    @MainActor
    static func syncDockIcon(accentHex: String, immediate: Bool = false) {
        guard NSApp != nil else { return }
        let normHex = ColorHexCodec.normalizeHex(accentHex) ?? AccentPreset.indigo.rawValue
        dockDebounceWorkItem?.cancel()

        let applyDockBlock = {
            guard NSApp != nil else { return }
            let dockImage = renderIcon(accentHex: normHex, pixelSize: 512, style: .macOSSquircle)
            NSApplication.shared.applicationIconImage = dockImage
        }

        if immediate {
            applyDockBlock()
        } else {
            let item = DispatchWorkItem(block: applyDockBlock)
            dockDebounceWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.035, execute: item)
        }

        syncAppBundleIcon(accentHex: normHex, bundleURL: Bundle.main.bundleURL, immediate: immediate)
    }

    /// Syncs the dynamic icon onto the `.app` bundle on disk via `NSWorkspace.shared.setIcon`
    /// so `/Applications`, Finder, and Launchpad reflect the user's chosen accent color.
    @MainActor
    static func syncAppBundleIcon(accentHex: String, bundleURL: URL = Bundle.main.bundleURL, immediate: Bool = false) {
        guard bundleURL.pathExtension.lowercased() == "app" else { return }
        guard FileManager.default.isWritableFile(atPath: bundleURL.path) else { return }

        let normHex = ColorHexCodec.normalizeHex(accentHex) ?? AccentPreset.indigo.rawValue
        let customIconFile = bundleURL.appendingPathComponent("Icon\r").path
        if lastSyncedBundleHex == normHex, FileManager.default.fileExists(atPath: customIconFile) {
            return
        }

        bundleIconDebounceWorkItem?.cancel()
        let work = DispatchWorkItem {
            if applyCustomIcon(accentHex: normHex, toBundleURL: bundleURL) {
                lastSyncedBundleHex = normHex
            }
        }
        bundleIconDebounceWorkItem = work
        if immediate {
            DispatchQueue.main.async(execute: work)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.42, execute: work)
        }
    }

    /// Applies the rendered macOS Squircle icon directly to an `.app` bundle directory
    /// and notifies Finder / IconServices to invalidate any cached icon preview.
    @discardableResult
    static func applyCustomIcon(accentHex: String, toBundleURL bundleURL: URL) -> Bool {
        guard bundleURL.pathExtension.lowercased() == "app",
              FileManager.default.isWritableFile(atPath: bundleURL.path) else {
            return false
        }
        let normHex = ColorHexCodec.normalizeHex(accentHex) ?? AccentPreset.indigo.rawValue
        let iconImage = renderIcon(accentHex: normHex, pixelSize: 512, style: .macOSSquircle)
        let ok = NSWorkspace.shared.setIcon(iconImage, forFile: bundleURL.path, options: [])
        if ok {
            try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: bundleURL.path)
            NSWorkspace.shared.noteFileSystemChanged(bundleURL.path)
        }
        return ok
    }

    /// Returns a harmonious companion accent hex shifted subtly along the color wheel.
    static func shiftedAccentHex(from baseHex: String, hueShift: Double, saturationScale: Double = 0.96, brightnessScale: Double = 1.0) -> String {
        guard var hsb = ColorHexCodec.hsb(fromHex: baseHex) else { return baseHex }
        hsb.hue = (hsb.hue + hueShift).truncatingRemainder(dividingBy: 1.0)
        if hsb.hue < 0 { hsb.hue += 1.0 }
        hsb.saturation = max(0.08, min(1.0, hsb.saturation * saturationScale))
        hsb.brightness = max(0.20, min(0.98, hsb.brightness * brightnessScale))
        return ColorHexCodec.hex(from: hsb)
    }

    // MARK: - Sub-Pixel Accurate Cloud Extraction from Bundled `icon.png`

    private static func extractCloudSilhouette(from image: NSImage) -> CGImage? {
        // Extract a compact 384x384 single-channel alpha-only mask (~144 KB vs 1.2 MB RGBA)
        // so the cloud remains razor-sharp up to 512px Dock icons at a fraction of the RAM cost.
        let side = 384
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        var pixels = [UInt8](repeating: 0, count: side * side * 4)

        let rendered: Bool = pixels.withUnsafeMutableBytes { rawBuf in
            guard let ptr = rawBuf.baseAddress,
                  let ctx = CGContext(
                      data: ptr,
                      width: side,
                      height: side,
                      bitsPerComponent: 8,
                      bytesPerRow: side * 4,
                      space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else {
                return false
            }
            ctx.interpolationQuality = .high
            ctx.clear(CGRect(x: 0, y: 0, width: side, height: side))

            var rect = CGRect(x: 0, y: 0, width: side, height: side)
            if let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) {
                ctx.draw(cg, in: rect)
                return true
            }
            return false
        }
        guard rendered else { return nil }

        var alphaPixels = [UInt8](repeating: 0, count: side * side)
        let fSide = Double(side)
        let discRadius = 0.458

        for y in 0..<side {
            let ny = (Double(y) + 0.5) / fSide
            for x in 0..<side {
                let nx = (Double(x) + 0.5) / fSide
                let normDist = hypot(nx - 0.5, ny - 0.5) / discRadius
                guard normDist < 0.84 else { continue }

                let idx = (y * side + x) * 4
                let aByte = pixels[idx + 3]
                guard aByte > 16 else { continue }

                let alpha = Double(aByte) / 255.0
                let r = min(1.0, (Double(pixels[idx]) / 255.0) / alpha)
                let g = min(1.0, (Double(pixels[idx + 1]) / 255.0) / alpha)
                let b = min(1.0, (Double(pixels[idx + 2]) / 255.0) / alpha)
                let minChannel = min(r, min(g, b))

                let cloudAlpha = max(0.0, min(1.0, (minChannel - 0.105) / 0.845)) * alpha
                if cloudAlpha > 0.004 {
                    alphaPixels[y * side + x] = UInt8(max(0, min(255, Int((cloudAlpha * 255.0).rounded()))))
                }
            }
        }

        return alphaPixels.withUnsafeMutableBytes { rawBuf in
            guard let ptr = rawBuf.baseAddress,
                  let ctx = CGContext(
                      data: ptr,
                      width: side,
                      height: side,
                      bitsPerComponent: 8,
                      bytesPerRow: side,
                      space: CGColorSpaceCreateDeviceGray(),
                      bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
                  ) else {
                return nil
            }
            return ctx.makeImage()
        }
    }

    // MARK: - Sculpted Accent Disc & macOS Squircle Renderer

    private static func drawIcon(accentHex: String, pixelSize: Int, style: ShapeStyle) -> NSImage {
        let size = CGFloat(pixelSize)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: nil,
            width: pixelSize,
            height: pixelSize,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return QuanClashBrandImage.image() ?? NSImage(size: NSSize(width: size, height: size))
        }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        // Derive sculpted 3-stop palette from chosen accent hex
        let baseHSB = ColorHexCodec.hsb(fromHex: accentHex) ?? ColorHexCodec.HSB(hue: 0.67, saturation: 0.60, brightness: 0.90)
        let baseRGB = ColorHexCodec.rgb(fromHex: accentHex) ?? (0.37, 0.36, 0.90)
        let luminance = 0.299 * baseRGB.r + 0.587 * baseRGB.g + 0.114 * baseRGB.b

        // Keep ultra-pale custom colors rich enough so the pure-white cloud stays crisp
        let effectiveBrightness: Double = luminance > 0.80 ? max(0.62, baseHSB.brightness * 0.78) : baseHSB.brightness
        let effectiveSaturation: Double = luminance > 0.80 ? max(baseHSB.saturation, 0.32) : baseHSB.saturation

        let topHSB = ColorHexCodec.HSB(
            hue: wrapHue(baseHSB.hue - 0.028),
            saturation: max(0.06, effectiveSaturation * 0.86),
            brightness: min(1.0, max(effectiveBrightness * 1.18, effectiveBrightness + 0.13))
        )
        let midHSB = ColorHexCodec.HSB(
            hue: baseHSB.hue,
            saturation: effectiveSaturation,
            brightness: effectiveBrightness
        )
        let bottomHSB = ColorHexCodec.HSB(
            hue: wrapHue(baseHSB.hue + 0.032),
            saturation: min(1.0, effectiveSaturation * 1.12),
            brightness: max(0.18, effectiveBrightness * 0.66)
        )

        let topColor = cgColor(from: topHSB, colorSpace: colorSpace)
        let midColor = cgColor(from: midHSB, colorSpace: colorSpace)
        let bottomColor = cgColor(from: bottomHSB, colorSpace: colorSpace)

        // Determine shape bounds & clip path
        let bodyRect: CGRect
        let clipPath: CGPath
        switch style {
        case .circle:
            let inset = size * 0.02
            bodyRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
            clipPath = CGPath(ellipseIn: bodyRect, transform: nil)

        case .macOSSquircle:
            // Apple macOS HIG optical icon grid (~82.4% body centered with breathing shadow room)
            let inset = size * 0.088
            bodyRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
            let cornerRadius = bodyRect.width * 0.2237
            clipPath = CGPath(roundedRect: bodyRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        }

        // 1. Subtle Dock elevation shadow for macOSSquircle
        if style == .macOSSquircle {
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -size * 0.022),
                blur: size * 0.042,
                color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.30])
            )
            ctx.addPath(clipPath)
            ctx.setFillColor(midColor)
            ctx.fillPath()
            ctx.restoreGState()
        }

        // 2. Clipped sculpted multi-layer background fill
        ctx.saveGState()
        ctx.addPath(clipPath)
        ctx.clip()

        if let bgGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [topColor, midColor, bottomColor] as CFArray,
            locations: [0.0, 0.48, 1.0]
        ) {
            ctx.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: bodyRect.minX + bodyRect.width * 0.14, y: bodyRect.maxY),
                end: CGPoint(x: bodyRect.maxX - bodyRect.width * 0.12, y: bodyRect.minY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        // 3. Top-left optical specular bloom
        let bloomCenter = CGPoint(x: bodyRect.minX + bodyRect.width * 0.28, y: bodyRect.maxY - bodyRect.height * 0.24)
        if let bloomGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.28])!,
                CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.0])!
            ] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawRadialGradient(
                bloomGrad,
                startCenter: bloomCenter,
                startRadius: 0,
                endCenter: bloomCenter,
                endRadius: bodyRect.width * 0.62,
                options: []
            )
        }

        // 4. Iconic QuanClash top-right warm/luminous crescent rim glint
        let isWarmAccent = (baseHSB.hue < 0.16 || baseHSB.hue > 0.88) && baseHSB.saturation > 0.30
        let glintColor: [CGFloat] = isWarmAccent
            ? [1.0, 0.96, 0.86, 0.56] // Champagne ice highlight on warm backgrounds
            : [1.0, 0.78, 0.36, 0.62] // Classic warm amber sunlight glint on cool backgrounds
        let glintCenter = CGPoint(x: bodyRect.maxX - bodyRect.width * 0.08, y: bodyRect.maxY - bodyRect.height * 0.08)
        if let glintGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                CGColor(colorSpace: colorSpace, components: glintColor)!,
                CGColor(colorSpace: colorSpace, components: [glintColor[0], glintColor[1], glintColor[2], 0.0])!
            ] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawRadialGradient(
                glintGrad,
                startCenter: glintCenter,
                startRadius: 0,
                endCenter: glintCenter,
                endRadius: bodyRect.width * 0.42,
                options: []
            )
        }

        // 5. Pure-white QuanClash cloud silhouette with soft depth lift shadow
        let cloudDrawRect: CGRect = {
            let expand = style == .macOSSquircle ? bodyRect.width * 0.075 : bodyRect.width * 0.085
            return bodyRect.insetBy(dx: -expand, dy: -expand).offsetBy(dx: 0, dy: -bodyRect.height * 0.01)
        }()

        if let cloudMask = extractedCloudMask {
            ctx.saveGState()
            let shadowOpacity: CGFloat = luminance > 0.74 ? 0.28 : 0.22
            ctx.setShadow(
                offset: CGSize(width: 0, height: -bodyRect.height * 0.025),
                blur: bodyRect.width * 0.048,
                color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, shadowOpacity])
            )
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            ctx.clip(to: cloudDrawRect, mask: cloudMask)
            ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 1])!)
            ctx.fill(cloudDrawRect)
            ctx.endTransparencyLayer()
            ctx.restoreGState()
        } else {
            // Vector cloud fallback if icon.png is absent
            drawFallbackCloud(in: bodyRect, ctx: ctx, colorSpace: colorSpace)
        }

        // 6. Crisp top-edge glass bevel rim inside clip
        let rimWidth = max(1.0, bodyRect.width * 0.012)
        ctx.addPath(clipPath)
        ctx.setLineWidth(rimWidth)
        ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.28])!)
        ctx.strokePath()

        ctx.restoreGState()

        guard let outCG = ctx.makeImage() else {
            return QuanClashBrandImage.image() ?? NSImage(size: NSSize(width: size, height: size))
        }
        let pointSize = style == .macOSSquircle ? 512.0 : Double(pixelSize) / 2.0
        return NSImage(cgImage: outCG, size: NSSize(width: pointSize, height: pointSize))
    }

    private static func drawFallbackCloud(in rect: CGRect, ctx: CGContext, colorSpace: CGColorSpace) {
        ctx.saveGState()
        ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 1])!)
        let cx = rect.midX
        let cy = rect.midY
        let w = rect.width * 0.56
        let h = rect.height * 0.34
        let base = CGRect(x: cx - w * 0.5, y: cy - h * 0.45, width: w, height: h * 0.65)
        ctx.addPath(CGPath(roundedRect: base, cornerWidth: h * 0.32, cornerHeight: h * 0.32, transform: nil))
        ctx.addEllipse(in: CGRect(x: cx - w * 0.30, y: cy - h * 0.12, width: w * 0.48, height: w * 0.48))
        ctx.fillPath()
        ctx.restoreGState()
    }

    private static func wrapHue(_ h: Double) -> Double {
        var x = h.truncatingRemainder(dividingBy: 1.0)
        if x < 0 { x += 1.0 }
        return x
    }

    private static func cgColor(from hsb: ColorHexCodec.HSB, colorSpace: CGColorSpace) -> CGColor {
        let hex = ColorHexCodec.hex(from: hsb)
        let rgb = ColorHexCodec.rgb(fromHex: hex) ?? (0.37, 0.36, 0.90)
        return CGColor(colorSpace: colorSpace, components: [CGFloat(rgb.r), CGFloat(rgb.g), CGFloat(rgb.b), 1.0])!
    }
}

/// Renders an ultra-compact two-line stacked macOS menu bar template `NSImage`
/// (cloud emblem + stacked upload/download speeds) that halves horizontal menu bar footprint
/// and adapts automatically to Light/Dark menu bar vibrancy.
enum MenuBarStatusImageRenderer {
    static func renderStatusImage(
        isRunning: Bool,
        uploadText: String,
        downloadText: String
    ) -> NSImage {
        let barHeight: CGFloat = 22.0

        if !isRunning {
            let totalWidth: CGFloat = 44.0
            let image = NSImage(size: NSSize(width: totalWidth, height: barHeight), flipped: true) { _ in
                drawCloudSymbol(filled: false, in: CGRect(x: 1, y: 4.5, width: 15, height: 13))
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 10.5, weight: .medium),
                    .foregroundColor: NSColor.black
                ]
                NSAttributedString(string: "待机", attributes: attrs)
                    .draw(in: CGRect(x: 19, y: 4.5, width: 24, height: 14))
                return true
            }
            image.isTemplate = true
            return image
        }

        let speedFont = NSFont.monospacedDigitSystemFont(ofSize: 8.8, weight: .semibold)
        let arrowFont = NSFont.systemFont(ofSize: 7.4, weight: .bold)

        let rightAlign = NSMutableParagraphStyle()
        rightAlign.alignment = .right
        rightAlign.lineBreakMode = .byClipping

        let speedAttrs: [NSAttributedString.Key: Any] = [
            .font: speedFont,
            .foregroundColor: NSColor.black,
            .paragraphStyle: rightAlign
        ]
        let arrowAttrs: [NSAttributedString.Key: Any] = [
            .font: arrowFont,
            .foregroundColor: NSColor.black.withAlphaComponent(0.82)
        ]

        let topWidth = ceil((uploadText as NSString).size(withAttributes: speedAttrs).width)
        let botWidth = ceil((downloadText as NSString).size(withAttributes: speedAttrs).width)
        let textColWidth = max(36.0, max(topWidth, botWidth) + 1.0)
        let cloudWidth: CGFloat = 15.0
        let arrowX: CGFloat = cloudWidth + 2.5
        let textX: CGFloat = arrowX + 5.5
        let totalWidth = ceil(textX + textColWidth + 1.0)

        let image = NSImage(size: NSSize(width: totalWidth, height: barHeight), flipped: true) { _ in
            drawCloudSymbol(filled: true, in: CGRect(x: 1.0, y: 4.5, width: 14.5, height: 13.0))

            // Top stacked row: Upload
            NSAttributedString(string: "↑", attributes: arrowAttrs)
                .draw(in: CGRect(x: arrowX, y: 2.0, width: 7, height: 9.5))
            NSAttributedString(string: uploadText, attributes: speedAttrs)
                .draw(in: CGRect(x: textX, y: 1.2, width: textColWidth, height: 10.5))

            // Bottom stacked row: Download
            NSAttributedString(string: "↓", attributes: arrowAttrs)
                .draw(in: CGRect(x: arrowX, y: 11.4, width: 7, height: 9.5))
            NSAttributedString(string: downloadText, attributes: speedAttrs)
                .draw(in: CGRect(x: textX, y: 10.6, width: textColWidth, height: 10.5))
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func drawCloudSymbol(filled: Bool, in rect: CGRect) {
        let name = filled ? "cloud.fill" : "cloud"
        let config = NSImage.SymbolConfiguration(pointSize: 12.2, weight: .medium)
        guard let sym = NSImage(systemSymbolName: name, accessibilityDescription: "QuanClash")?
            .withSymbolConfiguration(config) else {
            return
        }
        let sSize = sym.size
        let scale = min(rect.width / max(sSize.width, 1), rect.height / max(sSize.height, 1))
        let drawW = sSize.width * scale
        let drawH = sSize.height * scale
        let drawRect = CGRect(
            x: rect.midX - drawW / 2.0,
            y: rect.midY - drawH / 2.0,
            width: drawW,
            height: drawH
        )
        sym.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
    }
}
