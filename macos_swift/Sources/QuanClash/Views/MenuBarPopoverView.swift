import SwiftUI

struct MenuBarPopoverView: View {
    @Bindable var state: AppState
    var onOpenMainWindow: () -> Void
    var onQuit: () -> Void

    @State private var showNodePicker: Bool = false
    @State private var pickerGroupName: String = ""
    @Namespace private var popoverGroupNS

    private var p: ThemePalette { state.palette }

    private var selectableGroups: [ProxyGroupItem] {
        state.proxyGroups.filter { $0.type == .selector && $0.name != "GLOBAL" }
    }

    private var activePickerGroup: ProxyGroupItem? {
        if let exact = selectableGroups.first(where: { $0.name == pickerGroupName }) {
            return exact
        }
        if let primary = state.primarySelectorGroup, primary.type == .selector {
            return primary
        }
        return selectableGroups.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                HStack(spacing: 8) {
                    QuanClashBrandIcon(accent: p.accent, accentHex: p.accentHex, size: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("QuanClash")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(p.ink1)
                        Text(state.isServiceRunning ? state.menuBarSpeedText : "已暂停")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(p.ink3)
                    }
                }
                Spacer()
                Button {
                    state.toggleServiceRunning()
                } label: {
                    Text(state.isServiceRunning ? "运行中" : "已暂停")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(state.isServiceRunning ? p.green : p.ink3)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(Capsule().fill((state.isServiceRunning ? p.green : Color.gray).opacity(0.14)))
                }
                .buttonStyle(.plain)
            }

            // Outbound Mode Segmented — Frosted Lens + Spotlight Beam
            FluidSegmentedControl(
                items: OutboundMode.allCases,
                selection: state.outboundMode,
                palette: p,
                style: .regular,
                isEqualWidth: true,
                title: \.title
            ) { mode in
                state.setOutboundMode(mode)
            }

            // Quick Switches
            VStack(spacing: 10) {
                HStack {
                    Text("系统代理 (\(state.mixedPort))")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(p.ink1)
                    Spacer()
                    MachinedSwitch(isOn: $state.systemProxyEnabled) { state.setSystemProxy($0) }
                        .scaleEffect(0.88)
                }
                HStack {
                    Text("虚拟网卡 VIF (utun)")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(p.ink1)
                    Spacer()
                    if state.isTogglingTun {
                        ProgressView().controlSize(.mini).frame(width: 38, height: 22)
                    } else {
                        MachinedSwitch(isOn: $state.tunEnabled) { state.setTunEnabled($0) }
                            .scaleEffect(0.88)
                    }
                }
            }

            Rectangle().fill(p.hairline).frame(height: 0.6)

