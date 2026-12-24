import AppKit
import Charts
import QuanClashCoreKit
import SwiftUI

public struct DashboardView: View {
    @Bindable var store: AppStore
    @Namespace private var modeNamespace

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                heroConnectionCard

                if let err = store.lastCoreError, !err.isEmpty {
                    errorBanner(err)
                }

                // Speed Chart + Quick Controls Row
                HStack(alignment: .top, spacing: 14) {
                    speedChartCard
                        .frame(maxWidth: .infinity)
                    quickControlsCard
                        .frame(width: 300)
                }

                // 4 Telemetry Metric Glass Cards
                LazyVGrid(
                    columns: [
                        GridItem(.adaptive(minimum: 200), spacing: 12),
                    ],
                    spacing: 12
                ) {
                    totalTrafficCard
                    networkDetectionCard
                    intranetIPCard
                    memoryInfoCard
                }
            }
            .padding(20)
        }
        .onAppear {
            store.refreshEnvironmentInfo()
            if store.detectedPublicIP == "—" {
                Task { await store.detectPublicNetwork() }
            }
        }
    }

    // MARK: - Hero Connection Bar

    private var heroConnectionCard: some View {
        HStack(spacing: 16) {
            Button {
                Task { await store.toggleCore() }
            } label: {
                HStack(spacing: 8) {
                    if store.coreStatus == .connecting {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: store.coreStatus == .connected ? "stop.fill" : "play.fill")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    Text(store.coreStatus == .connected ? "停止" : "启动")
                        .font(.system(size: 14, weight: .semibold))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
            .liquidGlassButton(prominent: true)
            .tint(store.coreStatus == .connected ? .green : .accentColor)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(GlassTheme.statusColor(store.coreStatus))
                        .frame(width: 8, height: 8)
                    Text(store.coreStatus.label)
                        .font(.system(size: 16, weight: .semibold))
                    if let profile = store.activeProfile {
                        Text("· \(profile.name)")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                HStack(spacing: 10) {
                    Label(store.currentNodeName, systemImage: "globe")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if let delay = store.currentNodeDelay {
                        Text(GlassTheme.delayText(delay))
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(GlassTheme.delayColor(delay))
                    }
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                Text("\(store.coreVersion) · \(TrafficFormatter.duration(store.runSeconds))")
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .liquidGlassCapsule(variant: .clear)

                Button {
                    Task { await store.reloadConfig() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                }
                .liquidGlassButton()
                .disabled(store.coreStatus != .connected)
                .help("重载配置")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .liquidGlassCard(cornerRadius: 20, variant: .regular)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(.primary)
            Spacer()
            Button("查看设置") {
                store.selectedDestination = .settings
            }
            .liquidGlassButton()
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCard(cornerRadius: 14, variant: .tinted(.orange))
    }

    // MARK: - Live Speed Sparkline (Swift Charts)

    private var speedChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                MonochromeSymbolTile("waveform.path.ecg")
                Text("实时速率")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
                HStack(spacing: 14) {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("下载")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(TrafficFormatter.speed(store.currentSpeed.down))
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                    }
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("上传")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(TrafficFormatter.speed(store.currentSpeed.up))
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Chart {
                ForEach(Array(store.speedHistory.enumerated()), id: \.offset) { idx, sample in
                    AreaMark(
                        x: .value("时间", idx),
                        y: .value("下载", Double(sample.down) / 1024.0)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.32), Color.accentColor.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("时间", idx),
                        y: .value("下载", Double(sample.down) / 1024.0)
                    )
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .interpolationMethod(.catmullRom)
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                        .foregroundStyle(Color.primary.opacity(0.08))
                    AxisValueLabel {
                        if let kb = value.as(Double.self) {
                            Text(TrafficFormatter.bytes(Int64(kb * 1024)))
                                .font(.caption2.monospacedDigit())
                        }
                    }
                }
            }
            .frame(height: 126)
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    // MARK: - Quick Controls (Outbound Mode + TUN + System Proxy)

    private var quickControlsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                MonochromeSymbolTile("slider.horizontal.3")
                Text("快速控制")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
            }

            // Morphing Liquid Glass Outbound Mode Picker
            GlassContainer(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(OutboundMode.allCases) { mode in
                        let selected = store.preferences.outboundMode == mode
                        Button {
                            Task { await store.setOutboundMode(mode) }
                        } label: {
                            Text(mode.displayName)
                                .font(.system(size: 12, weight: selected ? .semibold : .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background {
                                    if selected {
                                        Capsule()
                                            .fill(Color.accentColor.opacity(0.18))
                                            .liquidGlassID("outboundMode", in: modeNamespace)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .liquidGlassCapsule(variant: .clear, interactive: true)
            }

            Divider().opacity(0.5)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text("虚拟网卡 (TUN)")
                            .font(.system(size: 12.5, weight: .medium))
                        if store.corePrivileged {
                            Text("已授权")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.green)
                        }
                    }
                    Text("macOS utun · 支持 AppFlow")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { store.preferences.tunEnabled },
                    set: { next in Task { await store.setTunEnabled(next) } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("系统代理")
                        .font(.system(size: 12.5, weight: .medium))
                    Text("127.0.0.1:\(store.preferences.mixedPort)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { store.preferences.systemProxyEnabled },
                    set: { next in Task { await store.setSystemProxyEnabled(next) } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    // MARK: - Telemetry Cards

    private var totalTrafficCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                MonochromeSymbolTile("chart.bar")
                Text("累计流量")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text(TrafficFormatter.bytes(store.totalTraffic.up + store.totalTraffic.down))
                .font(.system(size: 20, weight: .bold, design: .monospaced))
                .monospacedDigit()
            Text("↓ \(TrafficFormatter.bytes(store.totalTraffic.down))  ↑ \(TrafficFormatter.bytes(store.totalTraffic.up))")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 16, variant: .regular)
    }

    private var networkDetectionCard: some View {
        Button {
            Task { await store.detectPublicNetwork() }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    MonochromeSymbolTile("network")
                    Text("出口检测")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if store.isDetectingNetwork {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                Text(store.detectedPublicIP)
                    .font(.system(size: 17, weight: .bold, design: .monospaced))
                    .lineLimit(1)
                Text(store.detectedPublicCountry.isEmpty ? "点击检测 Cloudflare 出口" : store.detectedPublicCountry)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassCard(cornerRadius: 16, variant: .regular, interactive: true)
        }
        .buttonStyle(.plain)
        .help("点击重新检测出口 IP")
    }

    private var intranetIPCard: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(store.localIP, forType: .string)
            store.showToast("已复制内网 IP：\(store.localIP)")
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    MonochromeSymbolTile("wifi")
                    Text("内网地址")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Text(store.localIP)
                    .font(.system(size: 17, weight: .bold, design: .monospaced))
                    .lineLimit(1)
                Text("混合端口 \(store.preferences.mixedPort) · 点击复制")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassCard(cornerRadius: 16, variant: .regular, interactive: true)
        }
        .buttonStyle(.plain)
        .help("点击复制局域网 IP")
    }

    private var memoryInfoCard: some View {
        Button {
            Task { await store.requestMemoryGC() }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    MonochromeSymbolTile("memorychip")
                    Text("内核内存")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "sparkles")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Text(TrafficFormatter.bytes(Int64(store.memoryBytes)))
                    .font(.system(size: 17, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                Text("点击触发核心内存回收 (GC)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassCard(cornerRadius: 16, variant: .regular, interactive: true)
        }
        .buttonStyle(.plain)
        .help("点击释放 Go 核心闲置内存")
    }
}
