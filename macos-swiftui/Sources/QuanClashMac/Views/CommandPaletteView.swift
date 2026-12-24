import QuanClashCoreKit
import SwiftUI

private struct PaletteActionItem: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let shortcut: String?
    let perform: () -> Void
}

public struct CommandPaletteView: View {
    @Bindable var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var inputFocused: Bool

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("搜索页面、代理节点、模式或快捷操作…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($inputFocused)
                    .onSubmit {
                        if let first = filteredItems.first {
                            first.perform()
                            dismiss()
                        }
                    }
                Button("ESC") { dismiss() }
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            Divider()

            ScrollView {
                LazyVStack(spacing: 4) {
                    if filteredItems.isEmpty {
                        ContentUnavailableView(
                            "没有匹配项",
                            systemImage: "magnifyingglass",
                            description: Text("尝试输入节点名称、规则/全局、TUN 或页面名称")
                        )
                        .padding(.vertical, 40)
                    } else {
                        ForEach(filteredItems) { item in
                            Button {
                                item.perform()
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: item.systemImage)
                                        .font(.system(size: 13.5, weight: .medium))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 22)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.title)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(.primary)
                                        Text(item.subtitle)
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if let sc = item.shortcut {
                                        Text(sc)
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .contentShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(8)
            }
        }
        .frame(width: 540, height: 390)
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
        .onAppear { inputFocused = true }
    }

    private var allItems: [PaletteActionItem] {
        var list: [PaletteActionItem] = [
            PaletteActionItem(
                id: "core-toggle",
                title: store.coreStatus == .connected ? "停止代理核心" : "启动代理核心",
                subtitle: "核心状态：\(store.coreStatus.label)",
                systemImage: "power",
                shortcut: "⇧⌘S"
            ) {
                Task { await store.toggleCore() }
            },
            PaletteActionItem(
                id: "tun-toggle",
                title: store.preferences.tunEnabled ? "关闭虚拟网卡 (TUN)" : "开启虚拟网卡 (TUN)",
                subtitle: "macOS utun 透明代理与 AppFlow",
                systemImage: "shield.lefthalf.filled",
                shortcut: "⇧⌘T"
            ) {
                Task { await store.setTunEnabled(!store.preferences.tunEnabled) }
            },
            PaletteActionItem(
                id: "sysproxy-toggle",
                title: store.preferences.systemProxyEnabled ? "关闭系统代理" : "开启系统代理",
                subtitle: "127.0.0.1:\(store.preferences.mixedPort)",
                systemImage: "network",
                shortcut: "⇧⌘P"
            ) {
                Task { await store.setSystemProxyEnabled(!store.preferences.systemProxyEnabled) }
            },
            PaletteActionItem(
                id: "pin-toggle",
                title: store.isWindowPinned ? "取消窗口置顶" : "窗口置顶",
                subtitle: "保持主窗口位于其他应用上方",
                systemImage: store.isWindowPinned ? "pin.slash" : "pin",
                shortcut: nil
            ) {
                store.toggleWindowPin()
            },
            PaletteActionItem(
                id: "reload-config",
                title: "重载当前配置",
                subtitle: store.activeProfile?.name ?? "config.yaml",
                systemImage: "arrow.clockwise",
                shortcut: "⇧⌘R"
            ) {
                Task { await store.reloadConfig() }
            },
        ]

        for mode in OutboundMode.allCases {
            list.append(
                PaletteActionItem(
                    id: "mode-\(mode.rawValue)",
                    title: "切换至「\(mode.displayName)」出站模式",
                    subtitle: "Outbound Mode",
                    systemImage: mode.systemImage,
                    shortcut: nil
                ) {
                    Task { await store.setOutboundMode(mode) }
                }
            )
        }

        for dest in SidebarDestination.allCases {
            list.append(
                PaletteActionItem(
                    id: "nav-\(dest.rawValue)",
                    title: "前往 \(dest.title)",
                    subtitle: "页面导航",
                    systemImage: dest.systemImage,
                    shortcut: dest.shortcutKey.map { "⌘\($0)" }
                ) {
                    store.selectedDestination = dest
                }
            )
        }

        if let group = store.primaryGroup {
            for nodeName in group.all.prefix(40) {
                let delay = store.delays[nodeName]
                list.append(
                    PaletteActionItem(
                        id: "node-\(group.name)-\(nodeName)",
                        title: nodeName,
                        subtitle: "切换至节点（\(group.name) · \(GlassTheme.delayText(delay))）",
                        systemImage: group.now == nodeName ? "checkmark.circle.fill" : "globe",
                        shortcut: nil
                    ) {
                        Task { await store.selectProxy(groupName: group.name, proxyName: nodeName) }
                    }
                )
            }
        }

        return list
    }

    private var filteredItems: [PaletteActionItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return Array(allItems.prefix(20)) }
        return allItems.filter {
            $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q)
        }
    }
}
