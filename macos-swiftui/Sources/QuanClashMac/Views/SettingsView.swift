import AppKit
import QuanClashCoreKit
import SwiftUI

private enum SettingsSectionTab: String, CaseIterable, Identifiable {
    case general = "常规"
    case network = "网络与代理"
    case core = "核心引擎"
    case about = "关于"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .network: return "network"
        case .core: return "cpu"
        case .about: return "info.circle"
        }
    }
}

public struct SettingsView: View {
    @Bindable var store: AppStore
    @State private var selectedTab: SettingsSectionTab = .general
    @State private var portInput: String = ""
    @State private var testURLInput: String = ""
    @Namespace private var tabNS

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 16) {
            // Centered Liquid Glass Section Switcher
            GlassContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(SettingsSectionTab.allCases) { tab in
                        let active = selectedTab == tab
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                selectedTab = tab
                            }
                        } label: {
                            Label(tab.rawValue, systemImage: tab.icon)
                                .font(.system(size: 12.5, weight: active ? .semibold : .medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .liquidGlassCapsule(
                                    variant: active ? .tinted(.accentColor) : .clear,
                                    interactive: true
                                )
                                .liquidGlassID("settings-\(tab.rawValue)", in: tabNS)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            ScrollView {
                VStack(spacing: 14) {
                    switch selectedTab {
                    case .general:
                        generalSection
                    case .network:
                        networkSection
                    case .core:
                        coreSection
                    case .about:
                        aboutSection
                    }
                }
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 24)
            }
        }
        .padding(20)
        .onAppear {
            portInput = "\(store.preferences.mixedPort)"
            testURLInput = store.preferences.testURL
            store.refreshEnvironmentInfo()
        }
    }

    // MARK: - General

    private var generalSection: some View {
        VStack(spacing: 0) {
            settingsRow(icon: "circle.lefthalf.filled", title: "外观模式", subtitle: "跟随 macOS 系统浅色/深色主题或手动指定") {
                Picker("", selection: Binding(
                    get: { store.preferences.appearance },
                    set: { v in Task { await store.updatePreferences { $0.appearance = v } } }
                )) {
                    ForEach(AppAppearance.allCases) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 210)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "sunrise", title: "开机自动启动", subtitle: "通过 macOS SMAppService 登录项启动 QuanClash") {
                Toggle("", isOn: Binding(
                    get: { store.preferences.launchAtLogin },
                    set: { v in Task { await store.updatePreferences { $0.launchAtLogin = v } } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "play.circle", title: "打开应用自动启动内核", subtitle: "启动 QuanClash 时自动连接 Mihomo 核心") {
                Toggle("", isOn: Binding(
                    get: { store.preferences.autoStartCore },
                    set: { v in Task { await store.updatePreferences { $0.autoStartCore = v } } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "bolt", title: "默认延迟测速 URL", subtitle: "节点延迟检测请求的目标地址") {
                HStack(spacing: 6) {
                    TextField("https://www.gstatic.com/generate_204", text: $testURLInput)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 260)
                    Button("保存") {
                        let cleaned = testURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleaned.isEmpty else { return }
                        Task {
                            await store.updatePreferences { $0.testURL = cleaned }
                            store.showToast("已更新测速 URL")
                        }
                    }
                    .liquidGlassButton()
                }
            }
        }
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    // MARK: - Network

    private var networkSection: some View {
        VStack(spacing: 0) {
            settingsRow(icon: "number", title: "混合监听端口 (Mixed Port)", subtitle: "同时支持 HTTP 与 SOCKS5 代理入站") {
                HStack(spacing: 6) {
                    TextField("7890", text: $portInput)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12.5, design: .monospaced))
                        .frame(width: 84)
                    Button("应用") {
                        if let port = Int(portInput), (1024...65535).contains(port) {
                            Task {
                                await store.updatePreferences { $0.mixedPort = port }
                                store.showToast("端口已更新为 \(port)")
                            }
                        } else {
                            store.showToast("端口号范围应为 1024–65535", isError: true)
                        }
                    }
                    .liquidGlassButton()
                }
            }
            Divider().opacity(0.45)

            settingsRow(icon: "wifi.router", title: "允许局域网连接", subtitle: "允许同一 Wi-Fi 下的手机或电脑通过 \(store.localIP):\(store.preferences.mixedPort) 接入") {
                Toggle("", isOn: Binding(
                    get: { store.preferences.allowLan },
                    set: { v in Task { await store.updatePreferences { $0.allowLan = v } } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "globe", title: "启用 IPv6", subtitle: "允许 Mihomo DNS 与出站解析 IPv6 地址") {
                Toggle("", isOn: Binding(
                    get: { store.preferences.ipv6 },
                    set: { v in Task { await store.updatePreferences { $0.ipv6 = v } } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "shield.lefthalf.filled", title: "虚拟网卡协议栈 (TUN Stack)", subtitle: "macOS utun 接管系统流量与 AppFlow 进程分流") {
                Picker("", selection: Binding(
                    get: { store.preferences.tunStack },
                    set: { v in Task { await store.updatePreferences { $0.tunStack = v } } }
                )) {
                    ForEach(TunStack.allCases) { stack in
                        Text(stack.displayName).tag(stack)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 210)
            }
            Divider().opacity(0.45)

            settingsRow(
                icon: "lock.shield",
                title: "内核 utun 提权状态",
                subtitle: store.corePrivileged ? "已具备 SUID root 权限，可直接启用 TUN 与 AppFlow" : "未提权，开启虚拟网卡时需输入一次管理员密码"
            ) {
                Button(store.corePrivileged ? "重新授权" : "立即授权") {
                    Task { await store.requestCorePrivilege() }
                }
                .liquidGlassButton(prominent: !store.corePrivileged)
            }
        }
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    // MARK: - Core Engine

    private var coreSection: some View {
        VStack(spacing: 0) {
            settingsRow(icon: "terminal", title: "核心日志级别", subtitle: "控制运行日志页面的输出详细程度") {
                Picker("", selection: Binding(
                    get: { store.preferences.logLevel },
                    set: { v in Task { await store.updatePreferences { $0.logLevel = v } } }
                )) {
                    ForEach(CoreLogLevel.allCases) { level in
                        Text(level.displayName).tag(level)
                    }
                }
                .frame(width: 130)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "waveform", title: "域名嗅探 (Sniffing)", subtitle: "自动识别 TLS/HTTP 真实域名以提高规则命中率") {
                Toggle("", isOn: Binding(
                    get: { store.preferences.sniffing },
                    set: { v in Task { await store.updatePreferences { $0.sniffing = v } } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "bolt.horizontal", title: "TCP 并发连接", subtitle: "同时拨号多条 IP 记录并择优建立连接") {
                Toggle("", isOn: Binding(
                    get: { store.preferences.tcpConcurrent },
                    set: { v in Task { await store.updatePreferences { $0.tcpConcurrent = v } } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "timer", title: "统一延迟 (Unified Delay)", subtitle: "消除握手差异，使不同协议节点延迟更可比") {
                Toggle("", isOn: Binding(
                    get: { store.preferences.unifiedDelay },
                    set: { v in Task { await store.updatePreferences { $0.unifiedDelay = v } } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "globe.asia.australia", title: "更新 Geo 数据库", subtitle: "在线更新 MMDB / GeoIP / GeoSite / ASN 路由库") {
                HStack(spacing: 6) {
                    ForEach(["GEOIP", "GEOSITE", "MMDB"], id: \.self) { kind in
                        Button(kind) {
                            Task { await store.updateGeoData(kind) }
                        }
                        .liquidGlassButton()
                        .controlSize(.small)
                    }
                }
            }
            Divider().opacity(0.45)

            settingsRow(icon: "doc.badge.gearshape", title: "QuanClashCore 路径", subtitle: store.coreBinaryPath) {
                Button("回收内存") {
                    Task { await store.requestMemoryGC() }
                }
                .liquidGlassButton()
                .disabled(store.coreStatus != .connected)
            }
        }
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    // MARK: - About

    private var aboutSection: some View {
        VStack(spacing: 0) {
            settingsRow(icon: "sparkles", title: "渲染引擎", subtitle: "原生 SwiftUI · macOS 26 Tahoe Liquid Glass") {
                Text(GlassTheme.isNativeLiquidGlassRuntime ? "macOS 26 原生 Liquid Glass" : "macOS 14/15 Material 兼容模式")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(GlassTheme.isNativeLiquidGlassRuntime ? .green : .secondary)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "cpu", title: "代理内核版本", subtitle: "复用 QuanClash Go / Mihomo 独立核心") {
                Text(store.coreVersion)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Divider().opacity(0.45)

            settingsRow(icon: "folder", title: "数据与配置目录", subtitle: store.homeDirectory.path) {
                Button("在 Finder 中打开") {
                    NSWorkspace.shared.open(store.homeDirectory)
                }
                .liquidGlassButton()
            }
        }
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    private func settingsRow<Trailing: View>(
        icon: String,
        title: String,
        subtitle: String,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 12) {
            MonochromeSymbolTile(icon, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
    }
}
