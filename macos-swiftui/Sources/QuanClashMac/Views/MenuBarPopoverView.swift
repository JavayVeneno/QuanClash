import AppKit
import QuanClashCoreKit
import SwiftUI

public struct MenuBarPopoverView: View {
    @Bindable var store: AppStore
    @Environment(\.openWindow) private var openWindow
    @Namespace private var modeNS

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack(spacing: 8) {
                Circle()
                    .fill(GlassTheme.statusColor(store.coreStatus))
                    .frame(width: 8, height: 8)
                Text("QuanClash")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("↓ \(TrafficFormatter.speed(store.currentSpeed.down))")
                    .font(.system(size: 11, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            // Primary Start / Stop CTA
            Button {
                Task { await store.toggleCore() }
            } label: {
                HStack {
                    Image(systemName: store.coreStatus == .connected ? "stop.circle.fill" : "play.circle.fill")
                    Text(store.coreStatus == .connected ? "断开代理 · \(store.currentNodeName)" : "启动 QuanClash 核心")
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            .liquidGlassButton(prominent: true)
            .tint(store.coreStatus == .connected ? .green : .accentColor)

            // Outbound Mode Glass Segmented Strip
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
                                .padding(.vertical, 5)
                                .background {
                                    if selected {
                                        Capsule()
                                            .fill(Color.accentColor.opacity(0.2))
                                            .liquidGlassID("popoverMode", in: modeNS)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .liquidGlassCapsule(variant: .clear, interactive: true)
            }

            // Quick Toggles
            VStack(spacing: 8) {
                HStack {
                    Label("虚拟网卡 (TUN)", systemImage: "shield.lefthalf.filled")
                        .font(.system(size: 12.5))
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.preferences.tunEnabled },
                        set: { v in Task { await store.setTunEnabled(v) } }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }

                HStack {
                    Label("系统代理", systemImage: "network")
                        .font(.system(size: 12.5))
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { store.preferences.systemProxyEnabled },
                        set: { v in Task { await store.setSystemProxyEnabled(v) } }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }
            .padding(10)
            .liquidGlassCard(cornerRadius: 12, variant: .clear)

            // Quick Node Selector (Primary Group)
            if let group = store.primaryGroup, !group.all.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(group.name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            Task { await store.testGroupDelays(group) }
                        } label: {
                            Label("测速", systemImage: "bolt")
                                .font(.caption)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }

                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(group.all.prefix(12), id: \.self) { name in
                                let active = group.now == name
                                Button {
                                    Task { await store.selectProxy(groupName: group.name, proxyName: name) }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 11))
                                            .foregroundStyle(active ? Color.accentColor : Color.secondary.opacity(0.45))
                                        Text(name)
                                            .font(.system(size: 12, weight: active ? .semibold : .regular))
                                            .lineLimit(1)
                                        Spacer()
                                        Text(GlassTheme.delayText(store.delays[name]))
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(GlassTheme.delayColor(store.delays[name]))
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(
                                        active ? Color.accentColor.opacity(0.12) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 8)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 160)
                }
            }

            Divider()

            // Footer actions
            HStack {
                Button {
                    openWindow(id: "main")
                    NSApplication.shared.activate(ignoringOtherApps: true)
                } label: {
                    Label("打开主窗口", systemImage: "macwindow")
                        .font(.system(size: 12))
                }
                .liquidGlassButton()

                Spacer()

                Button(role: .destructive) {
                    Task {
                        await store.stopCore()
                        NSApplication.shared.terminate(nil)
                    }
                } label: {
                    Label("退出", systemImage: "power")
                        .font(.system(size: 12))
                }
                .liquidGlassButton()
            }
        }
        .padding(14)
        .frame(width: 332)
    }
}
