import AppKit
import SwiftUI

private struct ScrollActivityObserver: NSViewRepresentable {
    var onScroll: (CGFloat) -> Void

    func makeNSView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.onScroll = onScroll
        return view
    }

    func updateNSView(_ nsView: ObserverView, context: Context) {
        nsView.onScroll = onScroll
        nsView.attachToScrollViewIfNeeded()
    }

    final class ObserverView: NSView {
        var onScroll: ((CGFloat) -> Void)?
        private weak var observedScrollView: NSScrollView?
        private var tokens: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in
                self?.attachToScrollViewIfNeeded()
            }
        }

        func attachToScrollViewIfNeeded() {
            guard observedScrollView == nil else { return }
            var cursor: NSView? = superview
            while let v = cursor {
                if let sv = v as? NSScrollView {
                    observedScrollView = sv
                    sv.contentView.postsBoundsChangedNotifications = true
                    let center = NotificationCenter.default
                    let t1 = center.addObserver(
                        forName: NSView.boundsDidChangeNotification,
                        object: sv.contentView,
                        queue: .main
                    ) { [weak self, weak sv] _ in
                        guard let sv else { return }
                        self?.onScroll?(sv.contentView.bounds.origin.y)
                    }
                    let t2 = center.addObserver(
                        forName: NSScrollView.didLiveScrollNotification,
                        object: sv,
                        queue: .main
                    ) { [weak self, weak sv] _ in
                        guard let sv else { return }
                        self?.onScroll?(sv.contentView.bounds.origin.y)
                    }
                    tokens = [t1, t2]
                    break
                }
                cursor = v.superview
            }
        }

        deinit {
            for t in tokens {
                NotificationCenter.default.removeObserver(t)
            }
        }
    }
}

private struct ProxiesSectionPositionsKey: PreferenceKey {
    static var defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct ProxiesView: View {
    @Bindable var state: AppState
    @State private var collapsedSectionIDs: Set<String> = ["provider-info"]
    @State private var showAllGroupsPopover: Bool = false
    @State private var activeJumpSectionId: String? = nil
    @State private var jumpHUDText: String? = nil
    @State private var jumpHUDTask: Task<Void, Never>? = nil
    @State private var isRegionRailVisible: Bool = false
    @State private var isHoveringRegionRail: Bool = false
    @State private var railHideTask: Task<Void, Never>? = nil
    @State private var lastScrollOffsetY: CGFloat? = nil
    @State private var hoveredGroupTab: String? = nil
    @State private var shareSheetEntry: ProxyConfigEntry? = nil
    @State private var isSearchExpanded: Bool = false
    @FocusState private var isSearchFocused: Bool
    @State private var hoveredToolbarId: String? = nil
    @Namespace private var groupTabNS

    private var p: ThemePalette { state.palette }

    private var activeGroup: ProxyGroupItem? { state.currentGroup }

    private var groupNodes: [ProxyNodeItem] {
        guard let group = activeGroup else { return [] }
        return group.memberNames.map { name in
            if let existing = state.allNodesByName[name] {
                return existing
            }
            let region = ProxyRegionMatcher.match(name: name)
            return ProxyNodeItem(
                name: name,
                protocolName: ProxyRegionMatcher.isBuiltinPolicy(name) ? name : "Proxy",
                server: nil,
                port: nil,
                supportsUdp: true,
                existingDialer: nil,
                regionId: region?.id ?? "other",
                regionLabel: region?.label ?? "其他地区",
                regionFlag: region?.flag
            )
        }
    }

    private var sections: [ProxySectionModel] {
        ProxyRegionMatcher.buildSections(
            nodes: state.sortedNodes(groupNodes),
            mode: state.proxiesGroupMode,
            query: state.proxiesSearchQuery,
            recentNodeNames: state.recentNodeNames
        )
    }

    private var showRegionIndexRail: Bool {
        state.proxiesGroupMode == .region
            && state.proxiesSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && sections.count > 1
    }

    private func isSectionExpanded(_ section: ProxySectionModel) -> Bool {
        guard section.collapsible else { return true }
        return !collapsedSectionIDs.contains(section.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            if state.proxyGroups.isEmpty {
                emptyNoGroupsView
            } else {
                if let err = state.coreErrorMessage, !err.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(p.red)
                        Text(err)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(p.red)
                            .lineLimit(2)
                        Spacer()
                        Button {
                            state.reloadActiveCoreConfig()
                        } label: {
                            Text("重新加载配置")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(p.red))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(p.red.opacity(p.isDark ? 0.14 : 0.08))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(p.red.opacity(0.30), lineWidth: 0.7))
                    )
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                }

                toolbarHeader
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                if state.activeRoutingPackId != followSubscriptionRoutingPackId {
                    HStack(spacing: 8) {
                        Button {
                            state.currentPage = .routing
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.triangle.branch")
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text("智能路由 · \(state.activeRoutingPackDisplayName)")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .opacity(0.65)
                            }
                            .foregroundStyle(p.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(p.accent.opacity(p.isDark ? 0.16 : 0.10))
                                    .overlay(Capsule().strokeBorder(p.accent.opacity(0.28), lineWidth: 0.6))
                            )
                        }
                        .buttonStyle(.plain)
                        .help("点击管理或切换智能路由方案")
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 6)
                }

