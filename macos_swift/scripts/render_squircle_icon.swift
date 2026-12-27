import AppKit
import CoreGraphics
import Foundation

// Renders the default Indigo (#5E5CE6) macOS Squircle 1024x1024 AppIcon PNG from assets/images/icon.png
// so even freshly installed QuanClash.app in /Applications & Launchpad matches our sculpted squircle style.
guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: render_squircle_icon.swift <src_icon.png> <dst_squircle_1024.png>\n", stderr)
    exit(2)
}

let srcURL = URL(fileURLWithPath: CommandLine.arguments[1])
let dstURL = URL(fileURLWithPath: CommandLine.arguments[2])

guard let srcImg = NSImage(contentsOf: srcURL) else {
    fputs("Failed to read source icon at \(srcURL.path)\n", stderr)
    exit(1)
}

let side = 550
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
var srcPixels = [UInt8](repeating: 0, count: side * side * 4)

let drewSrc: Bool = srcPixels.withUnsafeMutableBytes { buf in
    guard let ptr = buf.baseAddress,
          let ctx = CGContext(
              data: ptr,
              width: side,
              height: side,
              bitsPerComponent: 8,
              bytesPerRow: side * 4,
              space: colorSpace,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          ) else { return false }
    ctx.interpolationQuality = .high
    var rect = CGRect(x: 0, y: 0, width: side, height: side)
    guard let cg = srcImg.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return false }
    ctx.draw(cg, in: rect)
    return true
}
guard drewSrc else { exit(1) }

var maskPixels = [UInt8](repeating: 0, count: side * side * 4)
let fSide = Double(side)
for y in 0..<side {
    let ny = (Double(y) + 0.5) / fSide
    for x in 0..<side {
        let nx = (Double(x) + 0.5) / fSide
        let normDist = hypot(nx - 0.5, ny - 0.5) / 0.458
        guard normDist < 0.84 else { continue }
        let idx = (y * side + x) * 4
        let aByte = srcPixels[idx + 3]
        guard aByte > 16 else { continue }
        let alpha = Double(aByte) / 255.0
        let r = min(1.0, (Double(srcPixels[idx]) / 255.0) / alpha)
        let g = min(1.0, (Double(srcPixels[idx + 1]) / 255.0) / alpha)
        let b = min(1.0, (Double(srcPixels[idx + 2]) / 255.0) / alpha)
        let minC = min(r, min(g, b))
        let cloudAlpha = max(0.0, min(1.0, (minC - 0.105) / 0.845)) * alpha
        if cloudAlpha > 0.004 {
            let p = UInt8(max(0, min(255, Int((cloudAlpha * 255.0).rounded()))))
            maskPixels[idx] = p
            maskPixels[idx + 1] = p
            maskPixels[idx + 2] = p
            maskPixels[idx + 3] = p
        }
    }
}

let cloudMask: CGImage? = maskPixels.withUnsafeMutableBytes { buf in
    guard let ptr = buf.baseAddress,
          let ctx = CGContext(
              data: ptr,
              width: side,
              height: side,
              bitsPerComponent: 8,
              bytesPerRow: side * 4,
              space: colorSpace,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          ) else { return nil }
    return ctx.makeImage()
}
guard let cloudMask else { exit(1) }

let outPx = 1024
let size = CGFloat(outPx)
guard let ctx = CGContext(
    data: nil,
    width: outPx,
    height: outPx,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.interpolationQuality = .high

let inset = size * 0.088
let bodyRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
let radius = bodyRect.width * 0.2237
let clipPath = CGPath(roundedRect: bodyRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

let topColor = CGColor(colorSpace: colorSpace, components: [0.49, 0.56, 1.00, 1.0])!
let midColor = CGColor(colorSpace: colorSpace, components: [0.37, 0.36, 0.90, 1.0])!
let botColor = CGColor(colorSpace: colorSpace, components: [0.29, 0.19, 0.60, 1.0])!

// Subtle elevation shadow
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

ctx.saveGState()
ctx.addPath(clipPath)
ctx.clip()

if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: [topColor, midColor, botColor] as CFArray, locations: [0.0, 0.48, 1.0]) {
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: bodyRect.minX + bodyRect.width * 0.14, y: bodyRect.maxY),
        end: CGPoint(x: bodyRect.maxX - bodyRect.width * 0.12, y: bodyRect.minY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
}

// Top-left specular bloom
let bloomCenter = CGPoint(x: bodyRect.minX + bodyRect.width * 0.28, y: bodyRect.maxY - bodyRect.height * 0.24)
if let bloom = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.28])!,
        CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.0])!
    ] as CFArray,
    locations: [0.0, 1.0]
) {
    ctx.drawRadialGradient(bloom, startCenter: bloomCenter, startRadius: 0, endCenter: bloomCenter, endRadius: bodyRect.width * 0.62, options: [])
}

// Top-right warm amber sunlight glint
let glintCenter = CGPoint(x: bodyRect.maxX - bodyRect.width * 0.08, y: bodyRect.maxY - bodyRect.height * 0.08)
if let glint = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(colorSpace: colorSpace, components: [1.0, 0.78, 0.36, 0.62])!,
        CGColor(colorSpace: colorSpace, components: [1.0, 0.78, 0.36, 0.0])!
    ] as CFArray,
    locations: [0.0, 1.0]
) {
    ctx.drawRadialGradient(glint, startCenter: glintCenter, startRadius: 0, endCenter: glintCenter, endRadius: bodyRect.width * 0.42, options: [])
}

// White cloud silhouette with soft lift shadow
let expand = bodyRect.width * 0.075
let cloudRect = bodyRect.insetBy(dx: -expand, dy: -expand).offsetBy(dx: 0, dy: -bodyRect.height * 0.01)
ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -bodyRect.height * 0.025),
    blur: bodyRect.width * 0.048,
    color: CGColor(colorSpace: colorSpace, components: [0, 0, 0, 0.22])
)
ctx.draw(cloudMask, in: cloudRect)
ctx.restoreGState()

// Inner glass bevel stroke
ctx.addPath(clipPath)
ctx.setLineWidth(max(1.0, bodyRect.width * 0.012))
ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1, 1, 1, 0.28])!)
ctx.strokePath()
ctx.restoreGState()

guard let outCG = ctx.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: outCG)
guard let pngData = rep.representation(using: .png, properties: [:]) else { exit(1) }
try pngData.write(to: dstURL)