            // Active Exit Summary + Quick Inline Node Switcher
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                        if !showNodePicker, pickerGroupName.isEmpty {
                            pickerGroupName = state.primarySelectorGroup?.name ?? selectableGroups.first?.name ?? ""
                        }
                        showNodePicker.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(activePickerGroup.map { "当前出口 · \($0.name)" } ?? "当前出口")
                                .font(.system(size: 11))
                                .foregroundStyle(p.ink3)
                                .lineLimit(1)
                            Text(state.currentActiveNodeName.isEmpty ? "未选择" : state.currentActiveNodeName)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(p.ink1)
                                .lineLimit(1)
                        }
                        Spacer()
                        if let ms = state.currentActiveNodeDelayMs {
                            Text("\(ms) ms")
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(ms < 120 ? p.green : p.orange)
                        }
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(p.ink3)
                            .rotationEffect(.degrees(showNodePicker ? 180 : 0))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(p.wellBackground)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if showNodePicker {
                    if let group = activePickerGroup {
                        VStack(alignment: .leading, spacing: 7) {
                            // Group switcher pills (when multiple selector groups exist)
                            if selectableGroups.count > 1 {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 5) {
                                        ForEach(selectableGroups, id: \.name) { g in
                                            let sel = g.name == group.name
                                            Button {
                                                withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
                                                    pickerGroupName = g.name
                                                }
                                            } label: {
                                                Text(g.name)
                                                    .font(.system(size: 11, weight: sel ? .semibold : .medium))
                                                    .foregroundStyle(sel ? p.accent : p.ink2)
                                                    .padding(.horizontal, 9)
                                                    .padding(.vertical, 4.5)
                                                    .background {
                                                        if sel {
                                                            FluidRefractiveLens(
                                                                palette: p,
                                                                cornerRadius: 999,
                                                                spotlightWidth: 14,
                                                                spotlightHeight: 1.8,
                                                                spotlightEdge: .top
                                                            )
                                                            .matchedGeometryEffect(id: "popoverGroupLens", in: popoverGroupNS)
                                                        } else {
                                                            Capsule().fill(p.wellBackground)
                                                        }
                                                    }
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.vertical, 2)
                                }
                            }

                            // Node list with one-click switch & latency badges
                            let selectedNow = state.selectedNodeName(inGroup: group.name) ?? group.now
                            ScrollView(.vertical, showsIndicators: true) {
                                LazyVStack(spacing: 3) {
                                    ForEach(group.memberNames, id: \.self) { member in
                                        let isSel = (selectedNow == member)
                                        let delay = state.nodeDelays[member]
                                        Button {
                                            state.selectProxy(groupName: group.name, nodeName: member)
                                        } label: {
                                            HStack(spacing: 7) {
                                                Image(systemName: isSel ? "checkmark.circle.fill" : "circle")
                                                    .font(.system(size: 11.5, weight: .semibold))
                                                    .foregroundStyle(isSel ? p.accent : p.ink3.opacity(0.45))
                                                Text(member)
                                                    .font(.system(size: 12, weight: isSel ? .semibold : .regular))
                                                    .foregroundStyle(isSel ? p.accent : p.ink1)
                                                    .lineLimit(1)
                                                Spacer(minLength: 4)
                                                if let delay {
                                                    if delay > 0 {
                                                        Text("\(delay) ms")
                                                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                                            .foregroundStyle(delay < 120 ? p.green : (delay < 260 ? p.orange : p.red))
                                                    } else if delay == 0 {
                                                        ProgressView().controlSize(.mini)
                                                    } else {
                                                        Text("超时")
                                                            .font(.system(size: 10.5, weight: .medium))
                                                            .foregroundStyle(p.red)
                                                    }
                                                }
                                            }
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 6)
                                            .background(
                                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                    .fill(isSel ? p.accent.opacity(p.isDark ? 0.18 : 0.10) : .clear)
                                            )
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .frame(maxHeight: 204)
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    } else {
                        Text("尚未导入配置或暂无可切换节点")
                            .font(.system(size: 11.5))
                            .foregroundStyle(p.ink3)
                            .padding(.vertical, 4)
                    }
                }
            }

            // Footer Actions
            HStack(spacing: 8) {
                Button(action: onOpenMainWindow) {
                    Text("打开主窗口")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7.5)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.accent))
                }
                .buttonStyle(.plain)

                Button(action: onQuit) {
                    Text("退出")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.ink2)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7.5)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.wellBackground))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 312)
        .animation(.spring(response: 0.28, dampingFraction: 0.85), value: showNodePicker)
        .background(
            ZStack {
                VisualEffectBackdrop(material: .popover, blendingMode: .behindWindow, isDark: p.isDark)
                p.isDark ? Color(hex: "#141621").opacity(0.75) : Color.white.opacity(0.76)
                RadialGradient(
                    colors: [p.accent.opacity(p.isDark ? 0.16 : 0.10), .clear],
                    center: UnitPoint(x: 0.12, y: 0.08),
                    startRadius: 8,
                    endRadius: 220
                )
            }
        )
        .preferredColorScheme(state.themeMode.preferredColorScheme)
    }
}
