import SwiftUI

struct MainShellView: View {
    @Bindable var state: AppState
    var onToggleMenuPopover: () -> Void

    @Namespace private var sidebarNavNS
    @State private var hoveredNavKey: String? = nil

    private var p: ThemePalette { state.palette }

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                sidebar
                    .frame(width: 228)
                    .background(
                        ZStack(alignment: .topLeading) {
                            if let dir = ProcessInfo.processInfo.environment["QUANCLASH_RENDER_PREVIEW_DIR"], !dir.isEmpty {
                                (p.mode == .oled ? Color(hex: "#08090D") : (p.isDark ? Color(hex: "#141724") : Color(hex: "#F5F6FC")))
                            }
                            VisualEffectBackdrop(
                                material: .sidebar,
                                blendingMode: .behindWindow,
                                isDark: p.isDark
                            )
                            p.sidebarTint
                            RadialGradient(
                                colors: [p.accent.opacity(p.isDark ? 0.14 : 0.08), .clear],
                                center: UnitPoint(x: 0.12, y: 0.06),
                                startRadius: 10,
                                endRadius: 280
                            )
                        }
                        .ignoresSafeArea(.all, edges: .top)
                    )
                    .overlay(alignment: .trailing) {
                        Rectangle()
                            .fill(p.hairline)
                            .frame(width: 0.6)
                            .ignoresSafeArea(.all, edges: .top)
                    }

