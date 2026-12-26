import SwiftUI

struct ConnectionsView: View {
    @Bindable var state: AppState

    private var p: ThemePalette { state.palette }

    private var filteredConnections: [ActiveConnectionItem] {
        state.connections.filter { conn in
            let filterOK: Bool
            switch state.connectionFilter {
            case "链式流量": filterOK = conn.isChain
            case "直连": filterOK = conn.egress == "DIRECT"
            case "普通代理": filterOK = !conn.isChain && conn.egress != "DIRECT"
            default: filterOK = true
            }
            let query = state.connectionSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let searchOK = query.isEmpty
                || conn.host.lowercased().contains(query)
                || conn.processName.lowercased().contains(query)
                || conn.egress.lowercased().contains(query)
            return filterOK && searchOK
        }
    }

    private var selectedConnection: ActiveConnectionItem? {
        filteredConnections.first(where: { $0.id == state.selectedConnectionID }) ?? filteredConnections.first
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    ForEach(["全部", "链式流量", "普通代理", "直连"], id: \.self) { f in
                        let sel = state.connectionFilter == f
                        Button { state.connectionFilter = f } label: {
                            Text(f)
                                .font(.system(size: 12.5, weight: sel ? .semibold : .medium))
                                .foregroundStyle(sel ? p.accent : p.ink2)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6.5)
                                .background(
                                    Capsule()
                                        .fill(sel ? p.accent.opacity(p.isDark ? 0.20 : 0.11) : p.pillBackground)
                                        .overlay(Capsule().strokeBorder(sel ? p.accent.opacity(0.35) : p.cardBorder, lineWidth: 0.7))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(p.ink3)
                    TextField("搜索域名、进程或出口…", text: $state.connectionSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(p.ink1)
                        .frame(width: 190)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6.5)
                .background(Capsule().fill(p.pillBackground).overlay(Capsule().strokeBorder(p.cardBorder, lineWidth: 0.7)))

                Button { state.refreshConnectionsNow() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.clockwise").font(.system(size: 11.5, weight: .medium))
                        Text("刷新")
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(p.ink2)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6.5)
                    .surfaceCard(palette: p, cornerRadius: 16)
                }
                .buttonStyle(.plain)

                Button { state.closeAllIdleConnections() } label: {
                    Text("清理连接")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.ink2)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6.5)
                        .surfaceCard(palette: p, cornerRadius: 16)
                }
                .buttonStyle(.plain)
            }

            if filteredConnections.isEmpty {
                VStack(spacing: 10) {
                    TintedIconBadge(color: p.accent, systemName: "waveform.path.ecg", isDark: p.isDark, size: 50)
                    Text(state.coreConnected ? "当前无活跃连接" : "未连接代理内核")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Text(state.coreConnected ? "当有网络请求经过代理隧道时，连接记录会实时显示在这里。" : "挂载并启动 QuanClashCore 后可实时查看与管理活跃 TCP/UDP 连接。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(p.ink2)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 72)
                .surfaceCard(palette: p, cornerRadius: 20)
            } else {
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredConnections.enumerated()), id: \.element.id) { idx, conn in
                            let isSelected = selectedConnection?.id == conn.id
                            Button { state.selectedConnectionID = conn.id } label: {
                                HStack(spacing: 12) {
                                    AppIconSquare(bundlePath: "", monogram: conn.monogram, accentHex: conn.accentHex, size: 34)
                                    VStack(alignment: .leading, spacing: 2.5) {
                                        Text(conn.host).font(.system(size: 13, weight: .semibold)).foregroundStyle(p.ink1).lineLimit(1)
                                        Text("\(conn.processName) · \(conn.matchedRule)").font(.system(size: 11.5, design: .monospaced)).foregroundStyle(p.ink3).lineLimit(1)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2.5) {
                                        Text(conn.egress).font(.system(size: 12, weight: .semibold)).foregroundStyle(conn.isChain ? p.accent : (conn.egress == "DIRECT" ? p.green : p.blue))
                                        Text("↓ \(conn.downloadLabel)").font(.system(size: 11.5, design: .monospaced)).foregroundStyle(p.ink3)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(isSelected ? p.accent.opacity(p.isDark ? 0.14 : 0.07) : .clear)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if idx < filteredConnections.count - 1 {
                                Rectangle().fill(p.hairline).frame(height: 0.6)
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .surfaceCard(palette: p, cornerRadius: 20)
                    .frame(maxWidth: .infinity)

                    if let cur = selectedConnection {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 12) {
                                AppIconSquare(bundlePath: "", monogram: cur.monogram, accentHex: cur.accentHex, size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(cur.processName).font(.system(size: 14, weight: .bold)).foregroundStyle(p.ink1)
                                    Text(cur.protocolLabel).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(p.ink3)
                                }
                            }
                            .padding(.bottom, 10)
                            .overlay(alignment: .bottom) { Rectangle().fill(p.hairline).frame(height: 0.6) }

                            VStack(spacing: 11) {
                                inspectorRow("目标主机", value: cur.host)
                                inspectorRow("远端地址", value: cur.remoteAddress)
                                inspectorRow("命中规则", value: cur.matchedRule)
                                inspectorRow("出口路由", value: cur.egress, valueColor: cur.isChain ? p.accent : p.green)
                                inspectorRow("上 / 下行", value: "↑ \(cur.uploadLabel) / ↓ \(cur.downloadLabel)")
                            }

                            Spacer(minLength: 8)

                            Button { state.closeConnection(id: cur.id) } label: {
                                Text("断开此连接")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(p.red)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.red.opacity(p.isDark ? 0.18 : 0.10)))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(18)
                        .frame(width: 290)
                        .surfaceCard(palette: p, cornerRadius: 20)
                    }
                }
            }
        }
        .onAppear {
            state.refreshConnectionsNow()
        }
    }

    private func inspectorRow(_ label: String, value: String, valueColor: Color? = nil) -> some View {
        HStack(spacing: 8) {
            Text(label).font(.system(size: 12)).foregroundStyle(p.ink3)
            Spacer()
            Text(value).font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(valueColor ?? p.ink1).lineLimit(1)
        }
    }
}
