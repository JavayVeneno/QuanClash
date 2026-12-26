import SwiftUI

struct DashboardView: View {
    @Bindable var state: AppState
    @State private var hoveredSampleIndex: Int? = nil

    private var p: ThemePalette { state.palette }
    private let rowSpacing: CGFloat = 10

    private var activeSample: SpeedSample? {
        if let idx = hoveredSampleIndex, state.speedSamples.indices.contains(idx) {
            return state.speedSamples[idx]
        }
        return state.speedSamples.last
    }

    var body: some View {
        VStack(spacing: rowSpacing) {
            // 1. Running Overview Hero (ConnectionBar)
            heroBanner

            if let err = state.coreErrorMessage, !err.isEmpty {
                coreErrorBanner(err)
            }

            // 2. 4 Equal KPI Cards (Available Nodes / Coverage / Current Node / Node Speed Test)
            kpiRow

            // 3. Speed 7 : Traffic 3
            chartsRow

            // 4. System Proxy 1 : TUN 1 : Outbound Mode 2
            controlsRow

            // 5. 4 Equal Bottom Telemetry Cards (Network Detection / Risk Index / Memory / Intranet IP)
            bottomTelemetryRow
        }
    }

    // MARK: - 1. Hero Banner (ConnectionBar)

    private var heroBanner: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        let running = state.coreConnected && state.coreHasActiveConfig && state.isServiceRunning
        let configFailed = state.coreConnected && !state.coreHasActiveConfig && state.activeProfile != nil
        let statusColor: Color = running ? p.green : (configFailed ? p.red : (state.coreConnected ? p.orange : p.ink3))

        let statusTitle: String = {
            if running { return "服务运行正常 · 已连接" }
            if configFailed { return "内核配置加载失败" }
            if state.coreConnected && state.activeProfile == nil { return "内核就绪 · 等待导入配置" }
            if state.coreConnected { return "代理服务已暂停" }
            return "未连接代理内核"
        }()

        let statusSubtitle: String = {
            if configFailed, let err = state.coreErrorMessage, !err.isEmpty {
                return err
            }
            if let chain = state.currentActiveChain {
                return "当前链式出口「\(chain.groupName)」· \(chain.entryNodes.count) 入口 → \(chain.exitNodes.count) 落地"
            }
            if let prof = state.activeProfile {
                if running {
                    return "当前配置「\(prof.displayName)」· 端口 \(state.mixedPort) · 规则分流与加密隧道持续在线"
                }
                return "已加载配置「\(prof.displayName)」（\(state.availableNodeNames.count) 个节点）· 点击右侧启动代理服务"
            }
            return "请先前往「配置」添加订阅链接或导入本地 YAML 配置文件"
        }()

        return HStack(spacing: 16) {
            // Concentric Breathing Status Orb
            ZStack {
                Circle()
                    .fill(statusColor.opacity(p.isDark ? 0.14 : 0.11))
                    .overlay(Circle().strokeBorder(statusColor.opacity(0.24), lineWidth: 0.7))
                    .frame(width: 50, height: 50)
                Circle()
                    .fill(statusColor.opacity(p.isDark ? 0.24 : 0.19))
                    .frame(width: 30, height: 30)
                Circle()
                    .fill(statusColor)
                    .frame(width: 11, height: 11)
                    .shadow(color: statusColor.opacity(running ? 0.85 : 0.3), radius: 8)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(statusTitle)
                    .font(.system(size: 16.5, weight: .bold))
                    .foregroundStyle(p.ink1)
                Text(statusSubtitle)
                    .font(.system(size: 12.5))
                    .foregroundStyle(p.ink2)
                    .lineLimit(1)
            }

            Spacer(minLength: 10)

            orbitalMesh
                .frame(width: 144, height: 88)

            HStack(spacing: 10) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(running ? p.accent : p.ink3)
                        .frame(width: 7, height: 7)
                    Text("mihomo · \(state.formattedUptime)")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(p.ink1)
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 7.5)
                .background(
                    Capsule()
                        .fill(p.pillBackground)
                        .overlay(Capsule().strokeBorder(p.cardBorder, lineWidth: 0.7))
                        .shadow(color: p.cardShadow, radius: 7, y: 2)
                )

