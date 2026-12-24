import QuanClashCoreKit
import SwiftUI

public struct NodeQualitySheet: View {
    @Bindable var store: AppStore
    public let proxyName: String
    @Environment(\.dismiss) private var dismiss

    public init(store: AppStore, proxyName: String) {
        self.store = store
        self.proxyName = proxyName
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                MonochromeSymbolTile("checkmark.shield", size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("节点质量检测")
                        .font(.system(size: 16, weight: .bold))
                    Text(proxyName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                }
                .liquidGlassButton()
            }

            Divider()

            if store.isProbingQuality && store.nodeQualities[proxyName] == nil {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("正在通过 Cloudflare & IPPure 检测出口质量…")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
            } else if let result = store.nodeQualities[proxyName] {
                VStack(spacing: 10) {
                    metricRow(title: "Cloudflare 出口 IP", value: result.network.egressIp ?? "不可用", mono: true)
                    metricRow(
                        title: "归属地 / 节点",
                        value: [result.network.country, result.network.colo]
                            .compactMap { $0 }
                            .filter { !$0.isEmpty }
                            .joined(separator: " · ")
                            .nonEmptyOr("—")
                    )
                    if let ttfb = result.network.ttfbMs {
                        metricRow(title: "首字节延迟 (TTFB)", value: "\(ttfb) ms", mono: true)
                    }
                    Divider()
                    metricRow(
                        title: "IPPure 风险指数",
                        value: result.quality.riskScore.map { "\($0) / 100" } ?? (result.quality.reason ?? "不可用"),
                        mono: true,
                        tint: riskColor(result.quality.riskScore)
                    )
                    metricRow(
                        title: "IP 属性",
                        value: result.quality.isResidential == true
                            ? "原生住宅 IP"
                            : (result.quality.isResidential == false ? "数据中心 / 广播 IP" : "未知")
                    )
                }
                .padding(14)
                .liquidGlassCard(cornerRadius: 14, variant: .clear)
            } else {
                Text("点击下方按钮发起节点出口与纯净度检测。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 16)
            }

            HStack {
                if let sampled = store.nodeQualities[proxyName]?.sampledAt {
                    Text("采样时间：\(sampled)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                Spacer()
                Button {
                    Task { await store.probeNodeQuality(proxyName) }
                } label: {
                    HStack(spacing: 6) {
                        if store.isProbingQuality {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text("重新检测")
                    }
                }
                .liquidGlassButton(prominent: true)
                .disabled(store.isProbingQuality)
            }
        }
        .padding(20)
        .frame(width: 430)
        .liquidGlassCard(cornerRadius: 20, variant: .regular)
    }

    private func metricRow(title: String, value: String, mono: Bool = false, tint: Color = .primary) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(mono ? .system(size: 12.5, weight: .semibold, design: .monospaced) : .system(size: 12.5, weight: .semibold))
                .foregroundStyle(tint)
        }
    }

    private func riskColor(_ score: Int?) -> Color {
        guard let score else { return .secondary }
        if score < 35 { return .green }
        if score < 70 { return .orange }
        return .red
    }
}

private extension String {
    func nonEmptyOr(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}
