import SwiftUI

struct SettingsView: View {
    @Bindable var state: AppState
    @State private var parallaxX: Double = 0
    @State private var parallaxY: Double = 0
    @State private var medallionHovered: Bool = false
    @State private var showWebDAVSheet: Bool = false
    @State private var showBypassSheet: Bool = false
    @State private var showLogsSheet: Bool = false
    @State private var showDisclaimerAlert: Bool = false
    @State private var isEditingPort: Bool = false
    @State private var portInput: String = ""
    @State private var bypassDraft: [String] = []
    @State private var newBypassDomain: String = ""
    @State private var coreLogsText: String = ""
    @State private var coreLogsSearch: String = ""
    @State private var davURLInput: String = ""
    @State private var davUserInput: String = ""
    @State private var davPassInput: String = ""

    private var p: ThemePalette { state.palette }

    var body: some View {
        GeometryReader { geo in
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 18) {
                    // Header
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(state.settingsSubPage.title)
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(p.ink1)
                            if !state.settingsSubPage.subtitle.isEmpty {
                                Text(state.settingsSubPage.subtitle)
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(p.ink2)
                            }
                        }
                        Spacer()
                    }

                    // +Z Floating 3D Spatial Hero Modules
                    heroModules
                        .rotation3DEffect(
                            .degrees(state.enableVisionProDepth ? parallaxX : 0),
                            axis: (x: 0, y: 1, z: 0),
                            perspective: 0.52
                        )
                        .rotation3DEffect(
                            .degrees(state.enableVisionProDepth ? parallaxY : 0),
                            axis: (x: 1, y: 0, z: 0),
                            perspective: 0.52
                        )
                        .animation(.interactiveSpring(response: 0.34, dampingFraction: 0.86), value: parallaxX)
                        .animation(.interactiveSpring(response: 0.34, dampingFraction: 0.86), value: parallaxY)