                groupTabStrip
                    .padding(.bottom, 6)

                if let group = activeGroup {
                    groupSummaryStrip(group)
                        .padding(.horizontal, 18)
                        .padding(.bottom, 8)

                    if group.name == chainAggregateGroupName {
                        chainAggregateBanner(group)
                            .padding(.horizontal, 18)
                            .padding(.bottom, 8)
                    }

                    ScrollViewReader { proxy in
                        ZStack(alignment: .topTrailing) {
                            ScrollView(.vertical, showsIndicators: true) {
                                if sections.isEmpty {
                                    emptySearchResultView
                                } else {
                                    LazyVStack(alignment: .leading, spacing: 10) {
                                        ForEach(sections) { section in
                                            sectionBlock(section, group: group)
                                                .id("section-\(section.id)")
                                        }
                                        Spacer(minLength: 28)
                                    }
                                    .padding(.horizontal, 18)
                                    .padding(.top, 4)
                                    .background(
                                        ScrollActivityObserver { offsetY in
                                            handleScrollOffsetChange(offsetY)
                                        }
                                    )
                                }
                            }
                            .coordinateSpace(name: "proxiesScrollSpace")
                            .onPreferenceChange(ProxiesSectionPositionsKey.self) { positions in
                                updateActiveSectionFromPositions(positions)
                            }

                            if showRegionIndexRail {
                                regionQuickNavRail(using: proxy)
                                    .padding(.trailing, 14)
                                    .padding(.top, 8)
                                    .padding(.bottom, 16)
                                    .opacity(isRegionRailVisible ? 1 : 0)
                                    .offset(x: isRegionRailVisible ? 0 : 18)
                                    .allowsHitTesting(isRegionRailVisible)
                                    .animation(.spring(response: 0.24, dampingFraction: 0.86), value: isRegionRailVisible)
                            }

                            if let hud = jumpHUDText {
                                Text(hud)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(p.accent)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule()
                                            .fill(p.pillBackground)
                                            .overlay(Capsule().strokeBorder(p.accent.opacity(0.40), lineWidth: 0.9))
                                            .shadow(color: p.accent.opacity(0.22), radius: 12, y: 4)
                                    )
                                    .padding(.top, 10)
                                    .padding(.trailing, isRegionRailVisible ? 92 : 24)
                                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                                    .allowsHitTesting(false)
                            }
                        }
                        .onChange(of: state.locateNodeRequestId) { _, _ in
                            scrollToSelected(in: group, using: proxy)
                        }
                        .onChange(of: state.selectedGroupName) { _, _ in
                            resetRegionRailState()
                        }
                        .onChange(of: state.proxiesGroupMode) { _, _ in
                            resetRegionRailState()
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .sheet(item: $shareSheetEntry) { entry in
            ProxyShareSheet(entry: entry, state: state)
        }
    }

    // MARK: - Unified Frosted Glass Ribbon Toolbar

    private var toolbarIconPrimary: Color {
        p.isDark ? .white : Color(hex: "#151720")
    }

    private var toolbarIconMuted: Color {
        toolbarIconPrimary.opacity(p.isDark ? 0.72 : 0.68)
    }

    private var toolbarHoverFill: Color {
        p.isDark ? Color.white.opacity(0.065) : Color(hex: "#161822").opacity(0.045)
    }

    private var toolbarGlassFill: Color {
        p.isDark ? Color(red: 52/255, green: 56/255, blue: 68/255).opacity(0.41) : Color.white.opacity(0.54)
    }

    private var toolbarRimGradient: LinearGradient {
        LinearGradient(
            stops: p.isDark ? [
                .init(color: Color(red: 182/255, green: 224/255, blue: 255/255).opacity(0.86), location: 0.0),
                .init(color: Color.white.opacity(0.26), location: 0.18),
                .init(color: Color.white.opacity(0.09), location: 0.56),
                .init(color: Color(red: 255/255, green: 214/255, blue: 178/255).opacity(0.34), location: 1.0)
            ] : [
                .init(color: Color.white.opacity(0.98), location: 0.0),
                .init(color: Color.white.opacity(0.88), location: 0.18),
                .init(color: Color(red: 22/255, green: 24/255, blue: 34/255).opacity(0.085), location: 0.56),
                .init(color: Color(red: 120/255, green: 140/255, blue: 180/255).opacity(0.28), location: 1.0)
            ],
            startPoint: UnitPoint(x: 0.05, y: 0.22),
            endPoint: UnitPoint(x: 0.97, y: 0.86)
        )
    }

    private var toolbarHeader: some View {
        let isRegion = state.proxiesGroupMode == .region
        let isCard = state.proxiesLayoutMode == .card
        let testingCurrent = state.testingGroupName != nil && state.testingGroupName == activeGroup?.name
        let testingPurity = state.isTestingBatchPurity

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                toolbarSearchOrb

                HStack(spacing: 2) {
                    toolbarNodeButton(
                        id: "locate",
                        help: "定位当前节点",
                        isActive: false
                    ) {
                        state.triggerLocateSelectedNode()
                    } label: {
                        ProxiesToolbarIconView(kind: .locate, size: 18)
                    }

                    toolbarNodeButton(
                        id: "view",
                        help: isRegion ? "按地区分组" : "全部节点",
                        isActive: !isRegion
                    ) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                            state.toggleProxiesViewMode()
                        }
                    } label: {
                        ProxiesToolbarIconView(kind: isRegion ? .region : .all, size: 18)
                    }

                    toolbarNodeButton(
                        id: "layout",
                        help: isCard ? "按块显示" : "列表显示",
                        isActive: !isCard
                    ) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                            state.toggleProxiesLayoutMode()
                        }
                    } label: {
                        ProxiesToolbarIconView(kind: isCard ? .card : .list, size: 18)
                    }

                    toolbarSortButton

                    toolbarNodeButton(
                        id: "chains",
                        help: "链式代理",
                        isActive: false
                    ) {
                        state.currentPage = .chains
                    } label: {
                        ProxiesToolbarIconView(kind: .mobius, size: 18)
                    }

                    toolbarNodeButton(
                        id: "purity",
                        help: testingPurity
                            ? "纯净测试中 (\(state.purityCompletedCount)/\(state.purityTotalCount)) · 点击取消"
                            : "纯净测试",
                        isActive: testingPurity,
                        compactActive: testingPurity
                    ) {
                        state.batchPurityTestCurrentGroup()
                    } label: {
                        if testingPurity {
                            HStack(spacing: 4) {
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(toolbarIconPrimary)
                                if state.purityTotalCount > 0 {
                                    Text("\(state.purityCompletedCount)/\(state.purityTotalCount)")
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                }
                            }
                        } else {
                            ProxiesToolbarIconView(kind: .quality, size: 18)
                        }
                    }

                    toolbarNodeButton(
                        id: "delay",
                        help: testingCurrent ? "正在测试延迟…" : "延迟测试",
                        isActive: true,
                        disabled: testingCurrent
                    ) {
                        state.delayTestCurrentGroup()
                    } label: {
                        if testingCurrent {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(toolbarIconPrimary)
                        } else {
                            ProxiesToolbarIconView(kind: .bolt, size: 18)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 38)
                .background(
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().fill(toolbarGlassFill))
                )
                .overlay(Capsule().strokeBorder(toolbarRimGradient, lineWidth: 1.0))
                .shadow(color: Color.black.opacity(p.isDark ? 0.36 : 0.10), radius: p.isDark ? 14 : 12, y: 4)
            }
            .padding(.vertical, 4)
        }
        .onChange(of: isSearchFocused) { _, focused in
            if !focused && isSearchExpanded && state.proxiesSearchQuery.isEmpty {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    isSearchExpanded = false
                }
            }
        }
    }

    private var toolbarSearchOrb: some View {
        let showExpanded = isSearchExpanded || !state.proxiesSearchQuery.isEmpty
        return HStack(spacing: showExpanded ? 8 : 0) {
            ProxiesToolbarIconView(kind: .search, size: showExpanded ? 17 : 18)
                .foregroundStyle(showExpanded || hoveredToolbarId == "search" ? toolbarIconPrimary : toolbarIconMuted)

            if showExpanded {
                TextField("搜索", text: $state.proxiesSearchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(p.ink1)
                    .focused($isSearchFocused)
                    .onExitCommand {
                        state.proxiesSearchQuery = ""
                        isSearchFocused = false
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            isSearchExpanded = false
                        }
                    }

                Button {
                    state.proxiesSearchQuery = ""
                    isSearchFocused = false
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        isSearchExpanded = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(p.ink2)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(toolbarHoverFill))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, showExpanded ? 12 : 0)
        .frame(width: showExpanded ? 204 : 38, height: 38)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(toolbarGlassFill))
        )
        .overlay(Capsule().strokeBorder(toolbarRimGradient, lineWidth: 1.0))
        .shadow(color: Color.black.opacity(p.isDark ? 0.36 : 0.10), radius: p.isDark ? 14 : 12, y: 4)
        .contentShape(Capsule())
        .onHover { inside in
            if inside {
                hoveredToolbarId = "search"
            } else if hoveredToolbarId == "search" {
                hoveredToolbarId = nil
            }
        }
        .onTapGesture {
            guard !showExpanded else { return }
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                isSearchExpanded = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                isSearchFocused = true
            }
        }
        .help("搜索")
    }

    private func toolbarNodeButton<Label: View>(
        id: String,
        help: String,
        isActive: Bool,
        compactActive: Bool = false,
        disabled: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) -> some View {
        let hovered = hoveredToolbarId == id
        let fg = (isActive || hovered) ? toolbarIconPrimary : toolbarIconMuted
        return Button(action: action) {
            label()
                .foregroundStyle(fg)
                .padding(.horizontal, 12)
                .frame(minWidth: compactActive ? 0 : 44, minHeight: 32, maxHeight: 32)
                .background(
                    Capsule()
                        .fill(hovered ? toolbarHoverFill : Color.clear)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .onHover { inside in
            withAnimation(.easeOut(duration: 0.14)) {
                if inside {
                    hoveredToolbarId = id
                } else if hoveredToolbarId == id {
                    hoveredToolbarId = nil
                }
            }
        }
        .help(help)
    }

    private var toolbarSortButton: some View {
        let isActive = state.proxiesSortType != .none
        let asc = state.proxiesSortAscending
        let hovered = hoveredToolbarId == "sort"
        let fg = (isActive || hovered) ? toolbarIconPrimary : toolbarIconMuted
        let arrow = asc ? "↑" : "↓"

        return Button {
            withAnimation(.easeOut(duration: 0.16)) {
                state.handleProxiesSortLeftClick()
            }
        } label: {
            HStack(spacing: 4) {
                ProxiesToolbarIconView(
                    kind: isActive ? (asc ? .sortBareAsc : .sortBareDesc) : (asc ? .sortAsc : .sortDesc),
                    size: isActive ? 15 : 18
                )
                if isActive {
                    Text("\(state.proxiesSortType.shortLabel)\(arrow)")
                        .font(.system(size: 11, weight: .medium))
                }
            }
            .foregroundStyle(fg)
            .padding(.horizontal, 12)
            .frame(minWidth: isActive ? 0 : 44, minHeight: 32, maxHeight: 32)
            .background(
                Capsule()
                    .fill(hovered ? toolbarHoverFill : Color.clear)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            withAnimation(.easeOut(duration: 0.14)) {
                if inside {
                    hoveredToolbarId = "sort"
                } else if hoveredToolbarId == "sort" {
                    hoveredToolbarId = nil
                }
            }
        }
        .help("左键升/降序 · 右键选排序方式")
        .contextMenu {
            ForEach(ProxiesSortType.allCases) { sortOption in
                Button {
                    state.selectProxiesSortType(sortOption)
                } label: {
                    if state.proxiesSortType == sortOption {
                        Label(sortOption.menuTitle, systemImage: "checkmark")
                    } else {
                        Text(sortOption.menuTitle)
                    }
                }
            }
            Divider()
            Button {
                state.toggleProxiesSortDirection()
            } label: {
                Text(asc ? "升序 (ASC) ↑" : "降序 (DESC) ↓")
            }
        }
    }

    // MARK: - Proxy Group Tab Bar (Windows ProxiesTabView._buildTabs)

    private var groupTabStrip: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(state.proxyGroups) { group in
                        let selected = activeGroup?.name == group.name
                        let hovered = hoveredGroupTab == group.name && !selected
                        Button {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.74)) {
                                state.selectGroup(group.name)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                if group.name == chainAggregateGroupName {
                                    ProxiesToolbarIconView(kind: .mobius, size: 14)
                                }
                                Text(group.name)
                                    .font(.system(size: 13, weight: selected ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(selected ? p.accent : (hovered ? p.ink1 : p.ink2))
                            .padding(.horizontal, 13)
                            .frame(height: 33)
                            .background {
                                if selected {
                                    FluidRefractiveLens(
                                        palette: p,
                                        cornerRadius: 10,
                                        spotlightWidth: 20,
                                        spotlightHeight: 2.2,
                                        spotlightEdge: .top
                                    )
                                    .matchedGeometryEffect(id: "proxiesGroupTab", in: groupTabNS)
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
                                if inside { hoveredGroupTab = group.name } else if hoveredGroupTab == group.name { hoveredGroupTab = nil }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 3)
            }

            if state.proxyGroups.count > 3 {
                Button {
                    showAllGroupsPopover.toggle()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.ink2)
                        .frame(width: 28, height: 28)
                        .background(
                            Capsule()
                                .fill(p.pillBackground)
                                .overlay(Capsule().strokeBorder(p.cardBorder, lineWidth: 0.7))
                        )
                }
                .buttonStyle(.plain)
                .padding(.trailing, 18)
                .help("查看全部代理组")
                .popover(isPresented: $showAllGroupsPopover, arrowEdge: .bottom) {
                    allGroupsPopoverContent
                }
            }
        }
    }

    private var allGroupsPopoverContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("代理组（\(state.proxyGroups.count)）")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(p.ink1)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                ForEach(state.proxyGroups) { group in
                    let sel = activeGroup?.name == group.name
                    Button {
                        state.selectGroup(group.name)
                        showAllGroupsPopover = false
                    } label: {
                        Text(group.name)
                            .font(.system(size: 12.5, weight: sel ? .semibold : .medium))
                            .foregroundStyle(sel ? p.accent : p.ink1)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(sel ? p.accent.opacity(0.14) : p.wellBackground)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(width: 360)
    }

    // MARK: - Current Group Info & Selected Node Strip

    private func groupSummaryStrip(_ group: ProxyGroupItem) -> some View {
        let selectedName = state.selectedNodeName(inGroup: group.name) ?? group.now ?? "未选择"
        let selectedDelay = state.nodeDelays[selectedName]

        return HStack(spacing: 10) {
            Text(group.type.displayLabel)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(p.accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(p.accent.opacity(p.isDark ? 0.18 : 0.10)))

            HStack(spacing: 5) {
                Text("当前已选：")
                    .font(.system(size: 12))
                    .foregroundStyle(p.ink3)
                Button {
                    state.triggerLocateSelectedNode()
                } label: {
                    HStack(spacing: 5) {
                        Circle().fill(p.green).frame(width: 6, height: 6)
                        Text(selectedName)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                            .lineLimit(1)
                        if let d = selectedDelay, d > 0 {
                            Text("\(d) ms")
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(delayColor(d))
                        }
                    }
                }
                .buttonStyle(.plain)
                .help("点击定位该节点")
            }

            Spacer()

            Text("共 \(group.memberNames.count) 个节点")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(p.ink3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(p.wellBackground.opacity(0.75))
        )
    }

    private func chainAggregateBanner(_ group: ProxyGroupItem) -> some View {
        let selectedChainName = state.selectedNodeName(inGroup: group.name) ?? group.now
        return HStack(spacing: 10) {
            Image(systemName: "infinity")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.accent)
            Text("选择链式出口后可将其设为当前主策略组出口，或前往工作台编排入口与落地节点。")
                .font(.system(size: 12))
                .foregroundStyle(p.ink2)
                .lineLimit(1)
            Spacer()
            if let chName = selectedChainName,
               let chain = state.chainsForActiveProfile.first(where: { $0.groupName == chName }) {
                Button {
                    state.setChainAsCurrentEgress(id: chain.id)
                } label: {
                    Text("设为当前出口")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.accent))
                }
                .buttonStyle(.plain)
            }
            Button {
                state.currentPage = .chains
            } label: {
                Text("管理链式代理")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(p.ink1)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(p.thumbBackground)
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .surfaceCard(palette: p, cornerRadius: 14)
    }

    // MARK: - Right-Side Quick-Jump Region Navigation Rail

    private func shortRegionNavLabel(_ section: ProxySectionModel) -> String {
        switch section.id {
        case "recent": return "最近"
        case "region-chain": return "链式"
        case "region-other": return "其他"
        case "provider-info": return "信息"
        default:
            let t = section.title ?? ""
            if t.count > 4 { return String(t.prefix(3)) }
            return t
        }
    }

    private func handleScrollOffsetChange(_ newY: CGFloat) {
        guard showRegionIndexRail else { return }
        if let prevY = lastScrollOffsetY {
            if abs(newY - prevY) > 1.5 {
                lastScrollOffsetY = newY
                revealRegionRailAndScheduleHide()
            }
        } else {
            lastScrollOffsetY = newY
            if abs(newY) > 4.0 {
                revealRegionRailAndScheduleHide()
            }
        }
    }

    private func updateActiveSectionFromPositions(_ positions: [String: CGFloat]) {
        guard jumpHUDText == nil, !positions.isEmpty else { return }
        let orderedIds = sections.compactMap { $0.title != nil ? $0.id : nil }
        let passed = orderedIds.compactMap { id -> (String, CGFloat)? in
            guard let y = positions[id], y <= 40 else { return nil }
            return (id, y)
        }
        if let best = passed.max(by: { $0.1 < $1.1 }) {
            activeJumpSectionId = best.0
        } else if let firstVisible = orderedIds.compactMap({ id -> (String, CGFloat)? in
            guard let y = positions[id] else { return nil }
            return (id, y)
        }).min(by: { $0.1 < $1.1 }) {
            activeJumpSectionId = firstVisible.0
        }
    }

    private func revealRegionRailAndScheduleHide() {
        if !isRegionRailVisible {
            isRegionRailVisible = true
        }
        scheduleRegionRailHide(afterSeconds: 2.0)
    }

    private func scheduleRegionRailHide(afterSeconds: Double) {
        railHideTask?.cancel()
        guard !isHoveringRegionRail else { return }
        let ns = UInt64(afterSeconds * 1_000_000_000)
        railHideTask = Task {
            try? await Task.sleep(nanoseconds: ns)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                if !isHoveringRegionRail {
                    isRegionRailVisible = false
                }
            }
        }
    }

    private func resetRegionRailState() {
        railHideTask?.cancel()
        lastScrollOffsetY = nil
        isHoveringRegionRail = false
        isRegionRailVisible = false
        activeJumpSectionId = sections.first(where: { $0.title != nil })?.id
    }

    private func jumpToSection(_ section: ProxySectionModel, using proxy: ScrollViewProxy) {
        collapsedSectionIDs.remove(section.id)
        activeJumpSectionId = section.id
        revealRegionRailAndScheduleHide()
        withAnimation(.easeInOut(duration: 0.22)) {
            proxy.scrollTo("section-\(section.id)", anchor: .top)
        }
        jumpHUDTask?.cancel()
        withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
            jumpHUDText = "\(section.title ?? "") · \(section.members.count) 个节点"
        }
        jumpHUDTask = Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.2)) {
                    jumpHUDText = nil
                }
            }
        }
    }

    private func regionQuickNavRail(using proxy: ScrollViewProxy) -> some View {
        let navSections = sections.filter { $0.title != nil }
        return ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 2) {
                ForEach(navSections) { section in
                    let active = (activeJumpSectionId ?? navSections.first?.id) == section.id
                    Button {
                        jumpToSection(section, using: proxy)
                    } label: {
                        Text(shortRegionNavLabel(section))
                            .font(.system(size: 11, weight: active ? .bold : .medium))
                            .foregroundStyle(active ? p.accent : p.ink2)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .padding(.horizontal, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(active ? p.accent.opacity(p.isDark ? 0.22 : 0.14) : .clear)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("快速跳转至「\(section.title ?? "")」（\(section.members.count) 个节点）")
                }
            }
            .padding(5)
        }
        .frame(width: 68)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(p.pillBackground.opacity(0.95))
        )
        .surfaceCard(palette: p, cornerRadius: 14)
        .shadow(color: Color.black.opacity(p.isDark ? 0.36 : 0.12), radius: 14, y: 6)
        .onHover { hovering in
            isHoveringRegionRail = hovering
            if hovering {
                railHideTask?.cancel()
            } else {
                scheduleRegionRailHide(afterSeconds: 2.0)
            }
        }
    }

    // MARK: - Section & Nodes Rendering (Clean Typography, Zero Flags)

    private func sectionBlock(_ section: ProxySectionModel, group: ProxyGroupItem) -> some View {
        let expanded = isSectionExpanded(section)
        return VStack(alignment: .leading, spacing: 8) {
            if let title = section.title {
                Button {
                    guard section.collapsible else { return }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        if collapsedSectionIDs.contains(section.id) {
                            collapsedSectionIDs.remove(section.id)
                        } else {
                            collapsedSectionIDs.insert(section.id)
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if section.id == "recent" {
                            TintedIconBadge(color: p.accent, systemName: "clock.arrow.circlepath", isDark: p.isDark, size: 24)
                        } else if section.id == "region-chain" {
                            TintedIconBadge(color: p.accent, systemName: "infinity", isDark: p.isDark, size: 24)
                        } else if section.id == "provider-info" {
                            TintedIconBadge(color: p.ink3, systemName: "info.circle", isDark: p.isDark, size: 24)
                        } else {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(p.accent)
                                .frame(width: 3.5, height: 14)
                                .padding(.leading, 2)
                        }
                        Text(title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                        Text("\(section.members.count)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(p.ink3)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(p.wellBackground)
                            )
                        Spacer()
                        if section.collapsible {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(p.ink3)
                                .rotationEffect(.degrees(expanded ? 90 : 0))
                        }
                    }
                    .frame(height: 34)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: ProxiesSectionPositionsKey.self,
                            value: [section.id: geo.frame(in: .named("proxiesScrollSpace")).minY]
                        )
                    }
                )
            }

            if expanded {
                if state.proxiesLayoutMode == .list {
                    VStack(spacing: 5) {
                        ForEach(section.members) { node in
                            proxyListRow(node, in: group)
                                .id("node-\(section.id)-\(group.name)-\(node.name)")
                        }
                    }
                } else {
                    let columns = [GridItem(.adaptive(minimum: 220), spacing: 9)]
                    LazyVGrid(columns: columns, spacing: 9) {
                        ForEach(section.members) { node in
                            proxyCard(node, in: group)
                                .id("node-\(section.id)-\(group.name)-\(node.name)")
                        }
                    }
                }
            }
        }
    }

    // MARK: - Windows-Matched Compact ProxyCard (78pt)

    private func proxyCard(_ node: ProxyNodeItem, in group: ProxyGroupItem) -> some View {
        let selectedName = state.selectedNodeName(inGroup: group.name) ?? group.now
        let isSelected = selectedName == node.name
        let directDelay = state.nodeDelays[node.name]
        let delay: Int? = {
            if let directDelay { return directDelay }
            if node.isChain, let ch = state.chainsForActiveProfile.first(where: { $0.groupName == node.name }) {
                return state.estimatedChainDelayMs(for: ch)
            }
            return nil
        }()
        let risk = state.freshRiskScore(for: node.name)

        return Button {
            state.selectProxy(groupName: group.name, nodeName: node.name)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 6) {
                    if node.isChain {
                        Image(systemName: "infinity")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(p.accent)
                            .padding(.top, 2)
                    }
                    Text(node.name)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(p.ink1)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    if isSelected {
                        ZStack {
                            Circle().fill(p.accent).frame(width: 16, height: 16)
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    Text(node.protocolName)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(p.ink3)
                        .lineLimit(1)
                    Spacer()
                    if let risk {
                        let color = risk <= 30 ? p.green : (risk <= 60 ? p.orange : p.red)
                        Text("\(risk)/100")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(color)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(RoundedRectangle(cornerRadius: 5).fill(color.opacity(0.12)))
                    }
                    delayControl(nodeName: node.name, delay: delay)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(height: 78)
            .surfaceCard(
                palette: p,
                cornerRadius: 14,
                highlight: isSelected ? p.accent : nil,
                hoverLift: true
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            nodeContextMenuItems(for: node, in: group)
        }
    }

    // MARK: - Windows-Matched Compact ProxyRow (44pt)

    private func proxyListRow(_ node: ProxyNodeItem, in group: ProxyGroupItem) -> some View {
        let selectedName = state.selectedNodeName(inGroup: group.name) ?? group.now
        let isSelected = selectedName == node.name
        let directDelay = state.nodeDelays[node.name]
        let risk = state.freshRiskScore(for: node.name)
        let delay: Int? = {
            if let directDelay { return directDelay }
            if node.isChain, let ch = state.chainsForActiveProfile.first(where: { $0.groupName == node.name }) {
                return state.estimatedChainDelayMs(for: ch)
            }
            return nil
        }()

        return Button {
            state.selectProxy(groupName: group.name, nodeName: node.name)
        } label: {
            HStack(spacing: 8) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(p.accent)
                        .frame(width: 16)
                }
                if node.isChain {
                    Image(systemName: "infinity")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.accent)
                }
                Text(node.name)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(p.ink1)
                    .lineLimit(1)
                Spacer()
                Text(node.protocolName)
                    .font(.system(size: 11.5))
                    .foregroundStyle(p.ink3)
                    .lineLimit(1)
                if let risk {
                    let color = risk <= 30 ? p.green : (risk <= 60 ? p.orange : p.red)
                    Text("\(risk)/100")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(color)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(RoundedRectangle(cornerRadius: 5).fill(color.opacity(0.12)))
                }
                delayControl(nodeName: node.name, delay: delay)
                    .frame(width: 68, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .surfaceCard(
                palette: p,
                cornerRadius: 11,
                highlight: isSelected ? p.accent : nil
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            nodeContextMenuItems(for: node, in: group)
        }
    }

    @ViewBuilder
    private func nodeContextMenuItems(for node: ProxyNodeItem, in group: ProxyGroupItem) -> some View {
        if !ProxyShareCodec.isBuiltinPolicy(node.name) {
            Button {
                if let entry = state.resolveProxyConfigEntry(forNodeName: node.name) {
                    shareSheetEntry = entry
                } else {
                    state.showToast("无法获取该节点的详细配置", isError: true)
                }
            } label: {
                Label("分享节点（二维码 / 链接）", systemImage: "qrcode")
            }
            Button {
                state.copyNodeShareLink(node.name)
            } label: {
                Label("复制分享链接", systemImage: "link")
            }
            Button {
                state.copyNodeYAML(node.name)
            } label: {
                Label("复制节点配置 (YAML)", systemImage: "doc.text")
            }
        }
        Button {
            state.copyNodeName(node.name)
        } label: {
            Label("复制节点名称", systemImage: "doc.on.doc")
        }
        Divider()
        Button {
            state.pasteNodesFromClipboard(intoGroup: group.name)
        } label: {
            Label("粘贴导入节点", systemImage: "doc.on.clipboard")
        }
        Divider()
        Button {
            state.delayTestSingleNode(node.name)
        } label: {
            Label("测试节点延迟", systemImage: "bolt")
        }
    }

    @ViewBuilder
    private func delayControl(nodeName: String, delay: Int?) -> some View {
        if delay == 0 {
            ProgressView()
                .controlSize(.mini)
                .frame(width: 16, height: 16)
        } else if let ms = delay {
            Button {
                state.delayTestSingleNode(nodeName)
            } label: {
                Text(ms > 0 ? "\(ms) ms" : "Timeout")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(ms > 0 ? delayColor(ms) : p.red)
            }
            .buttonStyle(.plain)
            .help("点击重新测速")
        } else {
            Button {
                state.delayTestSingleNode(nodeName)
            } label: {
                Image(systemName: "bolt")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(p.ink3)
                    .frame(width: 20, height: 18)
            }
            .buttonStyle(.plain)
            .help("测试当前节点延迟")
        }
    }

    private func delayColor(_ ms: Int) -> Color {
        if ms < 120 { return p.green }
        if ms < 280 { return p.orange }
        return p.red
    }

    private func scrollToSelected(in group: ProxyGroupItem, using proxy: ScrollViewProxy) {
        guard let selectedName = state.selectedNodeName(inGroup: group.name) ?? group.now,
              !selectedName.isEmpty else {
            state.showToast("当前组暂无已选节点")
            return
        }
        // Prefer scrolling to the node inside its primary region/chain section (fallback to recent)
        let containing = sections.first(where: { $0.id != "recent" && $0.members.contains(where: { $0.name == selectedName }) })
            ?? sections.first(where: { $0.members.contains(where: { $0.name == selectedName }) })
        if let containing {
            collapsedSectionIDs.remove(containing.id)
            activeJumpSectionId = containing.id
            withAnimation(.easeInOut(duration: 0.30)) {
                proxy.scrollTo("node-\(containing.id)-\(group.name)-\(selectedName)", anchor: .center)
            }
        }
    }

    // MARK: - Empty States

    private var emptyNoGroupsView: some View {
        VStack(spacing: 14) {
            TintedIconBadge(color: p.accent, systemName: "globe", isDark: p.isDark, size: 54)
            Text("暂无代理组与节点")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(p.ink1)
            Text("当前未加载有效配置文件。请先前往「配置」添加订阅链接或导入本地 Clash / Mihomo YAML。")
                .font(.system(size: 13))
                .foregroundStyle(p.ink2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            Button {
                state.currentPage = .profiles
            } label: {
                Text("前往配置导入")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(p.accent))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    private var emptySearchResultView: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(p.ink3)
            Text("未找到匹配「\(state.proxiesSearchQuery)」的节点")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(p.ink1)
            Button {
                state.proxiesSearchQuery = ""
            } label: {
                Text("清除搜索条件")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(p.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(p.accent.opacity(0.12)))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
    }
}
