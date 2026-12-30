import SwiftUI

/// Finalized monochrome vector icon set matching the Windows/Web glass ribbon toolbar.
enum ProxiesToolbarIconKind: Equatable {
    case search
    case locate
    case region
    case all
    case card
    case list
    case sortAsc
    case sortDesc
    case sortBareAsc
    case sortBareDesc
    case mobius
    case quality
    case bolt
}

struct ProxiesToolbarIconView: View {
    let kind: ProxiesToolbarIconKind
    var size: CGFloat = 18

    var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let scale = side / 24.0
            let dx = (canvasSize.width - 24.0 * scale) * 0.5
            let dy = (canvasSize.height - 24.0 * scale) * 0.5

            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: dx + x * scale, y: dy + y * scale)
            }

            func strokeStyle(_ width: CGFloat) -> StrokeStyle {
                StrokeStyle(lineWidth: width * scale, lineCap: .round, lineJoin: .round)
            }

            let shading = GraphicsContext.Shading.foreground

            switch kind {
            case .search:
                let circle = Path(ellipseIn: CGRect(
                    x: dx + (10.5 - 6.2) * scale,
                    y: dy + (10.5 - 6.2) * scale,
                    width: 12.4 * scale,
                    height: 12.4 * scale
                ))
                context.stroke(circle, with: shading, style: strokeStyle(1.95))
                var handle = Path()
                handle.move(to: pt(15.1, 15.1))
                handle.addLine(to: pt(19.6, 19.6))
                context.stroke(handle, with: shading, style: strokeStyle(1.95))

            case .locate:
                var path = Path()
                path.move(to: pt(19.55, 4.45))
                path.addCurve(to: pt(18.27, 4.21), control1: pt(19.22, 4.12), control2: pt(18.71, 4.02))
                path.addLine(to: pt(4.62, 10.12))
                path.addCurve(to: pt(4.69, 11.92), control1: pt(3.81, 10.47), control2: pt(3.85, 11.63))
                path.addLine(to: pt(10.35, 13.85))
                path.addLine(to: pt(12.28, 19.51))
                path.addCurve(to: pt(14.08, 19.58), control1: pt(12.57, 20.35), control2: pt(13.73, 20.39))
                path.addLine(to: pt(19.99, 5.93))
                path.addCurve(to: pt(19.55, 4.45), control1: pt(20.18, 5.49), control2: pt(20.08, 4.98))
                path.closeSubpath()
                context.fill(path, with: shading)

            case .region:
                var path = Path()
                path.move(to: pt(3.5, 7.4))
                path.addCurve(to: pt(5.7, 5.2), control1: pt(3.5, 6.18), control2: pt(4.48, 5.2))
                path.addLine(to: pt(9.2, 5.2))
                path.addCurve(to: pt(10.85, 6.02), control1: pt(9.85, 5.2), control2: pt(10.45, 5.5))
                path.addLine(to: pt(11.75, 7.18))
                path.addCurve(to: pt(13.02, 7.8), control1: pt(12.05, 7.57), control2: pt(12.52, 7.8))
                path.addLine(to: pt(18.3, 7.8))
                path.addCurve(to: pt(20.5, 10.0), control1: pt(19.52, 7.8), control2: pt(20.5, 8.78))
                path.addLine(to: pt(20.5, 16.6))
                path.addCurve(to: pt(18.3, 18.8), control1: pt(20.5, 17.82), control2: pt(19.52, 18.8))
                path.addLine(to: pt(5.7, 18.8))
                path.addCurve(to: pt(3.5, 16.6), control1: pt(4.48, 18.8), control2: pt(3.5, 17.82))
                path.closeSubpath()
                context.stroke(path, with: shading, style: strokeStyle(1.9))

            case .all:
                let coords: [CGFloat] = [6.2, 12.0, 17.8]
                let r: CGFloat = 1.65
                for cy in coords {
                    for cx in coords {
                        let dot = Path(ellipseIn: CGRect(
                            x: dx + (cx - r) * scale,
                            y: dy + (cy - r) * scale,
                            width: r * 2 * scale,
                            height: r * 2 * scale
                        ))
                        context.fill(dot, with: shading)
                    }
                }

            case .card:
                let style = strokeStyle(1.9)
                for top in [4.2, 13.2] as [CGFloat] {
                    for left in [4.2, 13.2] as [CGFloat] {
                        let rect = CGRect(
                            x: dx + left * scale,
                            y: dy + top * scale,
                            width: 6.6 * scale,
                            height: 6.6 * scale
                        )
                        context.stroke(
                            Path(roundedRect: rect, cornerRadius: 2.0 * scale, style: .continuous),
                            with: shading,
                            style: style
                        )
                    }
                }

            case .list:
                let style = strokeStyle(1.95)
                let r: CGFloat = 1.35
                for cy in [6.5, 12.0, 17.5] as [CGFloat] {
                    let dot = Path(ellipseIn: CGRect(
                        x: dx + (4.8 - r) * scale,
                        y: dy + (cy - r) * scale,
                        width: r * 2 * scale,
                        height: r * 2 * scale
                    ))
                    context.fill(dot, with: shading)
                    var line = Path()
                    line.move(to: pt(8.8, cy))
                    line.addLine(to: pt(20.0, cy))
                    context.stroke(line, with: shading, style: style)
                }

            case .sortAsc:
                var path = Path()
                path.move(to: pt(3.8, 6.8)); path.addLine(to: pt(8.6, 6.8))
                path.move(to: pt(3.8, 12.0)); path.addLine(to: pt(11.0, 12.0))
                path.move(to: pt(3.8, 17.2)); path.addLine(to: pt(13.4, 17.2))
                path.move(to: pt(17.6, 18.6)); path.addLine(to: pt(17.6, 5.6))
                path.move(to: pt(14.4, 8.8)); path.addLine(to: pt(17.6, 5.6)); path.addLine(to: pt(20.8, 8.8))
                context.stroke(path, with: shading, style: strokeStyle(1.95))

            case .sortDesc:
                var path = Path()
                path.move(to: pt(3.8, 6.8)); path.addLine(to: pt(13.4, 6.8))
                path.move(to: pt(3.8, 12.0)); path.addLine(to: pt(11.0, 12.0))
                path.move(to: pt(3.8, 17.2)); path.addLine(to: pt(8.6, 17.2))
                path.move(to: pt(17.6, 5.4)); path.addLine(to: pt(17.6, 18.4))
                path.move(to: pt(14.4, 15.2)); path.addLine(to: pt(17.6, 18.4)); path.addLine(to: pt(20.8, 15.2))
                context.stroke(path, with: shading, style: strokeStyle(1.95))

            case .sortBareAsc:
                var path = Path()
                path.move(to: pt(4.2, 6.8)); path.addLine(to: pt(10.2, 6.8))
                path.move(to: pt(4.2, 12.0)); path.addLine(to: pt(15.0, 12.0))
                path.move(to: pt(4.2, 17.2)); path.addLine(to: pt(19.8, 17.2))
                context.stroke(path, with: shading, style: strokeStyle(2.0))

            case .sortBareDesc:
                var path = Path()
                path.move(to: pt(4.2, 6.8)); path.addLine(to: pt(19.8, 6.8))
                path.move(to: pt(4.2, 12.0)); path.addLine(to: pt(15.0, 12.0))
                path.move(to: pt(4.2, 17.2)); path.addLine(to: pt(10.2, 17.2))
                context.stroke(path, with: shading, style: strokeStyle(2.0))

            case .mobius:
                // Exact circular-lobe uniform Möbius infinity: R = 3.85, centers at (6.56, 12) and (17.44, 12).
                let isSmall = side <= 15.5
                let gapInset: CGFloat = isSmall ? 9.65 : 9.75
                let gapFar: CGFloat = 24.0 - gapInset
                let baseStroke: CGFloat = isSmall ? 2.35 : 2.15
                var path = Path()
                path.move(to: pt(gapInset, gapFar))
                path.addLine(to: pt(9.28, 14.72))
                path.addArc(
                    center: pt(6.56, 12.0),
                    radius: 3.85 * scale,
                    startAngle: .degrees(45),
                    endAngle: .degrees(-45),
                    clockwise: false
                )
                path.addLine(to: pt(14.72, 14.72))
                path.addArc(
                    center: pt(17.44, 12.0),
                    radius: 3.85 * scale,
                    startAngle: .degrees(135),
                    endAngle: .degrees(-135),
                    clockwise: true
                )
                path.addLine(to: pt(gapFar, gapInset))
                context.stroke(path, with: shading, style: strokeStyle(baseStroke))

            case .quality:
                var shield = Path()
                shield.move(to: pt(12.0, 3.2))
                shield.addLine(to: pt(5.0, 6.0))
                shield.addLine(to: pt(5.0, 11.3))
                shield.addCurve(to: pt(12.0, 20.8), control1: pt(5.0, 15.8), control2: pt(8.0, 19.3))
                shield.addCurve(to: pt(19.0, 11.3), control1: pt(16.0, 19.3), control2: pt(19.0, 15.8))
                shield.addLine(to: pt(19.0, 6.0))
                shield.closeSubpath()
                context.stroke(shield, with: shading, style: strokeStyle(1.9))

                var pulse = Path()
                pulse.move(to: pt(8.2, 12.2))
                pulse.addLine(to: pt(9.9, 12.2))
                pulse.addLine(to: pt(11.1, 9.6))
                pulse.addLine(to: pt(13.0, 14.6))
                pulse.addLine(to: pt(14.2, 12.2))
                pulse.addLine(to: pt(15.8, 12.2))
                context.stroke(pulse, with: shading, style: strokeStyle(1.8))

            case .bolt:
                var bolt = Path()
                bolt.move(to: pt(11.9, 3.5))
                bolt.addLine(to: pt(16.2, 3.5))
                bolt.addLine(to: pt(13.1, 10.5))
                bolt.addLine(to: pt(16.3, 10.5))
                bolt.addLine(to: pt(8.3, 20.5))
                bolt.addLine(to: pt(11.1, 12.8))
                bolt.addLine(to: pt(7.8, 12.8))
                bolt.closeSubpath()
                context.fill(bolt, with: shading)
                context.stroke(bolt, with: shading, style: StrokeStyle(lineWidth: 0.85 * scale, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
