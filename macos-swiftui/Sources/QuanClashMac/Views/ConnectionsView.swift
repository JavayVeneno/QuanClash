import QuanClashCoreKit
import SwiftUI

public struct ConnectionsView: View {
    @Bindable var store: AppStore
    @State private var tab = 0
    @State private var query = ""

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 12) {
            GlassContainer(spacing: 10) {
                HStack(spacing: 10) {
                    Picker("", selection: $tab) {
                        Text("活跃连接 (\(store.connections.count))").tag(0)
                        Text("请求历史 (\(store.requests.count))").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 240)

                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        TextField("过滤域名、进程或规则…", text: $query)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                        if !query.isEmpty {
                            Button { query = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .frame(maxWidth: 260)
                    .liquidGlassCapsule(variant: .clear, interactive: true)

                    Spacer()

                    if tab == 0 {
                        Button {
                            Task { await store.refreshConnections() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .liquidGlassButton()
                        .help("刷新连接列表")

                        Button(role: .destructive) {
                            Task { await store.closeAllConnections() }
                        } label: {
                            Label("断开全部", systemImage: "xmark.circle")
                                .font(.system(size: 12))
                        }
                        .liquidGlassButton()
                        .disabled(store.connections.isEmpty)
                    } else {
                        Button {
                            store.requests.removeAll()
                        } label: {
                            Label("清空记录", systemImage: "trash")
                                .font(.system(size: 12))
                        }
                        .liquidGlassButton()
                        .disabled(store.requests.isEmpty)
                    }
                }
            }

            if displayedItems.isEmpty {
                ContentUnavailableView(
                    tab == 0 ? "暂无活跃连接" : "暂无请求记录",
                    systemImage: "arrow.left.arrow.right",
                    description: Text(store.coreStatus == .connected ? "当前没有匹配的网络连接" : "启动代理核心后将实时监控流量连接")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(displayedItems) { item in
                            connectionRow(item, allowClose: tab == 0)
                        }
                    }
                    .padding(.bottom, 16)
                }
            }
        }
        .padding(20)
        .onAppear {
            Task { await store.refreshConnections() }
        }
    }

    private var displayedItems: [ConnectionTracker] {
        let base = tab == 0 ? store.connections : store.requests
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter { item in
            item.metadata.displayHost.lowercased().contains(q)
                || (item.metadata.process?.lowercased().contains(q) ?? false)
                || item.outboundSummary.lowercased().contains(q)
                || (item.rule?.lowercased().contains(q) ?? false)
        }
    }

    private func connectionRow(_ item: ConnectionTracker, allowClose: Bool) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.metadata.displayHost)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .lineLimit(1)
                    if let net = item.metadata.network?.uppercased() {
                        Text(net)
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 4))
                    }
                }
                HStack(spacing: 8) {
                    if let process = item.metadata.process, !process.isEmpty {
                        Label(process, systemImage: "app")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let rule = item.rule, !rule.isEmpty {
                        Text("\(rule)\(item.rulePayload.map { "(\($0))" } ?? "")")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(item.outboundSummary.isEmpty ? "DIRECT" : item.outboundSummary)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                    .lineLimit(1)
                Text("↓ \(TrafficFormatter.bytes(item.download))  ↑ \(TrafficFormatter.bytes(item.upload))")
                    .font(.system(size: 10.5, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            if allowClose {
                Button {
                    Task { await store.closeConnection(item.id) }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("断开此连接")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlassCard(cornerRadius: 12, variant: .clear)
    }
}