                    // Chamfered VisionOS Optical Crystal Preference Panel
                    SpatialCrystalCard(palette: p, cornerRadius: 22) {
                        preferenceRows
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
            }
            .onContinuousHover { phase in
                guard state.enableVisionProDepth else { return }
                switch phase {
                case .active(let loc):
                    let nx = (loc.x / max(geo.size.width, 1)) - 0.5
                    let ny = (loc.y / max(geo.size.height, 1)) - 0.5
                    parallaxX = Double(nx * 4.2)
                    parallaxY = Double(-ny * 2.8)
                case .ended:
                    parallaxX = 0
                    parallaxY = 0
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showWebDAVSheet) {
            webDAVConfigSheet
        }
        .sheet(isPresented: $showBypassSheet) {
            bypassDomainsSheet
        }
        .sheet(isPresented: $showLogsSheet) {
            coreLogsSheet
        }
        .alert("使用条款与免责声明", isPresented: $showDisclaimerAlert) {
            Button("我知道了", role: .cancel) {}
        } message: {
            Text("QuanClash 为开源网络代理工具（GPL-3.0），仅用于学习、研究与合法网络调试。请严格遵守当地法律法规，使用者须自行承担使用本软件产生的一切责任。")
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
                        crystalBadge(color: p.accent, symbol: "shield.lefthalf.filled")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("虚拟网卡 (VIF)")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(p.ink1)
                            Text("协议栈 \(state.tunStack.rawValue)")
                                .font(.system(size: 12))
                                .foregroundStyle(p.ink3)
                        }
                        Spacer()
                        if state.isTogglingTun {
                            ProgressView()
                                .controlSize(.small)
                                .frame(width: 42, height: 24)
                        } else {
                            MachinedSwitch(isOn: $state.tunEnabled) { state.setTunEnabled($0) }
                        }
                    }
                    .padding(18)
                }

                SpatialCrystalCard(palette: p, cornerRadius: 22, hoverFloat: true) {
                    HStack(spacing: 14) {
                        crystalBadge(color: p.accent, symbol: "network")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("系统代理")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(p.ink1)
                            Text("端口 \(state.mixedPort)")
                                .font(.system(size: 12, design: .monospaced))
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
                        HStack(spacing: 6) {
                            Text("内核版本")
                                .font(.system(size: 12))
                                .foregroundStyle(p.ink3)
                            Spacer()
                            if state.isCoreAuthorizedForVIF {
                                Text("VIF 已授权")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(p.green)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(p.green.opacity(p.isDark ? 0.20 : 0.12)))
                            }
                        }
                        Text(state.coreVersion)
                            .font(.system(size: 19, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.ink1)
                        Text(
                            state.isBootingCore
                                ? "连接中…"
                                : (state.coreConnected ? "运行中" : "未连接")
                        )
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(state.coreConnected ? p.green : p.orange)
                        .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                }

                SpatialCrystalCard(palette: p, cornerRadius: 20, hoverFloat: true) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("内存占用")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                        Text(String(format: "%.1f MB", state.memoryMB))
                            .font(.system(size: 19, weight: .bold, design: .monospaced))
                            .foregroundStyle(p.ink1)
                        Text(state.coreConnected ? "内核" : "客户端")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                }

                SpatialCrystalCard(palette: p, cornerRadius: 20, hoverFloat: true) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("GEO 数据库")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                        Text("规则库")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(p.ink1)
                        Button {
                            state.updateGeoDatabase()
                        } label: {
                            Text("检查更新")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(p.accent)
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
                    crystalBadge(color: p.accent, symbol: "icloud.and.arrow.up")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("WebDAV 同步")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text(state.lastSyncLabel)
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    Spacer()
                    if !state.webDAVURL.isEmpty {
                        Button {
                            Task { _ = await state.syncWebDAVDownload() }
                        } label: {
                            Text("拉取恢复")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(p.ink1)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8.5)
                                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.wellBackground))
                        }
                        .buttonStyle(.plain)
                        .disabled(state.isSyncingWebDAV)

                        Button {
                            Task { _ = await state.syncWebDAVUpload() }
                        } label: {
                            HStack(spacing: 5) {
                                if state.isSyncingWebDAV {
                                    ProgressView().controlSize(.mini).tint(p.accent)
                                }
                                Text("立即上传")
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(p.accent)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8.5)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.accent.opacity(p.isDark ? 0.18 : 0.12)))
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
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.accent))
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
            }

        case .about:
            SpatialCrystalCard(palette: p, cornerRadius: 24, hoverFloat: true) {
                HStack(spacing: 20) {
                    visionOSMedallion
                    VStack(alignment: .leading, spacing: 4) {
                        Text("QuanClash")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(p.ink1)
                        Text("v\(AppState.appVersion)")
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundStyle(p.ink3)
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
                .padding(22)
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
                            if !mode.subtitle.isEmpty {
                                Text(mode.subtitle)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(p.ink3)
                            }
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
            // Layer 1: Backdrop glow slab
            Circle()
                .fill(p.accent.opacity(0.36))
                .frame(width: 80, height: 80)
                .shadow(color: p.accent.opacity(0.45), radius: medallionHovered ? 24 : 14, y: medallionHovered ? 12 : 8)
                .offset(x: medallionHovered ? -4 : 0, y: medallionHovered ? 4 : 0)

            // Layer 2: Authentic Windows-consistent QuanClash brand emblem (dynamically tinted)
            QuanClashBrandIcon(accent: p.accent, accentHex: p.accentHex, size: 78)
                .offset(x: medallionHovered ? 2 : 0, y: medallionHovered ? -3 : 0)

            // Layer 3: Front optical specular catchlight lens
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.42), .clear],
                        center: UnitPoint(x: 0.26, y: 0.22),
                        startRadius: 2,
                        endRadius: 44
                    )
                )
                .frame(width: 78, height: 78)
                .offset(x: medallionHovered ? 7 : 0, y: medallionHovered ? -8 : 0)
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
                    Text("强调色")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Spacer()
                    HStack(spacing: 12) {
                        ForEach(AccentPreset.allCases) { preset in
                            refractiveOrb(preset)
                        }
                        AccentColorPickerButton(
                            palette: p,
                            currentHex: state.effectiveAccentHex,
                            isCustomActive: state.customAccentHex != nil,
                            onSelectHex: { hex in
                                state.setCustomAccentHex(hex)
                            },
                            onResetDefault: {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                                    state.resetCustomAccent()
                                }
                            }
                        )
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)

                rowDivider

                toggleRow(
                    title: "3D 景深效果",
                    isOn: $state.enableVisionProDepth
                )

                rowDivider

                toggleRow(
                    title: "开机自动启动",
                    isOn: $state.launchAtLogin
                )

                rowDivider

                toggleRow(
                    title: "静默启动",
                    subtitle: "启动后常驻顶部菜单栏，不弹出主窗口",
                    isOn: $state.silentLaunch
                )

                rowDivider

                toggleRow(
                    title: "关闭窗口时最小化到菜单栏",
                    isOn: $state.minimizeToMenuBarOnClose
                )

                rowDivider

                toggleRow(
                    title: "自动检查更新",
                    isOn: $state.autoCheckUpdate
                )
            }

        case .network:
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("代理端口")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Spacer()
                    if isEditingPort {
                        TextField("7890", text: $portInput)
                            .font(.system(size: 12.5, design: .monospaced))
                            .textFieldStyle(.plain)
                            .frame(width: 72)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5.5)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(p.wellBackground)
                                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.accent.opacity(0.5), lineWidth: 0.8))
                            )
                            .onSubmit { commitPortEdit() }

                        Button("保存") {
                            commitPortEdit()
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.accent))
                        .buttonStyle(.plain)

                        Button("取消") {
                            isEditingPort = false
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.ink2)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5.5)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.wellBackground))
                        .buttonStyle(.plain)
                    } else {
                        Text("\(state.mixedPort)")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(p.ink2)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.wellBackground))

                        Button("修改") {
                            portInput = "\(state.mixedPort)"
                            isEditingPort = true
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.accent)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.accent.opacity(p.isDark ? 0.18 : 0.10)))
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)

                rowDivider

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("绕过域名")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text("系统代理直连白名单 · \(state.bypassDomains.count) 条")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    Spacer()
                    Button("编辑…") {
                        bypassDraft = state.bypassDomains
                        newBypassDomain = ""
                        showBypassSheet = true
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(p.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.accent.opacity(p.isDark ? 0.18 : 0.10)))
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)

                rowDivider

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("协议栈")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text("推荐使用 mixed")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                    }
                    Spacer()
                    FluidSegmentedControl(
                        items: TunStackMode.allCases,
                        selection: state.tunStack,
                        palette: p,
                        style: .regular,
                        isMonospaced: true,
                        title: \.rawValue
                    ) { st in
                        state.setTunStack(st)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 15)

                rowDivider

                toggleRow(
                    title: "自动接管系统 DNS",
                    subtitle: "开启 VIF 时防止本地 DNS 泄露",
                    isOn: $state.autoManageDNS
                ) { state.setAutoManageDNS($0) }
            }

        case .core:
            VStack(spacing: 0) {
                if CoreEngineKind.showExperimentalEngineSwitcher {
                    HStack {
                        Text("内核引擎")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Spacer()
                        FluidSegmentedControl(
                            items: CoreEngineKind.allCases,
                            selection: state.coreEngine,
                            palette: p,
                            style: .regular,
                            title: \.title
                        ) { engine in
                            state.selectCoreEngine(engine)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 15)

                    rowDivider
                }

                HStack {
                    Text("DNS 策略")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Spacer()
                    FluidSegmentedControl(
                        items: DNSSecurityMode.allCases,
                        selection: state.dnsSecurityMode,
                        palette: p,
                        style: .regular,
                        title: \.title
                    ) { mode in
                        state.setDNSSecurityMode(mode)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 15)

                rowDivider

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text("代理内核")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(p.ink1)
                            Text(
                                state.coreConnected
                                    ? "运行中"
                                    : (state.isSelectedCoreBinaryInstalled ? "未连接" : "未安装")
                            )
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(state.coreConnected ? p.green : p.orange)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill((state.coreConnected ? p.green : p.orange).opacity(p.isDark ? 0.20 : 0.12)))
                        }
                        if let customPath = state.customCorePaths[state.coreEngine.rawValue], !customPath.isEmpty {
                            Text("\(state.coreEngine.title) · \(state.coreVersion) · 自定义：\(URL(fileURLWithPath: customPath).lastPathComponent)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(p.ink3)
                                .lineLimit(1)
                        } else {
                            Text("\(state.coreEngine.title) · \(state.coreVersion)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(p.ink3)
                        }
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        Button {
                            coreLogsText = state.coreLogSnapshot()
                            coreLogsSearch = ""
                            showLogsSheet = true
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "doc.text")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("查看日志")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(p.ink1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6.5)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.wellBackground))
                        }
                        .buttonStyle(.plain)

                        if state.customCorePaths[state.coreEngine.rawValue] != nil {
                            Button {
                                state.resetCustomCoreBinary()
                            } label: {
                                Text("恢复内置")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(p.ink2)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6.5)
                                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.wellBackground))
                            }
                            .buttonStyle(.plain)
                        }

                        if (CoreEngineKind.showExperimentalEngineSwitcher && state.coreEngine == .seraph) || !state.isSelectedCoreBinaryInstalled {
                            Button {
                                state.chooseCoreBinaryPanel()
                            } label: {
                                Text("选择内核…")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(p.accent)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6.5)
                                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.accent.opacity(p.isDark ? 0.18 : 0.10)))
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            state.reconnectBundledCore()
                        } label: {
                            HStack(spacing: 5) {
                                if state.isBootingCore {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                Text(state.coreConnected ? "重启内核" : "连接内核")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(state.coreConnected ? p.accent : .white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6.5)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(state.coreConnected ? p.accent.opacity(p.isDark ? 0.18 : 0.10) : p.accent)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(state.isBootingCore)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 15)

                rowDivider

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text("MCP 服务（AI Agent 控制面）")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(p.ink1)
                                Text(state.mcpRunning ? "运行中" : "未启动")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(state.mcpRunning ? p.green : p.ink3)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill((state.mcpRunning ? p.green : p.ink3).opacity(p.isDark ? 0.18 : 0.10)))
                            }
                            Text(
                                state.mcpRunning
                                    ? "http://127.0.0.1:\(state.mcpBoundPort)/mcp · Bearer Token 鉴权"
                                    : (state.mcpLastError ?? "仅监听本机回环，供 Claude Code / Cursor / Antigravity 接入")
                            )
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(p.ink3)
                            .lineLimit(1)
                        }
                        Spacer()
                        MachinedSwitch(
                            isOn: Binding(
                                get: { state.mcpConfig.enabled },
                                set: { state.setMcpEnabled($0) }
                            )
                        ) { state.setMcpEnabled($0) }
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("允许 MCP 修改配置")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(p.ink1)
                            Text("默认仅只读诊断；开启后允许切换节点、模式与追加规则")
                                .font(.system(size: 11))
                                .foregroundStyle(p.ink3)
                        }
                        Spacer()
                        MachinedSwitch(
                            isOn: Binding(
                                get: { state.mcpConfig.allowWrite },
                                set: { state.setMcpAllowWrite($0) }
                            )
                        ) { state.setMcpAllowWrite($0) }
                        .scaleEffect(0.88)

                        Button("重置 Token") { state.regenerateMcpToken() }
                            .buttonStyle(.plain)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(p.ink2)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.wellBackground))

                        Button("复制配置 JSON") { state.copyMcpClientConfig() }
                            .buttonStyle(.plain)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(p.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.accent.opacity(p.isDark ? 0.18 : 0.10)))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 15)
            }

        case .sync:
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Text("本地备份")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Spacer()
                    HStack(spacing: 8) {
                        Button("导出备份…") {
                            state.exportLocalBackupPanel()
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.ink1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.wellBackground))
                        .buttonStyle(.plain)

                        Button("导入恢复…") {
                            state.importLocalBackupPanel()
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.accent.opacity(p.isDark ? 0.18 : 0.10)))
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)

                rowDivider

                HStack {
                    Text("恢复策略")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Spacer()
                    FluidSegmentedControl(
                        items: BackupRestoreStrategy.allCases,
                        selection: state.restoreStrategy,
                        palette: p,
                        style: .regular,
                        title: \.title
                    ) { strat in
                        state.restoreStrategy = strat
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)

                rowDivider

                toggleRow(title: "订阅配置", subtitle: "\(state.profiles.count) 份配置", isOn: $state.syncProfiles)
                rowDivider
                toggleRow(title: "链式代理", isOn: $state.syncChains)
                rowDivider
                toggleRow(title: "应用流规则", isOn: $state.syncAppFlow)
            }

        case .about:
            VStack(spacing: 0) {
                Button {
                    if let url = URL(string: "https://github.com/JavayVeneno/QuanClash") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    HStack {
                        Text("GitHub 仓库").font(.system(size: 13.5, weight: .medium)).foregroundStyle(p.ink1)
                        Spacer()
                        Text("github.com/JavayVeneno/QuanClash")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(p.ink3)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(p.ink3)
                    }
                    .contentShape(Rectangle())
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    if let url = URL(string: "https://github.com/JavayVeneno/QuanClash/blob/main/LICENSE") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    HStack {
                        Text("开源许可").font(.system(size: 13.5, weight: .medium)).foregroundStyle(p.ink1)
                        Spacer()
                        Text("GPL-3.0")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(p.ink3)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(p.ink3)
                    }
                    .contentShape(Rectangle())
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.plain)

                rowDivider

                Button {
                    showDisclaimerAlert = true
                } label: {
                    HStack {
                        Text("使用条款与免责声明").font(.system(size: 13.5, weight: .medium)).foregroundStyle(p.ink1)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(p.ink3)
                    }
                    .contentShape(Rectangle())
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func refractiveOrb(_ preset: AccentPreset) -> some View {
        let selected = state.customAccentHex == nil && state.accentPreset == preset
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                state.selectPresetAccent(preset)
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

    private func toggleRow(
        title: String,
        subtitle: String? = nil,
        isOn: Binding<Bool>,
        onChange: ((Bool) -> Void)? = nil
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(p.ink1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(p.ink3)
                }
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
        .preferredColorScheme(p.mode.preferredColorScheme)
    }

    private func commitPortEdit() {
        let trimmed = portInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = Int(trimmed) else {
            state.showToast("请输入有效数字端口号（1024–65535）", isError: true)
            return
        }
        if state.updateMixedPort(parsed) {
            isEditingPort = false
        }
    }

    private var bypassDomainsSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("系统代理绕过域名")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Button("恢复默认") {
                    bypassDraft = SystemProxyManager.defaultBypassDomains
                }
                .font(.system(size: 12))
            }

            HStack(spacing: 8) {
                TextField("添加域名或网段，如 *.internal 或 10.0.0.0/8", text: $newBypassDomain)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { appendBypassDraft() }
                Button("添加") {
                    appendBypassDraft()
                }
                .disabled(newBypassDomain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Array(bypassDraft.enumerated()), id: \.offset) { idx, item in
                        HStack {
                            Text(item)
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundStyle(p.ink1)
                            Spacer()
                            Button {
                                bypassDraft.remove(at: idx)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundStyle(p.ink3)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.wellBackground))
                    }
                }
            }
            .frame(height: 240)

            HStack {
                Text("共 \(bypassDraft.count) 条规则")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("取消") { showBypassSheet = false }
                Button("保存") {
                    state.updateBypassDomains(bypassDraft)
                    showBypassSheet = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 460)
        .preferredColorScheme(p.mode.preferredColorScheme)
    }

    private func appendBypassDraft() {
        let trimmed = newBypassDomain.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !bypassDraft.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            bypassDraft.append(trimmed)
        }
        newBypassDomain = ""
    }

    private var coreLogsSheet: some View {
        let allLines = coreLogsText
            .split(whereSeparator: \.isNewline)
            .map(String.init)
        let q = coreLogsSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let visibleLines = q.isEmpty ? allLines : allLines.filter { $0.lowercased().contains(q) }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("内核日志")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Button("刷新") {
                    coreLogsText = state.coreLogSnapshot()
                }
                Button("复制") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(visibleLines.joined(separator: "\n"), forType: .string)
                    state.showToast("已复制内核日志")
                }
                .disabled(visibleLines.isEmpty)
                Button("清空") {
                    state.clearCoreLogs()
                    coreLogsText = ""
                }
                .disabled(allLines.isEmpty)
            }

            TextField("筛选日志关键词（如 error / warning / TUN）", text: $coreLogsSearch)
                .textFieldStyle(.roundedBorder)

            ScrollView {
                if visibleLines.isEmpty {
                    Text(allLines.isEmpty ? "暂无内核日志输出" : "没有匹配的日志行")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 60)
                } else {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(visibleLines.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundStyle(logLineColor(line))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(10)
                }
            }
            .frame(height: 320)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(p.wellBackground)
            )

            HStack {
                Text("共 \(visibleLines.count) 行")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("关闭") { showLogsSheet = false }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 640)
        .preferredColorScheme(p.mode.preferredColorScheme)
    }

    private func logLineColor(_ line: String) -> Color {
        let lower = line.lowercased()
        if lower.contains("level=error") || lower.contains("error:") || lower.contains("fatal") {
            return p.red
        }
        if lower.contains("level=warning") || lower.contains("warn") {
            return p.orange
        }
        return p.ink2
    }
}