                Button {
                    state.toggleServiceRunning()
                } label: {
                    Text(running ? "停止" : "启动")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 7.5)
                        .background(
                            Capsule()
                                .fill(LinearGradient(colors: [p.accent, p.accent.opacity(0.86)], startPoint: .top, endPoint: .bottom))
                                .overlay(Capsule().strokeBorder(.white.opacity(0.24), lineWidth: 0.7))
                                .shadow(color: p.accent.opacity(0.38), radius: 9, y: 4)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 22)
        .frame(minHeight: 122)
        .background(
            ZStack {
                if p.isDark {
                    shape.fill(LinearGradient(colors: [Color(hex: "#1C1F2C").opacity(p.spatialDepth ? 0.82 : 1.0), Color(hex: "#151722").opacity(p.spatialDepth ? 0.88 : 1.0)], startPoint: .top, endPoint: .bottom))
                    RadialGradient(colors: [p.accent.opacity(0.30), .clear], center: UnitPoint(x: 0.08, y: 0.15), startRadius: 10, endRadius: 340)
                        .clipShape(shape)
                    RadialGradient(colors: [p.accent.opacity(0.16), .clear], center: UnitPoint(x: 0.90, y: 0.85), startRadius: 10, endRadius: 280)
                        .clipShape(shape)
                } else {
                    shape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: p.accent.opacity(0.18), location: 0.0),
                                .init(color: Color.white.opacity(p.spatialDepth ? 0.82 : 0.96), location: 0.56),
                                .init(color: p.accent.opacity(0.10), location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
        )
        .overlay(shape.strokeBorder(p.accent.opacity(p.isDark ? 0.30 : 0.16), lineWidth: 0.75))
        .shadow(color: p.isDark ? .black.opacity(0.48) : p.accent.opacity(0.12), radius: 18, y: 8)
    }

    private func coreErrorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13.5))
                .foregroundStyle(p.red)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(p.red)
                .lineLimit(2)
            Spacer()
            Button {
                state.reloadActiveCoreConfig()
            } label: {
                Text("重试加载")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5.5)
                    .background(Capsule().fill(p.red))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(p.red.opacity(p.isDark ? 0.14 : 0.08))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(p.red.opacity(0.32), lineWidth: 0.75))
        )
    }

    private var orbitalMesh: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !(state.coreConnected && state.isServiceRunning))) { timeline in
            let angle = (state.coreConnected && state.isServiceRunning)
                ? timeline.date.timeIntervalSinceReferenceDate * 0.24
                : 0.65
            Canvas { ctx, size in
                let cx = size.width / 2
                let cy = size.height / 2
                ctx.fill(
                    Path(ellipseIn: CGRect(x: cx - 34, y: cy - 34, width: 68, height: 68)),
                    with: .radialGradient(Gradient(colors: [p.accent.opacity(0.24), .clear]), center: CGPoint(x: cx, y: cy), startRadius: 2, endRadius: 34)
                )
                ctx.drawLayer { layer in
                    layer.translateBy(x: cx, y: cy)
                    layer.rotate(by: .degrees(-14))
                    layer.stroke(Path(ellipseIn: CGRect(x: -54, y: -17, width: 108, height: 34)), with: .color(p.accent.opacity(0.20)), lineWidth: 1)
                }
                ctx.drawLayer { layer in
                    layer.translateBy(x: cx, y: cy)
                    layer.rotate(by: .degrees(18))
                    layer.stroke(Path(ellipseIn: CGRect(x: -40, y: -27, width: 80, height: 54)), with: .color(p.accent.opacity(0.16)), lineWidth: 1)
                }
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - 15, y: cy - 15, width: 30, height: 30)), with: .color(p.accent.opacity(0.25)), lineWidth: 1)

                let sat1 = CGPoint(x: cx + cos(angle) * 50, y: cy + sin(angle) * 18)
                let sat2 = CGPoint(x: cx + cos(angle + 2.2) * 38, y: cy + sin(angle + 2.2) * 24)
                let sat3 = CGPoint(x: cx + cos(angle + 4.3) * 28, y: cy + sin(angle + 4.3) * 16)
                ctx.fill(Path(ellipseIn: CGRect(x: sat1.x - 2.6, y: sat1.y - 2.6, width: 5.2, height: 5.2)), with: .color(p.accent))
                ctx.fill(Path(ellipseIn: CGRect(x: sat2.x - 2.2, y: sat2.y - 2.2, width: 4.4, height: 4.4)), with: .color(p.accent.opacity(0.75)))
                ctx.fill(Path(ellipseIn: CGRect(x: sat3.x - 2.2, y: sat3.y - 2.2, width: 4.4, height: 4.4)), with: .color(p.green))
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 3, y: cy - 3, width: 6, height: 6)), with: .color(p.accent))
            }
        }
    }

    // MARK: - 2. 4 Equal KPI Cards (Windows DashboardStats exact order)

    private var kpiRow: some View {
        let activeChain = state.currentActiveChain
        let nodeDisplay = activeChain?.groupName ?? (state.currentActiveNodeName.isEmpty ? "—" : state.currentActiveNodeName)
        let nodeCaption: String = {
            if let ch = activeChain {
                let hop = "\(ch.entryNodes.count) 入口 → \(ch.exitNodes.count) 落地"
                if let d = state.currentActiveNodeDelayMs { return "\(hop) · \(d) ms" }
                return hop
            }
            var parts: [String] = []
            if let g = state.primarySelectorGroup { parts.append(g.name) }
            if let d = state.currentActiveNodeDelayMs { parts.append("\(d) ms") }
            return parts.isEmpty ? "未选择" : parts.joined(separator: " · ")
        }()

        let speedValue: String = {
            if let m = state.nodeSpeedMeasurement, m.nodeName == state.currentActiveNodeName {
                if let mbps = m.downloadMbps {
                    return String(format: "%.1f Mbps", mbps)
                }
                return "\(m.latencyMs) ms"
            }
            return "—"
        }()

        let speedCaption: String = {
            if state.isRunningNodeSpeedTest { return "正在测速…" }
            if let err = state.nodeSpeedError { return err }
            if let m = state.nodeSpeedMeasurement, m.nodeName == state.currentActiveNodeName {
                if m.downloadMbps != nil {
                    return "延迟 \(m.latencyMs) ms · 点击重测"
                }
                return "点击重新测速 · \(ByteFormatter.relativeUpdateString(from: m.measuredAt))"
            }
            return "点击测速"
        }()

        return HStack(spacing: rowSpacing) {
            kpiCard(
                color: p.accent,
                symbol: "point.3.connected.trianglepath.dotted",
                value: "\(state.availableNodeNames.count)",
                label: "可用节点",
                caption: state.activeProfile?.displayName ?? "未加载配置"
            ) { state.currentPage = .proxies }

            kpiCard(
                color: p.blue,
                symbol: "globe",
                value: state.coveredRegionCount == 0 ? "—" : "\(state.coveredRegionCount)",
                label: "覆盖地区",
                caption: state.coveredRegionCount == 0 ? "导入配置后自动统计" : "已识别国家 / 地区"
            ) { state.currentPage = .proxies }

            kpiCard(
                color: activeChain != nil ? p.accent : p.green,
                symbol: activeChain != nil ? "infinity" : "bolt.horizontal.circle",
                value: nodeDisplay,
                label: activeChain != nil ? "链式代理" : "当前节点",
                caption: nodeCaption,
                compactTitle: true
            ) { state.currentPage = activeChain != nil ? .chains : .proxies }

            kpiCard(
                color: p.orange,
                symbol: "gauge.with.dots.needle.67percent",
                value: speedValue,
                valueColor: state.nodeSpeedMeasurement != nil ? p.green : p.ink1,
                label: "节点测速",
                caption: speedCaption,
                captionColor: state.nodeSpeedError != nil ? p.red : nil,
                compactTitle: true,
                loading: state.isRunningNodeSpeedTest
            ) { state.runCurrentNodeSpeedTest() }
        }
    }

    private func kpiCard(
        color: Color,
        symbol: String,
        value: String,
        valueColor: Color? = nil,
        label: String,
        caption: String,
        captionColor: Color? = nil,
        compactTitle: Bool = false,
        loading: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    TintedIconBadge(color: color, systemName: symbol, isDark: p.isDark, size: 34)
                    Spacer()
                    if loading {
                        ProgressView().controlSize(.small)
                    } else {
                        MicroSparkBars(color: color)
                    }
                }
                Spacer(minLength: 6)
                Text(value)
                    .font(.system(size: compactTitle ? 16 : 22, weight: .bold, design: compactTitle ? .default : .monospaced))
                    .foregroundStyle(valueColor ?? p.ink1)
                    .lineLimit(1)
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(p.ink2)
                    .padding(.top, 2)
                Text(caption)
                    .font(.system(size: 11))
                    .foregroundStyle(captionColor ?? p.ink3)
                    .lineLimit(1)
                    .padding(.top, 1)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .frame(height: 122)
            .surfaceCard(palette: p, cornerRadius: 20, hoverLift: true)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 3. 7 : 3 Speed Chart & Traffic Usage Donut (Windows Dashboard Proportion)

    private var chartsRow: some View {
        GeometryReader { geo in
            let totalWidth = max(geo.size.width - rowSpacing, 1)
            let leftWidth = totalWidth * 0.70
            let rightWidth = totalWidth * 0.30

            HStack(spacing: rowSpacing) {
                // 70%: Network Speed
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        HStack(spacing: 9) {
                            TintedIconBadge(color: p.accent, systemName: "gauge.with.dots.needle.67percent", isDark: p.isDark, size: 28)
                            Text("网络速度")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(p.ink1)
                        }
                        Spacer()
                        HStack(spacing: 12) {
                            if let sample = activeSample {
                                Text(sample.timestamp).foregroundStyle(p.ink3)
                                Text("↑ \(ByteFormatter.speed(bytesPerSec: sample.uploadBytesPerSec))").foregroundStyle(p.ink2)
                                Text("↓ \(ByteFormatter.speed(bytesPerSec: sample.downloadBytesPerSec))")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(p.accent)
                            } else {
                                Text("↑ \(ByteFormatter.speed(bytesPerSec: state.currentUploadBps))").foregroundStyle(p.ink2)
                                Text("↓ \(ByteFormatter.speed(bytesPerSec: state.currentDownloadBps))")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(p.accent)
                            }
                        }
                        .font(.system(size: 12, design: .monospaced))
                    }

                    speedCurveCanvas
                        .frame(maxHeight: .infinity)
                }
                .padding(14)
                .frame(width: leftWidth, height: 168)
                .surfaceCard(palette: p, cornerRadius: 20)

                // 30%: Session Traffic Donut
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 9) {
                        TintedIconBadge(color: p.blue, systemName: "chart.pie", isDark: p.isDark, size: 28)
                        Text("流量统计")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                    }

                    let total = Double(max(state.sessionTotalBytes, 1))
                    let dlFrac = state.sessionTotalBytes > 0 ? CGFloat(Double(state.sessionDownloadBytes) / total) : 0.0
                    let ulFrac = state.sessionTotalBytes > 0 ? CGFloat(Double(state.sessionUploadBytes) / total) : 0.0

                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .stroke(p.isDark ? Color.white.opacity(0.07) : Color(hex: "#0F172A").opacity(0.055), lineWidth: 8.5)
                            if state.sessionTotalBytes > 0 {
                                Circle()
                                    .trim(from: 0, to: max(0.04, dlFrac * 0.96))
                                    .stroke(p.blue, style: StrokeStyle(lineWidth: 8.5, lineCap: .round))
                                    .rotationEffect(.degrees(-70))
                                Circle()
                                    .trim(from: min(0.98, dlFrac + 0.02), to: min(0.99, dlFrac + ulFrac))
                                    .stroke(p.accent, style: StrokeStyle(lineWidth: 8.5, lineCap: .round))
                                    .rotationEffect(.degrees(-70))
                            }

                            VStack(spacing: 2) {
                                Text(ByteFormatter.string(bytes: state.sessionTotalBytes))
                                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(p.ink1)
                                Text("本次会话")
                                    .font(.system(size: 10))
                                    .foregroundStyle(p.ink3)
                            }
                        }
                        .frame(width: 82, height: 82)

                        VStack(alignment: .leading, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Circle().fill(p.blue).frame(width: 7, height: 7)
                                    Text(ByteFormatter.string(bytes: state.sessionDownloadBytes))
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundStyle(p.ink1)
                                }
                                Text("下行流量").font(.system(size: 11)).foregroundStyle(p.ink3).padding(.leading, 13)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Circle().fill(p.accent).frame(width: 7, height: 7)
                                    Text(ByteFormatter.string(bytes: state.sessionUploadBytes))
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundStyle(p.ink1)
                                }
                                Text("上行流量").font(.system(size: 11)).foregroundStyle(p.ink3).padding(.leading, 13)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(14)
                .frame(width: rightWidth, height: 168)
                .surfaceCard(palette: p, cornerRadius: 20)
            }
        }
        .frame(height: 168)
    }

    private var speedCurveCanvas: some View {
        GeometryReader { geo in
            ZStack {
                if state.speedSamples.count < 2 {
                    VStack(spacing: 6) {
                        Rectangle()
                            .fill(p.accent.opacity(0.24))
                            .frame(height: 1.5)
                            .padding(.horizontal, 4)
                        Text(state.coreConnected ? "正在采集实时网速…" : "未连接内核，连接 QuanClashCore 后显示实时曲线")
                            .font(.system(size: 11.5))
                            .foregroundStyle(p.ink3)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    let samples = state.speedSamples
                    let maxVal = max(1024.0 * 1024.0, (samples.map(\.downloadBytesPerSec).max() ?? 1) * 1.18)

                    Canvas { ctx, size in
                        let padTop: CGFloat = 10
                        let padBottom: CGFloat = 8
                        let usableH = size.height - padTop - padBottom

                        for frac in [0.33, 0.67] {
                            let y = padTop + usableH * frac
                            var line = Path()
                            line.move(to: CGPoint(x: 0, y: y))
                            line.addLine(to: CGPoint(x: size.width, y: y))
                            ctx.stroke(line, with: .color(p.isDark ? .white.opacity(0.05) : Color(hex: "#0F172A").opacity(0.045)), lineWidth: 0.8)
                        }

                        let pts: [CGPoint] = samples.enumerated().map { idx, sample in
                            let x = size.width * CGFloat(idx) / CGFloat(samples.count - 1)
                            let norm = CGFloat(sample.downloadBytesPerSec / maxVal)
                            let y = padTop + usableH * (1.0 - norm)
                            return CGPoint(x: x, y: y)
                        }

                        var curve = Path()
                        curve.move(to: pts[0])
                        for i in 1..<pts.count {
                            let prev = pts[i - 1]
                            let cur = pts[i]
                            let midX = (prev.x + cur.x) / 2
                            curve.addCurve(to: cur, control1: CGPoint(x: midX, y: prev.y), control2: CGPoint(x: midX, y: cur.y))
                        }

                        var fillPath = curve
                        fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
                        fillPath.addLine(to: CGPoint(x: 0, y: size.height))
                        fillPath.closeSubpath()

                        ctx.fill(
                            fillPath,
                            with: .linearGradient(
                                Gradient(colors: [p.accent.opacity(0.24), p.accent.opacity(0.0)]),
                                startPoint: CGPoint(x: 0, y: 0),
                                endPoint: CGPoint(x: 0, y: size.height)
                            )
                        )
                        ctx.stroke(curve, with: .color(p.accent), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                        let activeIdx = hoveredSampleIndex ?? (pts.count - 1)
                        let focus = pts[max(0, min(pts.count - 1, activeIdx))]
                        var guide = Path()
                        guide.move(to: CGPoint(x: focus.x, y: 6))
                        guide.addLine(to: CGPoint(x: focus.x, y: size.height - 4))
                        ctx.stroke(guide, with: .color(p.accent.opacity(0.28)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        ctx.fill(Path(ellipseIn: CGRect(x: focus.x - 4, y: focus.y - 4, width: 8, height: 8)), with: .color(p.accent))
                    }
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let loc):
                            let count = state.speedSamples.count
                            guard count > 1, geo.size.width > 0 else { return }
                            let ratio = max(0, min(1, loc.x / geo.size.width))
                            hoveredSampleIndex = Int((ratio * CGFloat(count - 1)).rounded())
                        case .ended:
                            hoveredSampleIndex = nil
                        }
                    }
                }
            }
        }
    }

    // MARK: - 4. Controls Row (1 : 1 : 2 Exact Windows Dashboard Proportion)

    private var controlsRow: some View {
        GeometryReader { geo in
            let avail = max(geo.size.width - rowSpacing * 2, 1)
            let unit = avail / 4.0

            HStack(spacing: rowSpacing) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        HStack(spacing: 8) {
                            TintedIconBadge(color: p.accent, systemName: "network", isDark: p.isDark, size: 28)
                            Text("系统代理")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(p.ink1)
                        }
                        Spacer()
                        MachinedSwitch(isOn: $state.systemProxyEnabled) { state.setSystemProxy($0) }
                    }
                    Spacer()
                    Text("端口 \(String(state.mixedPort)) · HTTP / SOCKS5")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(p.ink3)
                        .lineLimit(1)
                }
                .padding(14)
                .frame(width: unit, height: 84)
                .surfaceCard(palette: p, cornerRadius: 20)

                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        HStack(spacing: 8) {
                            TintedIconBadge(color: p.blue, systemName: "shield.lefthalf.filled", isDark: p.isDark, size: 28)
                            Text("虚拟网卡")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(p.ink1)
                        }
                        Spacer()
                        MachinedSwitch(isOn: $state.tunEnabled) { state.setTunEnabled($0) }
                    }
                    Spacer()
                    Text("VIF · utun · \(state.tunStack.rawValue)")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(p.ink3)
                        .lineLimit(1)
                }
                .padding(14)
                .frame(width: unit, height: 84)
                .surfaceCard(palette: p, cornerRadius: 20)

                // Flex 2: Outbound Mode (Rule / Global / Direct)
                HStack(spacing: 5) {
                    ForEach(OutboundMode.allCases) { mode in
                        let act = state.outboundMode == mode
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                state.setOutboundMode(mode)
                            }
                        } label: {
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(act ? p.thumbBackground : .clear)
                                    .shadow(color: act ? .black.opacity(p.isDark ? 0.35 : 0.08) : .clear, radius: 5, y: 2)
                                Text(mode.title)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(act ? p.accent : p.ink2)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                if act {
                                    Capsule()
                                        .fill(p.accent)
                                        .frame(width: 26, height: 2.5)
                                        .padding(.bottom, 5)
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(p.wellBackground))
                .padding(14)
                .frame(width: unit * 2, height: 84)
                .surfaceCard(palette: p, cornerRadius: 20)
            }
        }
        .frame(height: 84)
    }

    // MARK: - 5. Bottom 4 Telemetry Cards (Exact Windows dashboard.dart Row 5)

    private var bottomTelemetryRow: some View {
        let activeRisk = state.nodeRiskScores[state.currentActiveNodeName]
        return HStack(spacing: rowSpacing) {
            // 1. Network Detection
            Button {
                state.runNetworkProbe()
            } label: {
                bottomCard(
                    iconColor: p.blue,
                    symbol: "speedometer",
                    title: "网络检测",
                    value: state.isProbingNetwork
                        ? "检测中…"
                        : (state.networkProbeLatencyMs.map { "\($0) ms" } ?? (state.networkProbeFailed ? "连接失败" : "点击检测")),
                    badgeText: state.networkProbeLatencyMs.map { $0 < 200 ? "优秀" : "可用" },
                    badgeColor: p.green
                )
            }
            .buttonStyle(.plain)

            // 2. Risk Index (Clickable -> real Mihomo testNodeQuality probe)
            Button {
                state.runCurrentNodeQualityCheck()
            } label: {
                let egressIP = state.nodeEgressIPs[state.currentActiveNodeName]
                let riskVal: String = {
                    if state.isCheckingNodeQuality { return "检测中…" }
                    if let activeRisk { return "\(activeRisk) / 100" }
                    if let egressIP { return egressIP }
                    return "点击检测"
                }()
                let riskBadge: String? = {
                    if state.isCheckingNodeQuality { return nil }
                    if let activeRisk {
                        if state.nodeIsResidential[state.currentActiveNodeName] == true { return "住宅" }
                        return activeRisk < 30 ? "低风险" : (activeRisk < 65 ? "中风险" : "高风险")
                    }
                    return "探测"
                }()
                bottomCard(
                    iconColor: p.green,
                    symbol: "checkmark.shield",
                    title: egressIP != nil && activeRisk != nil ? "风险 · \(egressIP!)" : "风险指数",
                    value: riskVal,
                    badgeText: riskBadge,
                    badgeColor: (activeRisk ?? 0) < 30 ? p.green : ((activeRisk ?? 0) < 65 ? p.orange : p.red)
                )
            }
            .buttonStyle(.plain)

            // 3. Memory Info (Real Core or Native Swift RSS)
            bottomCard(
                iconColor: p.orange,
                symbol: "cpu",
                title: "内存信息",
                value: String(format: "%.1f MB", state.memoryMB),
                badgeText: state.coreConnected ? "mihomo" : "Swift",
                badgeColor: p.blue
            )

            // 4. Intranet IP (Real POSIX getifaddrs + Click to Copy)
            Button {
                state.refreshIntranetIPAndCopy()
            } label: {
                bottomCard(
                    iconColor: p.accent,
                    symbol: "desktopcomputer",
                    title: "内网 IP",
                    value: state.intranetIP,
                    badgeText: "复制",
                    badgeColor: p.ink2
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func bottomCard(
        iconColor: Color,
        symbol: String,
        title: String,
        value: String,
        badgeText: String?,
        badgeColor: Color
    ) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    TintedIconBadge(color: iconColor, systemName: symbol, isDark: p.isDark, size: 24)
                    Text(title)
                        .font(.system(size: 12))
                        .foregroundStyle(p.ink2)
                }
                Text(value)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.ink1)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if let badgeText {
                Text(badgeText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(badgeColor.opacity(p.isDark ? 0.16 : 0.10)))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .frame(height: 82)
        .surfaceCard(palette: p, cornerRadius: 18, hoverLift: true)
    }
}