                // Main Content Column
                VStack(spacing: 0) {
                    topbar
                    contentArea
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    SpatialAmbientCanvas(palette: p)
                        .ignoresSafeArea(.all, edges: .top)
                )
            }
            .ignoresSafeArea(.all, edges: .top)

            if state.showCommandPalette {
                CommandPaletteView(state: state)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    .zIndex(50)
            }

            if let toast = state.toastMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 7) {
                        Image(systemName: state.toastIsError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(state.toastIsError ? p.red : p.green)
                        Text(toast)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(p.pillBackground)
                            .overlay(
                                Capsule().strokeBorder(
                                    state.toastIsError ? p.red.opacity(0.45) : p.cardBorder,
                                    lineWidth: 0.8
                                )
                            )
                            .shadow(color: .black.opacity(p.isDark ? 0.45 : 0.14), radius: 14, y: 6)
                    )
                    .padding(.bottom, 18)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(60)
                .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea(.all, edges: .top)
        .background(
            WindowConfigurator(
                isDark: p.isDark,
                minimizeToMenuBarOnClose: state.minimizeToMenuBarOnClose,
                onVisibilityChange: { visible in
                    state.setMainWindowVisible(visible)
                }
            )
        )
        .preferredColorScheme(state.themeMode.preferredColorScheme)
    }

    // MARK: - Unified Single Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            WindowDragArea()
                .frame(height: 44)

            HStack(spacing: 10) {
                QuanClashBrandIcon(accent: p.accent, accentHex: p.accentHex, size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text("QuanClash")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(p.ink1)
                    HStack(spacing: 4) {
                        Circle()
                            .fill(state.coreConnected ? p.green : p.ink3)
                            .frame(width: 5.5, height: 5.5)
                        Text(state.coreConnected ? "\(state.coreEngine.shortBadge) · \(state.coreVersion)" : "Native Swift · 未连内核")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(p.ink3)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 15)
            .padding(.bottom, 16)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    sectionHeader("主要")
                    navRow(.dashboard)
                    navRow(.proxies)
                    navRow(.chains)
                    navRow(.routing)
                    navRow(.profiles)

                    sectionHeader("监控")
                        .padding(.top, 12)
                    navRow(.connections)
                    navRow(.appflow)

                    sectionHeader("系统")
                        .padding(.top, 12)
                    settingsTree
                }
                .padding(.horizontal, 12)
            }

            Spacer(minLength: 10)

            Button(action: onToggleMenuPopover) {
                HStack {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(state.coreConnected && state.isServiceRunning ? p.green : Color.gray)
                            .frame(width: 7, height: 7)
                        Text("\(state.outboundMode.title)模式")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(p.ink1)
                    }
                    Spacer()
                    Text(String(format: "%.1f MB", state.memoryMB))
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(p.ink3)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(p.wellBackground)
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(p.ink3)
            .padding(.horizontal, 10)
            .padding(.bottom, 4)
    }

    private func navRow(_ page: NavPage) -> some View {
        let active = state.currentPage == page
        let key = "page-\(page.rawValue)"
        let hovered = hoveredNavKey == key && !active
        return Button {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.76)) {
                state.currentPage = page
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: page.symbol)
                    .font(.system(size: 14, weight: active ? .semibold : .medium))
                    .frame(width: 18)
                Text(page.title)
                    .font(.system(size: 13.5, weight: active ? .semibold : .medium))
                Spacer()
                Text(page.shortcutLabel)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .opacity(active ? 0.78 : 0.45)
            }
            .foregroundStyle(active ? p.accent : (hovered ? p.ink1 : p.ink2))
            .padding(.horizontal, 11)
            .frame(height: 36)
            .background {
                if active {
                    FluidRefractiveLens(
                        palette: p,
                        cornerRadius: 10,
                        spotlightWidth: 16,
                        spotlightHeight: 2.5,
                        spotlightEdge: .leading
                    )
                    .matchedGeometryEffect(id: "sidebarActivePill", in: sidebarNavNS)
                } else if hovered {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(p.hoverFill)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { inside in
            withAnimation(.easeOut(duration: 0.15)) {
                if inside { hoveredNavKey = key } else if hoveredNavKey == key { hoveredNavKey = nil }
            }
        }
    }

    private var settingsTree: some View {
        let settingsActive = state.currentPage == .settings
        let showHeaderPill = settingsActive && !state.isSettingsExpanded
        let headerKey = "page-settings"
        let headerHovered = hoveredNavKey == headerKey && !showHeaderPill
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.76)) {
                    if state.currentPage != .settings {
                        state.currentPage = .settings
                        state.isSettingsExpanded = true
                    } else {
                        state.isSettingsExpanded.toggle()
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: NavPage.settings.symbol)
                        .font(.system(size: 14, weight: settingsActive ? .semibold : .medium))
                        .frame(width: 18)
                    Text("设置")
                        .font(.system(size: 13.5, weight: settingsActive ? .semibold : .medium))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .rotationEffect(.degrees(state.isSettingsExpanded ? 90 : 0))
                        .opacity(0.65)
                }
                .foregroundStyle(settingsActive ? p.accent : (headerHovered ? p.ink1 : p.ink2))
                .padding(.horizontal, 11)
                .frame(height: 36)
                .background {
                    if showHeaderPill {
                        FluidRefractiveLens(
                            palette: p,
                            cornerRadius: 10,
                            spotlightWidth: 16,
                            spotlightHeight: 2.5,
                            spotlightEdge: .leading
                        )
                        .matchedGeometryEffect(id: "sidebarActivePill", in: sidebarNavNS)
                    } else if settingsActive {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(p.accent.opacity(p.isDark ? 0.10 : 0.06))
                    } else if headerHovered {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(p.hoverFill)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
            .onHover { inside in
                withAnimation(.easeOut(duration: 0.15)) {
                    if inside { hoveredNavKey = headerKey } else if hoveredNavKey == headerKey { hoveredNavKey = nil }
                }
            }

            if state.isSettingsExpanded {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(SettingsSubPage.allCases) { sub in
                        let subActive = settingsActive && state.settingsSubPage == sub
                        let subKey = "sub-\(sub.rawValue)"
                        let subHovered = hoveredNavKey == subKey && !subActive
                        Button {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.76)) {
                                state.currentPage = .settings
                                state.settingsSubPage = sub
                            }
                        } label: {
                            HStack {
                                Text(sub.title)
                                    .font(.system(size: 12.5, weight: subActive ? .semibold : .medium))
                                Spacer()
                            }
                            .foregroundStyle(subActive ? p.accent : (subHovered ? p.ink1 : p.ink2))
                            .padding(.horizontal, 11)
                            .frame(height: 31)
                            .background {
                                if subActive {
                                    FluidRefractiveLens(
                                        palette: p,
                                        cornerRadius: 8.5,
                                        spotlightWidth: 13,
                                        spotlightHeight: 2.2,
                                        spotlightEdge: .leading
                                    )
                                    .matchedGeometryEffect(id: "sidebarActivePill", in: sidebarNavNS)
                                } else if subHovered {
                                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                        .fill(p.hoverFill)
                                }
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .onHover { inside in
                            withAnimation(.easeOut(duration: 0.15)) {
                                if inside { hoveredNavKey = subKey } else if hoveredNavKey == subKey { hoveredNavKey = nil }
                            }
                        }
                    }
                }
                .padding(.leading, 11)
                .overlay(alignment: .leading) {
                    Rectangle().fill(p.hairline).frame(width: 1)
                }
                .padding(.leading, 18)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - Translucent Topbar

    private var topbar: some View {
        let activeLabel: String = {
            if let chain = state.currentActiveChain {
                if let ms = state.currentActiveNodeDelayMs { return "\(chain.groupName) · \(ms)ms" }
                return chain.groupName
            }
            if !state.currentActiveNodeName.isEmpty {
                if let ms = state.currentActiveNodeDelayMs { return "\(state.currentActiveNodeName) · \(ms)ms" }
                return state.currentActiveNodeName
            }
            return "未选择节点"
        }()

        return HStack(spacing: 12) {
            Text(state.currentPage == .settings ? "设置 · \(state.settingsSubPage.title)" : state.currentPage.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.ink1)

            Spacer()

            Button {
                state.currentPage = state.currentActiveChain != nil ? .chains : .proxies
            } label: {
                HStack(spacing: 7) {
                    Circle()
                        .fill(state.coreConnected && state.isServiceRunning ? p.green : (state.activeProfile != nil ? p.accent : Color.gray))
                        .frame(width: 7, height: 7)
                    Text(activeLabel)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(p.ink1)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(p.pillBackground)
                        .overlay(Capsule().strokeBorder(p.cardBorder, lineWidth: 0.7))
                        .shadow(color: p.cardShadow, radius: 6, y: 2)
                )
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                    state.showCommandPalette = true
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .medium))
                    Text("⌘K")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                }
                .foregroundStyle(p.ink2)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(p.pillBackground)
                        .overlay(Capsule().strokeBorder(p.cardBorder, lineWidth: 0.7))
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .frame(height: 52)
        .background(
            ZStack {
                p.topbarBackground
                WindowDragArea()
            }
            .ignoresSafeArea(.all, edges: .top)
        )
        .overlay(alignment: .bottom) {
            Rectangle().fill(p.hairline).frame(height: 0.6)
        }
    }

    // MARK: - Detail View Router (Full-height views avoid nested ScrollViews!)

    @ViewBuilder
    private var contentArea: some View {
        switch state.currentPage {
        case .proxies:
            ProxiesView(state: state)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .chains:
            ProxyChainsView(state: state)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .routing:
            SmartRoutingView(state: state)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .profiles:
            ProfilesView(state: state)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .dashboard:
            ScrollView(.vertical, showsIndicators: true) {
                DashboardView(state: state)
                    .padding(20)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .connections:
            ScrollView(.vertical, showsIndicators: true) {
                ConnectionsView(state: state)
                    .padding(20)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .appflow:
            ScrollView(.vertical, showsIndicators: true) {
                AppFlowView(state: state)
                    .padding(20)
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .settings:
            SettingsView(state: state)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
