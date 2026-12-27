import SwiftUI

struct AppFlowView: View {
    @Bindable var state: AppState

    private var p: ThemePalette { state.palette }

    private var egressTargets: [String] {
        let chains = state.chainsForActiveProfile.map(\.groupName)
        let groups = state.proxyGroups.map(\.name).filter { $0 != chainAggregateGroupName }
        let nodes = state.baseNodes.prefix(6).map(\.name)
        var seen = Set<String>()
        var ordered: [String] = []
        for item in chains + groups + nodes + ["DIRECT"] {
            if !seen.contains(item) {
                seen.insert(item)
                ordered.append(item)
            }
        }
        return ordered
    }

    var body: some View {
        if state.appFlowEntries.isEmpty {
            VStack(spacing: 12) {
                TintedIconBadge(color: p.accent, systemName: "point.3.connected.trianglepath.dotted", isDark: p.isDark, size: 52)
                Text("正在扫描本机已安装的 macOS 应用…")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(p.ink1)
                Text("应用流可为指定 macOS 进程绑定独立代理组、单跳节点或链式代理。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(p.ink2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 80)
        } else {
            let currentIdx = state.appFlowEntries.indices.contains(state.selectedAppIndex) ? state.selectedAppIndex : 0
            let app = state.appFlowEntries[currentIdx]

            VStack(spacing: 14) {
                if !state.tunEnabled {
                    HStack(spacing: 10) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 13.5))
                            .foregroundStyle(p.accent)
                        Text("应用级分流（AppFlow）需要开启虚拟网卡 VIF 才能按 macOS 进程精准接管流量。")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink2)
                        Spacer()
                        Button {
                            state.setTunEnabled(true)
                        } label: {
                            HStack(spacing: 5) {
                                if state.isTogglingTun {
                                    ProgressView()
                                        .controlSize(.mini)
                                        .tint(.white)
                                }
                                Text(state.isTogglingTun ? "正在开启 VIF…" : "立即开启 VIF")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5.5)
                            .background(Capsule().fill(p.accent))
                        }
                        .buttonStyle(.plain)
                        .disabled(state.isTogglingTun)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(p.accent.opacity(p.isDark ? 0.14 : 0.08))
                            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(p.accent.opacity(0.28), lineWidth: 0.7))
                    )
                }

                HStack(spacing: 14) {
                    HStack(spacing: 12) {
                        AppIconSquare(bundlePath: app.bundlePath, monogram: app.monogram, accentHex: app.accentHex, size: 42)
                        VStack(alignment: .leading, spacing: 2.5) {
                            Text(app.name)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(p.ink1)
                                .lineLimit(1)
                            Text(app.bundleId)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(p.ink3)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(p.wellBackground))

                    VStack(spacing: 6) {
                        Text(app.isEnabled ? "VIF 分流规则已启用" : "未启用")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(app.isEnabled ? p.green : p.ink3)
                        OpticalFiberBridge(
                            color: app.isEnabled ? p.green : p.accent,
                            endpointColor: app.isEnabled ? p.green : p.accent,
                            active: app.isEnabled
                        )
                        .frame(width: 140)
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 2.5) {
                            Text("绑定出口")
                                .font(.system(size: 11.5))
                                .foregroundStyle(p.ink3)
                            Text(app.targetEgress)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(p.ink1)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text(app.trafficLabel)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(p.ink3)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(p.wellBackground))

                    Button {
                        state.toggleAppFlow(appIndex: currentIdx)
                    } label: {
                        Text(app.isEnabled ? "停止分流" : "启用分流")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(app.isEnabled ? p.red : p.accent))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .surfaceCard(palette: p, cornerRadius: 22)

                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("macOS 应用列表")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(p.ink1)
                            Spacer()
                            Text("\(state.appFlowEntries.count) 个已发现")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(p.ink3)
                        }
                        VStack(spacing: 4) {
                            ForEach(Array(state.appFlowEntries.enumerated()), id: \.element.id) { idx, item in
                                let sel = idx == currentIdx
                                Button {
                                    state.selectedAppIndex = idx
                                } label: {
                                    HStack(spacing: 11) {
                                        AppIconSquare(bundlePath: item.bundlePath, monogram: item.monogram, accentHex: item.accentHex, size: 32)
                                        VStack(alignment: .leading, spacing: 1.5) {
                                            Text(item.name).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(p.ink1).lineLimit(1)
                                            Text(item.targetEgress).font(.system(size: 11.5)).foregroundStyle(p.ink3).lineLimit(1)
                                        }
                                        Spacer()
                                        Circle().fill(item.isEnabled ? p.green : Color.gray.opacity(0.35)).frame(width: 8, height: 8)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(sel ? p.accent.opacity(p.isDark ? 0.16 : 0.09) : .clear))
                                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .surfaceCard(palette: p, cornerRadius: 20)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("绑定目标出口（支持链式代理与策略组）")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        VStack(spacing: 4) {
                            ForEach(egressTargets, id: \.self) { target in
                                let isBound = app.targetEgress == target
                                let isChain = state.chainsForActiveProfile.contains(where: { $0.groupName == target })
                                Button {
                                    state.bindAppFlow(appIndex: currentIdx, target: target)
                                } label: {
                                    HStack {
                                        HStack(spacing: 7) {
                                            if isBound {
                                                Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                                            }
                                            Text(target).font(.system(size: 12.5, weight: isBound ? .semibold : .medium))
                                        }
                                        .foregroundStyle(isBound ? p.accent : p.ink1)
                                        Spacer()
                                        Text(target == "DIRECT" ? "直连" : (isChain ? "链式代理" : "出口"))
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .foregroundStyle(isChain ? p.accent : p.ink3)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(isBound ? p.accent.opacity(p.isDark ? 0.16 : 0.09) : .clear))
                                    .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .surfaceCard(palette: p, cornerRadius: 20)
                }
            }
            .onAppear {
                state.refreshAppFlowNow()
            }
        }
    }
}
