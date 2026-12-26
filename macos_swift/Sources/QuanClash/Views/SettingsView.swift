import SwiftUI

struct SettingsView: View {
    @Bindable var state: AppState
    @State private var parallaxX: Double = 0
    @State private var parallaxY: Double = 0
    @State private var medallionHovered: Bool = false
    @State private var showWebDAVSheet: Bool = false
    @State private var davURLInput: String = ""
    @State private var davUserInput: String = ""
    @State private var davPassInput: String = ""

    private var p: ThemePalette { state.palette }

    private var stageGlowColor: Color {
        switch state.settingsSubPage {
        case .appearance: return p.accent
        case .network: return p.blue
        case .core: return p.green
        case .sync: return p.sky
        case .about: return p.orange
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)

        GeometryReader { geo in
            ZStack {
                // Vision Pro Ambient Spatial Room Backdrop
                shape.fill(
                    LinearGradient(
                        colors: p.isDark
                            ? [Color(hex: "#0E1019"), Color(hex: "#141827"), Color(hex: "#0B0D14")]
                            : [Color(hex: "#EEF0FB"), Color(hex: "#F8F8FE"), Color(hex: "#EAF0FB")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                RadialGradient(
                    colors: [stageGlowColor.opacity(p.isDark ? 0.25 : 0.16), .clear],
                    center: UnitPoint(x: 0.16, y: 0.14),
                    startRadius: 20,
                    endRadius: 420
                )
                .clipShape(shape)

                RadialGradient(
                    colors: [Color(hex: "#38BDF8").opacity(p.isDark ? 0.18 : 0.11), .clear],
                    center: UnitPoint(x: 0.86, y: 0.86),
                    startRadius: 20,
                    endRadius: 380
                )
                .clipShape(shape)

                VStack(spacing: 22) {
                    // Header
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(state.settingsSubPage.title)
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(p.ink1)
                            Text(state.settingsSubPage.subtitle)
                                .font(.system(size: 12.5))
                                .foregroundStyle(p.ink2)
                        }
                        Spacer()
                        Text(state.enableVisionProDepth ? "Spatial 3D · ON" : "Flat · OFF")
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(p.ink3)
                    }

                    // +Z Floating 3D Spatial Hero Modules
                    heroModules

                    // Chamfered VisionOS Optical Crystal Preference Panel
                    SpatialCrystalCard(palette: p, cornerRadius: 24) {
                        preferenceRows
                    }

                    Spacer(minLength: 10)

                    // Subtle VisionOS Floating Window Grabber Bar
                    Capsule()
                        .fill(p.isDark ? Color.white.opacity(0.22) : Color(hex: "#0F172A").opacity(0.16))
                        .frame(width: 96, height: 5)
                }
                .padding(28)
                .frame(maxWidth: 880)
                // Gentle ±3.2° Vision Pro micro-parallax: rich spatial depth while keeping text razor sharp
                .rotation3DEffect(
                    .degrees(state.enableVisionProDepth ? parallaxX : 0),
                    axis: (x: 0, y: 1, z: 0),
                    perspective: 0.45
                )
                .rotation3DEffect(
                    .degrees(state.enableVisionProDepth ? parallaxY : 0),
                    axis: (x: 1, y: 0, z: 0),
                    perspective: 0.45
                )
                .animation(.interactiveSpring(response: 0.34, dampingFraction: 0.86), value: parallaxX)
                .animation(.interactiveSpring(response: 0.34, dampingFraction: 0.86), value: parallaxY)
            }
            .overlay(shape.strokeBorder(p.cardBorder, lineWidth: 0.7))
            .onContinuousHover { phase in
                guard state.enableVisionProDepth else { return }
                switch phase {
                case .active(let loc):
                    let nx = (loc.x / max(geo.size.width, 1)) - 0.5
                    let ny = (loc.y / max(geo.size.height, 1)) - 0.5
                    parallaxX = Double(nx * 6.4)
                    parallaxY = Double(-ny * 4.2)
                case .ended:
                    parallaxX = 0
                    parallaxY = 0
                }
            }
        }
        .frame(minHeight: 560)
        .sheet(isPresented: $showWebDAVSheet) {
            webDAVConfigSheet
        }
    }

    // MARK: - Sub-Page Hero 3D Sculptures

    @ViewBuilder
    private var heroModules: some View {
        switch state.settingsSubPage {
        case .appearance:
            HStack(spacing: 16) {
                ForEach(AppThemeMode.allCases) { mode in
                    themeMiniWindowCard(mode)
                }
            }

        case .network:
            HStack(spacing: 16) {
                SpatialCrystalCard(palette: p, cornerRadius: 22, hoverFloat: true) {
                    HStack(spacing: 14) {
                        crystalBadge(color: p.blue, symbol: "shield.lefthalf.filled")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("VIF 透明网卡 · utun")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(p.ink1)
                            Text("当前协议栈 \(state.tunStack.rawValue) · 驱动 AppFlow 分流")
                                .font(.system(size: 12))
                                .foregroundStyle(p.ink3)
                        }
                        Spacer()
                        MachinedSwitch(isOn: $state.tunEnabled) { state.setTunEnabled($0) }
                    }
                    .padding(18)
                }

                SpatialCrystalCard(palette: p, cornerRadius: 22, hoverFloat: true) {
                    HStack(spacing: 14) {
                        crystalBadge(color: p.accent, symbol: "network")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("系统代理端口 · \(state.mixedPort)")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(p.ink1)
                            Text("自动配置 Wi-Fi / 以太网 HTTP & SOCKS5")
                                .font(.system(size: 12))
                                .foregroundStyle(p.ink3)
                        }
                        Spacer()
                        MachinedSwitch(isOn: $state.systemProxyEnabled) { state.setSystemProxy($0) }
                    }
                    .padding(18)
                }
            }

        case .core:
            HStack(spacing: 14) {
                SpatialCrystalCard(palette: p, cornerRadius: 20, hoverFloat: true) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Mihomo 核心版本")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                        Text(state.coreVersion)
                            .font(.system(size: 19, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.ink1)
                        Text(state.coreConnected ? "Unix Socket 已连接" : "预览模式 · 点击下方加载 Core")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(state.coreConnected ? p.green : p.orange)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                }

                SpatialCrystalCard(palette: p, cornerRadius: 20, hoverFloat: true) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Swift 原生内存占用")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                        Text(String(format: "%.1f MB", state.memoryMB))
                            .font(.system(size: 19, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.ink1)
                        Text(state.coreConnected ? "Mihomo 内核实测占用" : "Swift 原生进程实测 RSS")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                }

                SpatialCrystalCard(palette: p, cornerRadius: 20, hoverFloat: true) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("GEO 规则数据库")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                        Text("GeoIP · GeoSite")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(p.ink1)
                        Button {
                            state.updateGeoDatabase()
                        } label: {
                            Text("立即检查更新 →")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(p.blue)
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                }
            }

        case .sync:
            SpatialCrystalCard(palette: p, cornerRadius: 22, hoverFloat: true) {
                HStack(spacing: 16) {
                    crystalBadge(color: p.sky, symbol: "icloud.and.arrow.up")
                    VStack(alignment: .leading, spacing: 3) {
                        Text(state.lastSyncLabel == "未配置 WebDAV" ? "WebDAV 云同步尚未配置" : "WebDAV 端到端云同步已就绪")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text("状态：\(state.lastSyncLabel) · 跨 macOS / Windows / Android 加密同步")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    Spacer()
                    if !state.webDAVURL.isEmpty {
                        Button {
                            Task { _ = await state.syncWebDAVUpload() }
                        } label: {
                            HStack(spacing: 5) {
                                if state.isSyncingWebDAV {
                                    ProgressView().controlSize(.mini).tint(p.sky)
                                }
                                Text("立即上传")
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(p.sky)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8.5)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.sky.opacity(p.isDark ? 0.18 : 0.12)))
                        }
                        .buttonStyle(.plain)
                        .disabled(state.isSyncingWebDAV)
                    }
                    Button {
                        davURLInput = state.webDAVURL
                        davUserInput = state.webDAVUsername
                        davPassInput = state.webDAVPassword
                        showWebDAVSheet = true
                    } label: {
                        Text(state.webDAVURL.isEmpty ? "配置 WebDAV" : "修改配置")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8.5)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.sky))
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
            }

        case .about:
            SpatialCrystalCard(palette: p, cornerRadius: 24, hoverFloat: true) {
                HStack(spacing: 22) {
                    visionOSMedallion
                    VStack(alignment: .leading, spacing: 5) {
                        Text("QuanClash for macOS")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(p.ink1)
                        Text("原生 SwiftUI + AppKit 重构 · 共享开源 mihomo Go Core · GPL-3.0")
                            .font(.system(size: 12.5))
                            .foregroundStyle(p.ink2)
                        Text("悬停左侧图标即可感受 visionOS 三层物理景深分离")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(p.ink3)
                            .padding(.top, 2)
                    }
                    Spacer()
                    Button {
                        state.checkForAppUpdates()
                    } label: {
                        HStack(spacing: 6) {
                            if state.isCheckingAppUpdate {
                                ProgressView().controlSize(.mini).tint(.white)
                            }
                            Text(state.isCheckingAppUpdate ? "检查中…" : (state.appUpdateStatusLabel ?? "检查更新"))
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8.5)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.accent))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isCheckingAppUpdate)
                }
                .padding(24)
            }
        }
    }

    // MARK: - 3D Miniature Spatial macOS Theme Window Sculpture

    private func themeMiniWindowCard(_ mode: AppThemeMode) -> some View {
        let selected = state.themeMode == mode
        let bgColors: [Color] = {
            switch mode {
            case .light: return [.white, Color(hex: "#F0EFFF")]
            case .dark: return [Color(hex: "#1E2230"), Color(hex: "#10121B")]
            case .oled: return [Color(hex: "#14151E"), .black]
            }
        }()
        let sideColor: Color = {
            switch mode {
            case .light: return Color(hex: "#F6F6FC")
            case .dark: return Color(hex: "#151722")
            case .oled: return Color(hex: "#08090D")
            }
        }()
        let miniTile: Color = mode == .light ? .white : Color.white.opacity(0.09)

        return Button {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                state.themeMode = mode
            }
        } label: {
            SpatialCrystalCard(
                palette: p,
                cornerRadius: 20,
                selectedAccent: selected ? p.accent : nil,
                hoverFloat: true
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    // Miniature Window Sculpture
                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 3) {
                                Circle().fill(Color(hex: "#FF5F57")).frame(width: 5, height: 5)
                                Circle().fill(Color(hex: "#FEBC2E")).frame(width: 5, height: 5)
                            }
                            RoundedRectangle(cornerRadius: 3).fill(p.accent.opacity(0.42)).frame(height: 7).padding(.top, 4)
                            RoundedRectangle(cornerRadius: 2).fill(Color.gray.opacity(0.28)).frame(width: 22, height: 5)
                            RoundedRectangle(cornerRadius: 2).fill(Color.gray.opacity(0.20)).frame(width: 18, height: 5)
                            Spacer()
                        }
                        .padding(7)
                        .frame(width: 44)
                        .background(sideColor)

                        VStack(spacing: 7) {
                            RoundedRectangle(cornerRadius: 7)
                                .fill(LinearGradient(colors: [p.accent.opacity(0.32), p.accent.opacity(0.09)], startPoint: .leading, endPoint: .trailing))
                                .frame(height: 24)
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 6).fill(miniTile)
                                RoundedRectangle(cornerRadius: 6).fill(miniTile)
                                RoundedRectangle(cornerRadius: 6).fill(miniTile)
                            }
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(LinearGradient(colors: bgColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    }
                    .frame(height: 94)
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(.black.opacity(0.10), lineWidth: 0.6))
                    .shadow(color: p.accent.opacity(0.18), radius: 10, y: 5)

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mode.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(p.ink1)
                            Text(mode.subtitle)
                                .font(.system(size: 11.5))
                                .foregroundStyle(p.ink3)
                        }
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(selected ? p.accent : .clear)
                                .overlay(Circle().strokeBorder(selected ? .clear : Color.gray.opacity(0.38), lineWidth: 1))
                                .frame(width: 20, height: 20)
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .padding(.horizontal, 2)
                }
                .padding(14)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - VisionOS 3-Layer Expanding Spatial App Icon Medallion

    private var visionOSMedallion: some View {
        ZStack {
            // Layer 1: Backdrop gradient slab
            RoundedRectangle(cornerRadius: 23, style: .continuous)
                .fill(LinearGradient(colors: [p.accent, Color(hex: "#3B82F6")], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 80, height: 80)
                .shadow(color: p.accent.opacity(0.50), radius: medallionHovered ? 24 : 16, y: medallionHovered ? 14 : 10)
                .offset(x: medallionHovered ? -4 : 0, y: medallionHovered ? 4 : 0)

            // Layer 2: Floating translucent cloud emblem
            RoundedRectangle(cornerRadius: 23, style: .continuous)
                .fill(LinearGradient(colors: [.white.opacity(0.24), .clear], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 23, style: .continuous).strokeBorder(.white.opacity(0.42), lineWidth: 1))
                .overlay(
                    Image(systemName: "cloud.fill")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .shadow(color: .black.opacity(0.18), radius: 5, y: 3)
                )
                .frame(width: 80, height: 80)
                .offset(x: medallionHovered ? 3 : 0, y: medallionHovered ? -4 : 0)

            // Layer 3: Front optical specular catchlight lens
            RoundedRectangle(cornerRadius: 23, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.55), .clear],
                        center: UnitPoint(x: 0.24, y: 0.20),
                        startRadius: 2,
                        endRadius: 48
                    )
                )
                .frame(width: 80, height: 80)
                .offset(x: medallionHovered ? 9 : 0, y: medallionHovered ? -10 : 0)
        }
        .rotation3DEffect(
            .degrees(medallionHovered ? 12 : 0),
            axis: (x: 1, y: -1, z: 0),
            perspective: 0.55
        )
        .animation(.spring(response: 0.36, dampingFraction: 0.78), value: medallionHovered)
        .onHover { medallionHovered = $0 }
    }

    // MARK: - Sub-Page Crystal Preference Panel Rows

    @ViewBuilder
    private var preferenceRows: some View {
        switch state.settingsSubPage {
        case .appearance:
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("光学折射强调色球")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text("全局同步 Hero 柔光、导航选中态、图表曲线与拓扑光束")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    Spacer()
                    HStack(spacing: 14) {
                        ForEach(AccentPreset.allCases) { preset in
                            refractiveOrb(preset)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)

                rowDivider

                toggleRow(
                    title: "Vision Pro 空间 3D 光影视差",
                    subtitle: "动态演算倒角镜面扫光与卡片立体浮起（保持正文锐利不眩晕）",
                    isOn: $state.enableVisionProDepth
                )

                rowDivider

                toggleRow(
                    title: "登录 macOS 自动静默启动",
                    subtitle: "原生 SMAppService 注册，后台轻量常驻顶部菜单栏",
                    isOn: $state.launchAtLogin
                )
            }

        case .network:
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("虚拟网卡协议栈")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text("推荐 mixed（TCP 走 system，UDP 走 gvisor，兼顾吞吐与兼容）")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(TunStackMode.allCases) { st in
                            let sel = state.tunStack == st
                            Button {
                                state.setTunStack(st)
                            } label: {
                                Text(st.rawValue)
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(sel ? p.blue : p.ink2)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(sel ? p.thumbBackground : .clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(p.wellBackground))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)

                rowDivider

                toggleRow(
                    title: "自动接管系统 DNS",
                    subtitle: "开启 VIF 时强制所有域名解析走加密隧道，防止本地 DNS 污染",
                    isOn: $state.autoManageDNS
                ) { state.setAutoManageDNS($0) }
            }

        case .core:
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("DNS 安全解析策略")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text("proxyOnly 可彻底杜绝直连泄露真实出口位置")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(DNSSecurityMode.allCases) { mode in
                            let sel = state.dnsSecurityMode == mode
                            Button {
                                state.setDNSSecurityMode(mode)
                            } label: {
                                Text(mode.title)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(sel ? p.green : p.ink2)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(sel ? p.thumbBackground : .clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(p.wellBackground))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)

                rowDivider

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("QuanClashCore 二进制路径")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text(state.coreBinaryPath ?? "自动从 App Bundle / libclash/macos/QuanClashCore 探测")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(p.ink3)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button {
                        state.chooseCoreBinaryPanel()
                    } label: {
                        Text("选择二进制…")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(p.accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6.5)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.accent.opacity(p.isDark ? 0.18 : 0.10)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }

        case .sync:
            VStack(spacing: 0) {
                toggleRow(title: "同步订阅配置（Profiles）", subtitle: "含 \(state.profiles.count) 份本地/远程配置与自动更新策略", isOn: $state.syncProfiles)
                rowDivider
                toggleRow(title: "同步链式代理拓扑（Proxy Chains）", subtitle: "跨端无缝共享全部双跳链式策略", isOn: $state.syncChains)
                rowDivider
                toggleRow(title: "同步应用流分流规则（AppFlow）", subtitle: "按 macOS Bundle ID 独立保存映射", isOn: $state.syncAppFlow)
            }

        case .about:
            VStack(spacing: 0) {
                HStack {
                    Text("架构版本").font(.system(size: 12.5)).foregroundStyle(p.ink2)
                    Spacer()
                    Text(currentArchLabel).font(.system(size: 12.5, design: .monospaced)).foregroundStyle(p.ink1)
                }
                .padding(.horizontal, 20).padding(.vertical, 14)

                rowDivider

                HStack {
                    Text("开源仓库").font(.system(size: 12.5)).foregroundStyle(p.ink2)
                    Spacer()
                    Text("github.com/JavayVeneno/QuanClash").font(.system(size: 12.5, design: .monospaced)).foregroundStyle(p.ink1)
                }
                .padding(.horizontal, 20).padding(.vertical, 14)
            }
        }
    }

    private func refractiveOrb(_ preset: AccentPreset) -> some View {
        let selected = state.accentPreset == preset
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                state.accentPreset = preset
            }
        } label: {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: .white.opacity(0.80), location: 0.0),
                                .init(color: preset.color, location: 0.50),
                                .init(color: Color.black.opacity(0.32), location: 1.0)
                            ],
                            center: UnitPoint(x: 0.32, y: 0.28),
                            startRadius: 1,
                            endRadius: 20
                        )
                    )
                    .frame(width: 32, height: 32)
                    .shadow(color: preset.color.opacity(0.55), radius: 8, y: 5)
                    .overlay(
                        Ellipse()
                            .fill(LinearGradient(colors: [.white.opacity(0.88), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                            .frame(width: 11, height: 6)
                            .rotationEffect(.degrees(-24))
                            .offset(x: -5, y: -8)
                    )

                if selected {
                    Circle()
                        .strokeBorder(preset.color, lineWidth: 2)
                        .frame(width: 40, height: 40)
                }
            }
            .frame(width: 40, height: 40)
        }
        .buttonStyle(.plain)
        .help(preset.name)
    }

    private func crystalBadge(color: Color, symbol: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LinearGradient(colors: [color.opacity(0.26), p.accent.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.45), lineWidth: 0.8))
                .shadow(color: color.opacity(0.32), radius: 12, y: 6)
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(width: 52, height: 52)
    }

    private var rowDivider: some View {
        Rectangle().fill(p.hairline).frame(height: 0.6)
    }

    private var currentArchLabel: String {
        #if arch(arm64)
        return "Apple Silicon (arm64) · Native SwiftUI"
        #else
        return "Intel (x86_64) · Native SwiftUI"
        #endif
    }

    private func toggleRow(
        title: String,
        subtitle: String,
        isOn: Binding<Bool>,
        onChange: ((Bool) -> Void)? = nil
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(p.ink1)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(p.ink3)
            }
            Spacer()
            MachinedSwitch(isOn: isOn, onChange: onChange)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 15)
    }

    private var webDAVConfigSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("配置 WebDAV 云同步")
                .font(.system(size: 16, weight: .bold))
            Text("输入支持 WebDAV 的网盘目录地址（例如坚果云、Nextcloud 或自建 WebDAV），同步配置快照。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 5) {
                Text("服务器目录 URL").font(.system(size: 12, weight: .semibold))
                TextField("https://dav.jianguoyun.com/dav/QuanClash/", text: $davURLInput)
                    .textFieldStyle(.roundedBorder)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("用户名 / 邮箱").font(.system(size: 12, weight: .semibold))
                TextField("user@example.com", text: $davUserInput)
                    .textFieldStyle(.roundedBorder)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("应用密码").font(.system(size: 12, weight: .semibold))
                SecureField("应用专用密码", text: $davPassInput)
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 8) {
                Button("测试连接") {
                    state.saveWebDAVConfig(url: davURLInput, username: davUserInput, password: davPassInput)
                    Task { _ = await state.testWebDAVConnection() }
                }
                .disabled(state.isSyncingWebDAV)
                Spacer()
                Button("取消") { showWebDAVSheet = false }
                Button("保存") {
                    state.saveWebDAVConfig(url: davURLInput, username: davUserInput, password: davPassInput)
                    showWebDAVSheet = false
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.top, 4)
        }
        .padding(20)
        .frame(width: 440)
    }
}
