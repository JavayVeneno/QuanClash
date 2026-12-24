import QuanClashCoreKit
import SwiftUI

public struct MainShellView: View {
    @Bindable var store: AppStore
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 196, ideal: 220, max: 256)
        } detail: {
            detailContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle(store.selectedDestination.title)
                .toolbar {
                    toolbarItems
                }
        }
        .navigationSplitViewStyle(.balanced)
        .sheet(isPresented: $store.showCommandPalette) {
            CommandPaletteView(store: store)
        }
        .sheet(item: qualityNodeBinding) { wrapper in
            NodeQualitySheet(store: store, proxyName: wrapper.id)
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                toastBanner(toast)
                    .padding(.bottom, 18)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.85), value: store.toast)
    }

    private var qualityNodeBinding: Binding<IdentifiedString?> {
        Binding(
            get: { store.inspectingQualityNode.map(IdentifiedString.init) },
            set: { if $0 == nil { store.inspectingQualityNode = nil } }
        )
    }

    // MARK: - Native Tahoe Floating Sidebar

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            List(selection: Binding<SidebarDestination?>(
                get: { store.selectedDestination },
                set: { if let v = $0 { store.selectedDestination = v } }
            )) {
                Section("主要") {
                    ForEach(SidebarDestination.primaryItems) { dest in
                        sidebarRow(dest)
                            .tag(dest)
                    }
                }
                Section("系统") {
                    ForEach(SidebarDestination.systemItems) { dest in
                        sidebarRow(dest)
                            .tag(dest)
                    }
                }
            }
            .listStyle(.sidebar)

            // Bottom-left Live Mode Switcher Pill (clean native placement, never hanging top-center)
            sidebarBottomModePill
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
        }
    }

    private func sidebarRow(_ dest: SidebarDestination) -> some View {
        HStack(spacing: 8) {
            Label(dest.title, systemImage: dest.systemImage)
            Spacer(minLength: 4)
            if dest == .connections && !store.connections.isEmpty {
                Text("\(store.connections.count)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            } else if dest == .appFlow && store.appFlowRules.contains(where: \.enabled) {
                Circle()
                    .fill(store.appFlowCoreActive ? Color.green : Color.orange)
                    .frame(width: 6, height: 6)
            }
        }
    }

    private var sidebarBottomModePill: some View {
        Menu {
            ForEach(OutboundMode.allCases) { mode in
                Button {
                    Task { await store.setOutboundMode(mode) }
                } label: {
                    Label(
                        mode.displayName,
                        systemImage: store.preferences.outboundMode == mode ? "checkmark" : mode.systemImage
                    )
                }
            }
            Divider()
            Button(store.coreStatus == .connected ? "停止代理核心" : "启动代理核心") {
                Task { await store.toggleCore() }
            }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(GlassTheme.statusColor(store.coreStatus))
                    .frame(width: 7, height: 7)
                Text(store.preferences.outboundMode.displayName)
                    .font(.system(size: 12, weight: .semibold))
                Spacer(minLength: 4)
                Text(TrafficFormatter.speed(store.currentSpeed.down))
                    .font(.system(size: 10.5, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .liquidGlassCard(cornerRadius: 10, variant: .clear, interactive: true)
        }
        .buttonStyle(.plain)
        .help("切换出站模式（规则 / 全局 / 直连）")
    }

    // MARK: - Unified macOS 26 Toolbar

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                store.toggleWindowPin()
            } label: {
                Image(systemName: store.isWindowPinned ? "pin.fill" : "pin")
            }
            .help(store.isWindowPinned ? "取消窗口置顶" : "窗口置顶")

            GlassContainer(spacing: 4) {
                HStack(spacing: 2) {
                    Button {
                        store.selectedDestination = .proxies
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(GlassTheme.statusColor(store.coreStatus))
                                .frame(width: 7, height: 7)
                            Text(liveNodeSummary)
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .monospacedDigit()
                                .lineLimit(1)
                                .frame(maxWidth: 180, alignment: .leading)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .help("前往代理节点")

                    Divider()
                        .frame(height: 14)

                    Button {
                        store.showCommandPalette = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 11, weight: .medium))
                            Text("⌘K")
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        }
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .help("打开命令面板 (⌘K)")
                }
                .padding(.horizontal, 3)
                .liquidGlassCapsule(variant: .regular, interactive: true)
            }
        }
    }

    private var liveNodeSummary: String {
        guard store.coreStatus == .connected else {
            return store.coreStatus.label
        }
        let name = store.currentNodeName
        if let delay = store.currentNodeDelay, delay > 0 {
            return "\(name) · \(delay)ms"
        }
        return name
    }

    // MARK: - Detail Router

    @ViewBuilder
    private var detailContent: some View {
        switch store.selectedDestination {
        case .dashboard:
            DashboardView(store: store)
        case .proxies:
            ProxiesView(store: store)
        case .chains:
            ProxyChainsView(store: store)
        case .appFlow:
            AppFlowView(store: store)
        case .profiles:
            ProfilesView(store: store)
        case .connections:
            ConnectionsView(store: store)
        case .logs:
            LogsView(store: store)
        case .settings:
            SettingsView(store: store)
        }
    }

    private func toastBanner(_ toast: ToastMessage) -> some View {
        HStack(spacing: 8) {
            Image(systemName: toast.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(toast.isError ? .red : .green)
            Text(toast.text)
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .liquidGlassCapsule(variant: toast.isError ? .tinted(.red) : .regular)
        .shadow(color: .black.opacity(0.14), radius: 12, y: 4)
    }
}

private struct IdentifiedString: Identifiable {
    let id: String
}
