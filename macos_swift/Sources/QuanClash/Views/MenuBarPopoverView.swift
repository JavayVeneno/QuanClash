import SwiftUI

struct MenuBarPopoverView: View {
    @Bindable var state: AppState
    var onOpenMainWindow: () -> Void
    var onQuit: () -> Void

    private var p: ThemePalette { state.palette }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                HStack(spacing: 8) {
                    QuanClashBrandIcon(accent: p.accent, size: 26)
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

            // Outbound Mode Segmented
            HStack(spacing: 4) {
                ForEach(OutboundMode.allCases) { mode in
                    let act = state.outboundMode == mode
                    Button {
                        state.setOutboundMode(mode)
                    } label: {
                        Text(mode.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(act ? p.accent : p.ink2)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6.5)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(act ? p.thumbBackground : .clear))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3.5)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.wellBackground))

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
                    MachinedSwitch(isOn: $state.tunEnabled) { state.setTunEnabled($0) }
                        .scaleEffect(0.88)
                }
            }

            Rectangle().fill(p.hairline).frame(height: 0.6)

            // Active Exit Summary
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("当前出口")
                        .font(.system(size: 11))
                        .foregroundStyle(p.ink3)
                    Text(state.currentActiveNodeName.isEmpty ? "未选择" : state.currentActiveNodeName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                        .lineLimit(1)
                }
                Spacer()
                Text(state.currentActiveNodeDelayMs.map { "\($0) ms" } ?? "—")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(p.green)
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
        .frame(width: 296)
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
