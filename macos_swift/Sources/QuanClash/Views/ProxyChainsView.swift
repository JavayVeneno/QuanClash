import AppKit
import SwiftUI

struct ProxyChainsView: View {
    @Bindable var state: AppState

    // Node Pool Filters
    @State private var selectedRegionId: String = "all"
    @State private var poolSearchQuery: String = ""
    @State private var onlyUDP: Bool = false
    @State private var poolSort: ChainPoolSort = .delay

    // Interactive Workbench Overlays & Feedback
    @State private var isEntryDropTargeted: Bool = false
    @State private var isExitDropTargeted: Bool = false
    @State private var isPoolDropTargeted: Bool = false
    @State private var flashingTargetKey: String? = nil
    @State private var showYAMLSheet: Bool = false
    @State private var yamlPreviewChainId: UUID? = nil
    @State private var showRenameAlert: Bool = false
    @State private var renameTargetChainId: UUID? = nil
    @State private var renameDraftText: String = ""
    @State private var deleteCandidate: ProxyChainModel? = nil
    @State private var pendingSwitchChainId: UUID? = nil
    @State private var showPoolRegionsPopover: Bool = false
    @State private var regionScrollIndex: Int = 0
    @State private var discoveredExpanded: Bool = true
    @State private var managedExitSearch: String = ""

    private var p: ThemePalette { state.palette }

    private var chains: [ProxyChainModel] { state.chainsForActiveProfile }

    private var activeChainId: UUID? {
        if state.selectedDiscoveredChainId != nil {
            return nil
        }
        if let id = state.selectedChainId, chains.contains(where: { $0.id == id }) {
            return id
        }
        return chains.first?.id
    }

    private var selectedDiscoveredChain: DiscoveredSubscriptionChain? {
        guard let id = state.selectedDiscoveredChainId else { return nil }
        return state.discoveredSubscriptionChains.first { $0.id == id }
    }

    private var workingChain: ProxyChainModel? {
        guard let id = activeChainId else { return nil }
        return state.workingChain(for: id)
    }

    private var isDirty: Bool {
        guard let id = activeChainId else { return false }
        return state.isChainDirty(id)
    }

    private var validationIssues: [ChainValidationIssue] {
        guard let chain = workingChain else { return [] }
        return ProxyChainYAMLGenerator.validate(
            chain: chain,
            knownNodes: state.allNodesByName,
            strictDNS: state.dnsSecurityMode == .proxyOnly || state.autoManageDNS
        )
    }

    private var availablePoolNodes: [ProxyNodeItem] {
        state.baseNodes.filter {
            !ProxyRegionMatcher.isBuiltinPolicy($0.name)
                && !$0.isChain
                && !ProxyRegionMatcher.isProviderInfoNode($0.name)
        }
    }

    private var poolRegions: [(id: String, label: String)] {
        var seen = Set<String>()
        var list: [(String, String)] = []
        var hasOther = false
        for node in availablePoolNodes {
            if node.regionId == "other" {
                hasOther = true
            } else if !seen.contains(node.regionId) {
                seen.insert(node.regionId)
                list.append((node.regionId, node.regionLabel))
            }
        }
        if hasOther {
            list.append(("other", "其他地区"))
        }
        return list
    }

    private var filteredPoolNodes: [ProxyNodeItem] {
        let q = poolSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = availablePoolNodes.filter { item in
            if selectedRegionId != "all" && item.regionId != selectedRegionId { return false }
            if onlyUDP && !item.supportsUdp { return false }
            if !q.isEmpty {
                let hit = item.name.lowercased().contains(q)
                    || item.protocolName.lowercased().contains(q)
                    || item.regionLabel.lowercased().contains(q)
                if !hit { return false }
            }
            return true
        }
        return filtered.sorted { a, b in
            if poolSort == .delay {
                let da = (state.nodeDelays[a.name].flatMap { $0 > 0 ? $0 : nil }) ?? 999_999
                let db = (state.nodeDelays[b.name].flatMap { $0 > 0 ? $0 : nil }) ?? 999_999
                if da != db { return da < db }
            }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    var body: some View {
        Group {
            if state.activeProfile == nil {
                noActiveProfileState
            } else {
                HStack(spacing: 0) {
                    // PART 1: Left Chain List Sidebar
                    chainListSidebar
                        .frame(width: 226)
                        .background(p.cardGradient)
                        .overlay(alignment: .trailing) {
                            Rectangle().fill(p.hairline).frame(width: 0.7)
                        }

                    // PART 2 + PART 3: Right Workbench (Toolbar + Dual-Hop Orchestration + Node Pool)
                    VStack(spacing: 0) {
                        workbenchToolbar

                        ZStack {
                            VStack(spacing: 0) {
                                if workingChain != nil, !validationIssues.isEmpty {
                                    issuesBanner
                                }

                                if let discovered = selectedDiscoveredChain {
                                    managedNativeChainCanvas(chain: discovered)
                                } else if let chain = workingChain {
                                    // PART 2: Entry & Exit Orchestration Area
                                    orchestrationCanvas(chain: chain)
                                        .frame(height: 256)
                                        .padding(.horizontal, 16)
                                        .padding(.top, 12)
                                        .padding(.bottom, 8)

                                    Rectangle()
                                        .fill(p.hairline)
                                        .frame(height: 0.6)
                                        .padding(.horizontal, 16)

                                    // PART 3: Searchable & Filterable Real Node Pool
                                    nodePoolPane(chain: chain)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                } else {
                                    emptyChainsState
                                }
                            }

                            if !state.chainsEnabledForActiveProfile {
                                disabledOverlay
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .surfaceCard(palette: p, cornerRadius: 20)
                .padding(16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showYAMLSheet) {
            if let targetId = yamlPreviewChainId ?? activeChainId,
               let chain = state.workingChain(for: targetId) {
                yamlPreviewSheet(chain: chain)
            }
        }
        .alert("重命名链式代理", isPresented: $showRenameAlert) {
            TextField("链式代理名称", text: $renameDraftText)
            Button("取消", role: .cancel) { renameTargetChainId = nil }
            Button("确定") {
                if let id = renameTargetChainId ?? activeChainId {
                    let trimmed = renameDraftText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        state.updateChainDraft(id: id) { $0.name = trimmed }
                    }
                }
                renameTargetChainId = nil
            }
        } message: {
            Text("修改后将标记为未保存草稿，点击「应用」即可更新对应的代理组名称。")
        }
        .alert(
            "确认删除链式代理？",
            isPresented: Binding(
                get: { deleteCandidate != nil },
                set: { if !$0 { deleteCandidate = nil } }
            ),
            presenting: deleteCandidate
        ) { target in
            Button("取消", role: .cancel) { deleteCandidate = nil }
            Button("删除", role: .destructive) {
                state.deleteChain(id: target.id)
                deleteCandidate = nil
            }
        } message: { target in
            Text("将删除「\(target.groupName)」并从当前配置的代理组中移除。")
        }
        .alert(
            "当前链有未保存修改",
            isPresented: Binding(
                get: { pendingSwitchChainId != nil },
                set: { if !$0 { pendingSwitchChainId = nil } }
            )
        ) {
            Button("取消", role: .cancel) { pendingSwitchChainId = nil }
            Button("放弃修改并切换", role: .destructive) {
                if let cur = activeChainId { state.discardChainDraft(id: cur) }
                if let next = pendingSwitchChainId { state.selectedChainId = next }
                pendingSwitchChainId = nil
            }
            Button("应用并切换") {
                if let cur = activeChainId, state.applyChainDraft(id: cur), let next = pendingSwitchChainId {
                    state.selectedChainId = next
                }
                pendingSwitchChainId = nil
            }
        } message: {
            Text("「\(workingChain?.groupName ?? "")」的草稿尚未应用，切换前要如何处理？")
        }
    }

    // MARK: - Part 1: Left Chain List Sidebar

    private var chainListSidebar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "infinity")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(p.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text("链式代理")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    if let prof = state.activeProfile {
                        Text(prof.displayName)
                            .font(.system(size: 11))
                            .foregroundStyle(p.ink3)
                            .lineLimit(1)
                    }
                }
                Spacer()
                MachinedSwitch(
                    isOn: Binding(
                        get: { state.chainsEnabledForActiveProfile },
                        set: { _ in state.toggleProfileChainsEnabled() }
                    )
                )
                .scaleEffect(0.78)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .overlay(alignment: .bottom) {
                Rectangle().fill(p.hairline).frame(height: 0.6)
            }

            Button {
                handleCreateNewChain()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("新建链")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(p.ink1)
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(p.wellBackground)
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                )
            }
            .buttonStyle(.plain)
            .disabled(!state.chainsEnabledForActiveProfile)
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 6)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    if !state.discoveredSubscriptionChains.isEmpty {
                        Button {
                            withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                                discoveredExpanded.toggle()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text("自动发现 · 订阅自带")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(p.ink3)
                                Text("\(state.discoveredSubscriptionChains.count)")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(p.ink3)
                                Spacer()
                                Image(systemName: discoveredExpanded ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(p.ink3)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                        }
                        .buttonStyle(.plain)

                        if discoveredExpanded {
                            ForEach(state.discoveredSubscriptionChains) { dc in
                                let isSel = state.selectedDiscoveredChainId == dc.id
                                Button {
                                    state.selectedDiscoveredChainId = dc.id
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(dc.hasDualExitSplit ? p.orange : p.green)
                                                .frame(width: 6.5, height: 6.5)
                                            Text(dc.name)
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(p.ink1)
                                                .lineLimit(1)
                                            Spacer()
                                        }
                                        Text("零克隆纳管 · \(dc.entryMemberCount) → \(dc.exitMemberCount)")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(p.ink3)
                                            .lineLimit(1)
                                            .padding(.leading, 12.5)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(isSel ? p.accent.opacity(p.isDark ? 0.18 : 0.10) : Color.clear)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        Rectangle().fill(p.hairline).frame(height: 0.6).padding(.vertical, 4)
                    }

                    ForEach(chains) { item in
                        let w = state.workingChain(for: item.id) ?? item
                        let selected = item.id == activeChainId
                        let dirty = state.isChainDirty(item.id)
                        let errs = ProxyChainYAMLGenerator.validate(
                            chain: w,
                            knownNodes: state.allNodesByName,
                            strictDNS: state.dnsSecurityMode == .proxyOnly
                        ).filter(\.isError)
                        let isCurrentActive = state.currentActiveChain?.id == item.id

                        HStack(spacing: 4) {
                            Button {
                                requestSelectChain(item.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(errs.isEmpty ? p.green : p.red)
                                            .frame(width: 6.5, height: 6.5)
                                        Image(systemName: "infinity")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(selected ? p.accent : p.ink3)
                                        Text(w.groupName)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(p.ink1)
                                            .lineLimit(1)
                                        Spacer(minLength: 2)
                                        if dirty {
                                            Circle()
                                                .fill(p.orange)
                                                .frame(width: 7, height: 7)
                                                .help("有未保存的草稿修改")
                                        } else if isCurrentActive {
                                            Text("生效")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundStyle(p.green)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1.5)
                                                .background(Capsule().fill(p.green.opacity(0.14)))
                                        }
                                    }
                                    Text(
                                        errs.first?.message
                                            ?? "\(w.entryNodes.count) 入口 → \(w.exitNodes.count) 落地"
                                    )
                                    .font(.system(size: 11))
                                    .foregroundStyle(errs.isEmpty ? p.ink3 : p.red)
                                    .lineLimit(1)
                                    .padding(.leading, 13)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            // Per-chain action menu (Rename, YAML, Failure Policy, Delete) placed right on the chain row
                            Menu {
                                Button("重命名…") {
                                    renameTargetChainId = item.id
                                    renameDraftText = w.name
                                    showRenameAlert = true
                                }
                                Button("查看与复制 YAML") {
                                    yamlPreviewChainId = item.id
                                    showYAMLSheet = true
                                }
                                Menu("失败策略：\(w.failurePolicy == .block ? "严格阻断" : "直连回退")") {
                                    ForEach(ChainFailurePolicy.allCases) { policy in
                                        Button {
                                            state.updateChainDraft(id: item.id) { $0.failurePolicy = policy }
                                        } label: {
                                            Text((w.failurePolicy == policy ? "✓ " : "") + policy.title)
                                        }
                                    }
                                }
                                Divider()
                                Button("删除此链", role: .destructive) {
                                    deleteCandidate = item
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(selected ? p.accent : p.ink3)
                                    .frame(width: 24, height: 24)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(selected ? p.accent.opacity(p.isDark ? 0.16 : 0.10) : p.hoverFill)
                                    )
                            }
                            .menuStyle(.borderlessButton)
                            .menuIndicator(.hidden)
                            .frame(width: 24, height: 24)
                            .help("重命名、策略与删除")
                        }
                        .padding(.leading, 10)
                        .padding(.trailing, 7)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(selected ? p.accent.opacity(p.isDark ? 0.18 : 0.11) : .clear)
                        )
                        .contextMenu {
                            Button("重命名…") {
                                renameTargetChainId = item.id
                                renameDraftText = w.name
                                showRenameAlert = true
                            }
                            Button("查看与复制 YAML") {
                                yamlPreviewChainId = item.id
                                showYAMLSheet = true
                            }
                            Divider()
                            Button("删除此链", role: .destructive) {
                                deleteCandidate = item
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: - Part 2 Header: Workbench Toolbar (Clear Editing Chain / Dirty / Affected Group)

    private var workbenchToolbar: some View {
        HStack(spacing: 10) {
            if let chain = workingChain {
                HStack(spacing: 7) {
                    Image(systemName: "infinity")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(p.accent)

                    Text(chain.groupName)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(p.ink1)
                        .lineLimit(1)
                        .onTapGesture(count: 2) {
                            renameTargetChainId = chain.id
                            renameDraftText = chain.name
                            showRenameAlert = true
                        }
                        .help("双击重命名当前链")

                    // Explicit Saved vs Unsaved Draft Status Pill
                    if isDirty {
                        Text("未保存草稿")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(p.orange)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(p.orange.opacity(0.15)))
                    } else {
                        Text("已应用")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(p.green)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(p.green.opacity(0.13)))
                    }

                    // Explicit Affected Proxy Group Indicator
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.branch")
                            .font(.system(size: 10.5))
                        Text("同步至：\(state.affectedTargetGroupName)")
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(p.ink3)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(p.wellBackground))
                }
            } else {
                Text("链式代理工作台")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(p.ink1)
            }

            Spacer(minLength: 8)

            if let chain = workingChain {
                if isDirty {
                    Button {
                        state.discardChainDraft(id: chain.id)
                    } label: {
                        Text("放弃修改")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(p.ink2)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.wellBackground))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    state.setChainAsCurrentEgress(id: chain.id)
                } label: {
                    Text("设为出口")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.ink1)
                        .padding(.horizontal, 11)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(p.thumbBackground)
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.7))
                        )
                }
                .buttonStyle(.plain)
                .disabled(!state.chainsEnabledForActiveProfile)

                Button {
                    if !state.applyChainDraft(id: chain.id),
                       let firstErr = validationIssues.first(where: \.isError) {
                        triggerFlash(firstErr.targetKey)
                    }
                } label: {
                    Text("应用")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(state.chainsEnabledForActiveProfile ? p.accent : Color.gray)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!state.chainsEnabledForActiveProfile || state.isApplyingChain)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .overlay(alignment: .bottom) {
            Rectangle().fill(p.hairline).frame(height: 0.6)
        }
    }

    // MARK: - Validation Issues Banner

    private var issuesBanner: some View {
        let first = validationIssues.first(where: \.isError) ?? validationIssues[0]
        let tint = first.isError ? p.red : p.orange
        return HStack(spacing: 8) {
            Image(systemName: first.isError ? "exclamationmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundStyle(tint)
            Text(first.message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(tint)
                .lineLimit(1)
            if validationIssues.count > 1 {
                Text("（共 \(validationIssues.count) 项）")
                    .font(.system(size: 11))
                    .foregroundStyle(p.ink3)
            }
            Spacer()
            Button {
                triggerFlash(first.targetKey)
            } label: {
                Text("定位")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(tint.opacity(0.14)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(tint.opacity(0.08))
        .overlay(alignment: .bottom) {
            Rectangle().fill(p.hairline).frame(height: 0.6)
        }
    }

    // MARK: - Part 2 Body: Dual-Hop Entry & Exit Orchestration Canvas (Full DnD + Reorder)

    private func orchestrationCanvas(chain: ProxyChainModel) -> some View {
        let hasErrors = validationIssues.contains(where: \.isError)
        return HStack(spacing: 0) {
            hopBox(
                chain: chain,
                isEntry: true,
                title: "入口 · Entry",
                dotColor: p.blue,
                strategy: chain.entryStrategy,
                allowedStrategies: [.fallback, .urlTest],
                members: chain.entryNodes,
                dropTargeted: $isEntryDropTargeted
            )

            // Center Connector + YAML Trigger
            VStack(spacing: 6) {
                Image(systemName: "arrow.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(hasErrors ? p.red : p.accent)
                Button {
                    yamlPreviewChainId = chain.id
                    showYAMLSheet = true
                } label: {
                    Text("YAML")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(p.ink2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(p.wellBackground)
                                .overlay(Capsule().strokeBorder(p.cardBorder, lineWidth: 0.6))
                        )
                }
                .buttonStyle(.plain)
                .help("查看并复制生成的 dialer-proxy YAML")
            }
            .frame(width: 66)

            hopBox(
                chain: chain,
                isEntry: false,
                title: "落地 · Exit",
                dotColor: p.green,
                strategy: chain.exitStrategy,
                allowedStrategies: [.fallback, .select],
                members: chain.exitNodes,
                dropTargeted: $isExitDropTargeted
            )
        }
    }

    private func hopBox(
        chain: ProxyChainModel,
        isEntry: Bool,
        title: String,
        dotColor: Color,
        strategy: ChainStrategy,
        allowedStrategies: [ChainStrategy],
        members: [String],
        dropTargeted: Binding<Bool>
    ) -> some View {
        let sideKey = isEntry ? "box-entry" : "box-exit"
        let isFlashing = flashingTargetKey == sideKey
        let hasEmptyError = members.isEmpty
        let targetSide: ChainDragSource = isEntry ? .entry : .exit

        let borderColor: Color = {
            if dropTargeted.wrappedValue { return p.accent }
            if isFlashing || hasEmptyError { return p.red.opacity(0.65) }
            return p.cardBorder
        }()

        return VStack(spacing: 0) {
            // Hop Box Header + Strategy Segmented Control
            HStack(spacing: 6) {
                Circle().fill(dotColor).frame(width: 7.5, height: 7.5)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(p.ink1)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Text("\(members.count)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(p.ink3)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(p.thumbBackground))
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 4)
                HStack(spacing: 2) {
                    ForEach(allowedStrategies) { strat in
                        let sel = strategy == strat
                        Button {
                            state.updateChainDraft(id: chain.id) { c in
                                if isEntry { c.entryStrategy = strat } else { c.exitStrategy = strat }
                            }
                        } label: {
                            Text(strat.rawValue)
                                .font(.system(size: 11, weight: sel ? .semibold : .medium, design: .monospaced))
                                .foregroundStyle(sel ? p.accent : p.ink2)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(sel ? p.thumbBackground : .clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.isDark ? Color.black.opacity(0.28) : Color.black.opacity(0.05)))
                .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 12)
            .frame(height: 40)

            // Drop Zone Content
            if members.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "arrow.down.to.line.compact")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(dropTargeted.wrappedValue ? p.accent : p.ink3)
                    Text(isEntry ? "将下方中转节点拖入此处编排入口" : "将下方纯净落地节点拖入此处编排出站")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(dropTargeted.wrappedValue ? p.accent : p.ink2)
                    Text(isEntry ? "支持多节点自动故障转移 / 最低延迟优选" : "流量经入口加密中转后再从此处落地出站")
                        .font(.system(size: 11))
                        .foregroundStyle(p.ink3)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(
                            dropTargeted.wrappedValue ? p.accent : p.hairline,
                            style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])
                        )
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    let cols = [GridItem(.adaptive(minimum: 168), spacing: 8)]
                    LazyVGrid(columns: cols, spacing: 8) {
                        ForEach(Array(members.enumerated()), id: \.element) { idx, nodeName in
                            hopNodeCard(
                                chain: chain,
                                nodeName: nodeName,
                                index: idx,
                                total: members.count,
                                isEntry: isEntry
                            )
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(dropTargeted.wrappedValue ? p.accent.opacity(0.08) : p.wellBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: (dropTargeted.wrappedValue || isFlashing) ? 1.6 : 0.8)
                )
        )
        .dropDestination(for: ChainDragPayload.self) { items, _ in
            guard let payload = items.first else { return false }
            return state.addOrMoveChainNode(
                chainId: chain.id,
                nodeName: payload.nodeName,
                to: targetSide,
                from: payload.source
            )
        } isTargeted: { targeted in
            dropTargeted.wrappedValue = targeted
        }
    }

    private func hopNodeCard(
        chain: ProxyChainModel,
        nodeName: String,
        index: Int,
        total: Int,
        isEntry: Bool
    ) -> some View {
        let node = state.allNodesByName[nodeName]
        let missing = node == nil
        let delay = state.nodeDelays[nodeName]
        let cardKey = "card-\(isEntry ? "entry" : "exit")-\(nodeName)"
        let cardFlashing = flashingTargetKey == cardKey
        let hasErr = validationIssues.contains { $0.isError && $0.targetKey == cardKey }
        let hasWarn = validationIssues.contains { !$0.isError && $0.targetKey == cardKey }
        let cardHighlight: Color? = {
            if hasErr { return p.red }
            if hasWarn || cardFlashing { return p.orange }
            return nil
        }()
        let side: ChainDragSource = isEntry ? .entry : .exit

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text("\(index + 1)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(p.ink2)
                    .frame(width: 17, height: 17)
                    .background(Circle().fill(p.wellBackground))

                Text(nodeName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(missing ? p.red : p.ink1)
                    .strikethrough(missing)
                    .lineLimit(1)

                Spacer(minLength: 2)

                HStack(spacing: 2) {
                    if index > 0 {
                        Button {
                            state.reorderChainNode(chainId: chain.id, isEntry: isEntry, from: index, to: index - 1)
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(p.ink3)
                                .frame(width: 17, height: 17)
                        }
                        .buttonStyle(.plain)
                        .help("上移优先级")
                    }
                    if index < total - 1 {
                        Button {
                            state.reorderChainNode(chainId: chain.id, isEntry: isEntry, from: index, to: index + 1)
                        } label: {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(p.ink3)
                                .frame(width: 17, height: 17)
                        }
                        .buttonStyle(.plain)
                        .help("下移优先级")
                    }
                    Button {
                        state.removeChainNode(chainId: chain.id, isEntry: isEntry, nodeName: nodeName)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(p.ink3)
                            .frame(width: 17, height: 17)
                    }
                    .buttonStyle(.plain)
                    .help("移出当前跳点")
                }
            }

            HStack {
                Text(missing ? "MISSING" : (node?.protocolName.uppercased() ?? "PROXY"))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(missing ? p.red : p.ink3)
                    .padding(.leading, 22)
                Spacer()
                if let d = delay, d > 0 {
                    Text("\(d)ms")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(d < 120 ? p.green : p.orange)
                }
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .surfaceCard(
            palette: p,
            cornerRadius: 11,
            highlight: cardHighlight
        )
        .draggable(ChainDragPayload(nodeName: nodeName, source: side)) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(.system(size: 11))
                    .foregroundStyle(p.accent)
                Text(nodeName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(p.ink1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 9).fill(p.thumbBackground))
        }
        .dropDestination(for: ChainDragPayload.self) { items, _ in
            guard let payload = items.first, payload.nodeName != nodeName else { return false }
            return state.addOrMoveChainNode(
                chainId: chain.id,
                nodeName: payload.nodeName,
                to: side,
                from: payload.source,
                insertBefore: nodeName
            )
        }
    }

    // MARK: - Part 3: Searchable & Filterable Real Node Pool (Pure Drag-and-Drop + Full-Width Scrollable Regions)

    private func nodePoolPane(chain: ProxyChainModel) -> some View {
        let allRegionItems: [(id: String, label: String)] = [("all", "全部 (\(availablePoolNodes.count))")] + poolRegions

        return VStack(spacing: 8) {
            // Row 1: Search, Delay Test, UDP Filter, Sort, Drag Hint
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5))
                        .foregroundStyle(p.ink3)
                    TextField("搜索节点名称、协议或地区…", text: $poolSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(p.ink1)
                    if !poolSearchQuery.isEmpty {
                        Button { poolSearchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(p.ink3)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .frame(minWidth: 160, maxWidth: 240, minHeight: 28, maxHeight: 28)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(p.wellBackground)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.6))
                )

                // Pool Delay Test
                Button {
                    state.delayTestPoolNodes(filteredPoolNodes.map(\.name))
                } label: {
                    HStack(spacing: 4) {
                        if state.testingPoolDelay {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(p.accent)
                        }
                        Text("测速")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(p.ink1)
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(p.wellBackground)
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.6))
                    )
                }
                .buttonStyle(.plain)
                .disabled(state.testingPoolDelay)

                // Only UDP Chip
                Button {
                    onlyUDP.toggle()
                } label: {
                    Text("仅 UDP")
                        .font(.system(size: 11.5, weight: onlyUDP ? .semibold : .medium))
                        .foregroundStyle(onlyUDP ? p.accent : p.ink2)
                        .padding(.horizontal, 9)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(onlyUDP ? p.accent.opacity(0.14) : .clear)
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(onlyUDP ? p.accent : p.cardBorder, lineWidth: 0.7))
                        )
                }
                .buttonStyle(.plain)

                // Sort Segmented (Delay / Name)
                HStack(spacing: 2) {
                    ForEach(ChainPoolSort.allCases) { s in
                        let sel = poolSort == s
                        Button { poolSort = s } label: {
                            Text(s.title)
                                .font(.system(size: 11, weight: sel ? .semibold : .medium))
                                .foregroundStyle(sel ? p.accent : p.ink2)
                                .padding(.horizontal, 8)
                                .frame(height: 24)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(sel ? p.thumbBackground : .clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.wellBackground))

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: "hand.draw")
                        .font(.system(size: 11))
                    Text("拖拽节点卡片到上方入口 / 落地")
                        .font(.system(size: 11))
                }
                .foregroundStyle(p.ink3)
                .lineLimit(1)
            }

            // Row 2: Full-Width Scrollable Region Strip with Left/Right Arrows & All-Regions Popover
            ScrollViewReader { regProxy in
                HStack(spacing: 6) {
                    Button {
                        let next = max(0, regionScrollIndex - 4)
                        regionScrollIndex = next
                        if allRegionItems.indices.contains(next) {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                regProxy.scrollTo("pool-reg-\(allRegionItems[next].id)", anchor: .leading)
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(p.ink2)
                            .frame(width: 24, height: 24)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(p.wellBackground))
                    }
                    .buttonStyle(.plain)
                    .help("向左滚动地区")

                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(spacing: 4) {
                            ForEach(Array(allRegionItems.enumerated()), id: \.element.id) { idx, reg in
                                regionChip(id: reg.id, label: reg.label) {
                                    regionScrollIndex = idx
                                }
                                .id("pool-reg-\(reg.id)")
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    Button {
                        let next = min(max(0, allRegionItems.count - 1), regionScrollIndex + 4)
                        regionScrollIndex = next
                        if allRegionItems.indices.contains(next) {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                regProxy.scrollTo("pool-reg-\(allRegionItems[next].id)", anchor: .trailing)
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(p.ink2)
                            .frame(width: 24, height: 24)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(p.wellBackground))
                    }
                    .buttonStyle(.plain)
                    .help("向右滚动查看后续地区")

                    if poolRegions.count > 4 {
                        Button {
                            showPoolRegionsPopover.toggle()
                        } label: {
                            HStack(spacing: 3) {
                                Text("全部地区")
                                    .font(.system(size: 11, weight: .medium))
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9.5, weight: .semibold))
                            }
                            .foregroundStyle(p.ink2)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(p.wellBackground)
                                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(p.cardBorder, lineWidth: 0.6))
                            )
                        }
                        .buttonStyle(.plain)
                        .popover(isPresented: $showPoolRegionsPopover, arrowEdge: .bottom) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("选择地区（\(poolRegions.count)）")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(p.ink1)
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], spacing: 6) {
                                    ForEach(Array(allRegionItems.enumerated()), id: \.element.id) { idx, reg in
                                        let sel = selectedRegionId == reg.id
                                        Button {
                                            selectedRegionId = reg.id
                                            regionScrollIndex = idx
                                            showPoolRegionsPopover = false
                                            withAnimation(.easeInOut(duration: 0.25)) {
                                                regProxy.scrollTo("pool-reg-\(reg.id)", anchor: .center)
                                            }
                                        } label: {
                                            Text(reg.label)
                                                .font(.system(size: 11.5, weight: sel ? .semibold : .medium))
                                                .foregroundStyle(sel ? p.accent : p.ink1)
                                                .lineLimit(1)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 6)
                                                .frame(maxWidth: .infinity)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                        .fill(sel ? p.accent.opacity(0.14) : p.wellBackground)
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .padding(12)
                            .frame(width: 340)
                        }
                    }
                }
            }

            // Draggable Node Pool Grid (also accepts drops from Entry/Exit to remove a node cleanly)
            if filteredPoolNodes.isEmpty {
                VStack(spacing: 6) {
                    Text(availablePoolNodes.isEmpty ? "当前配置文件中暂无可用节点" : "没有符合筛选条件的节点")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(p.ink2)
                    if !poolSearchQuery.isEmpty || selectedRegionId != "all" || onlyUDP {
                        Button("重置筛选") {
                            poolSearchQuery = ""
                            selectedRegionId = "all"
                            onlyUDP = false
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(p.accent)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    let cols = [GridItem(.adaptive(minimum: 206), spacing: 9)]
                    LazyVGrid(columns: cols, spacing: 9) {
                        ForEach(filteredPoolNodes) { node in
                            poolNodeCard(node: node, chain: chain)
                        }
                    }
                    .padding(.bottom, 10)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isPoolDropTargeted ? p.red.opacity(0.55) : .clear, style: StrokeStyle(lineWidth: 1.4, dash: [5, 4]))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .allowsHitTesting(false)
        )
        .dropDestination(for: ChainDragPayload.self) { items, _ in
            guard let payload = items.first, payload.source != .pool else { return false }
            state.removeChainNode(chainId: chain.id, isEntry: payload.source == .entry, nodeName: payload.nodeName)
            return true
        } isTargeted: { targeted in
            isPoolDropTargeted = targeted
        }
    }

    private func poolNodeCard(node: ProxyNodeItem, chain: ProxyChainModel) -> some View {
        let inEntry = chain.entryNodes.contains(node.name)
        let inExit = chain.exitNodes.contains(node.name)
        let delay = state.nodeDelays[node.name]

        return HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(p.ink3.opacity(0.72))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(node.name)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(p.ink1)
                        .lineLimit(1)
                    if inEntry {
                        Text("入口")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(p.blue)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(p.blue.opacity(p.isDark ? 0.24 : 0.14)))
                    } else if inExit {
                        Text("落地")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(p.green)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(p.green.opacity(p.isDark ? 0.24 : 0.14)))
                    }
                }
                Text("\(node.protocolName)\(node.supportsUdp ? " · UDP" : "")")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(p.ink3)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if delay == 0 {
                ProgressView().controlSize(.mini)
            } else if let d = delay, d > 0 {
                Text("\(d)ms")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(d < 120 ? p.green : p.orange)
            } else if let d = delay, d < 0 {
                Text("Timeout")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(p.red)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(p.wellBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            inEntry ? p.blue.opacity(0.45) : (inExit ? p.green.opacity(0.45) : p.cardBorder),
                            lineWidth: (inEntry || inExit) ? 1.0 : 0.6
                        )
                )
        )
        .help("拖拽此节点至上方「入口」或「落地」区域")
        .draggable(ChainDragPayload(nodeName: node.name, source: .pool)) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(p.accent)
                Text(node.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(p.ink1)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(p.thumbBackground)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(p.accent.opacity(0.45), lineWidth: 0.8))
            )
        }
    }

    private func regionChip(id: String, label: String, onSelect: (() -> Void)? = nil) -> some View {
        let sel = selectedRegionId == id
        return Button {
            selectedRegionId = id
            onSelect?()
        } label: {
            Text(label)
                .font(.system(size: 11.5, weight: sel ? .semibold : .medium))
                .foregroundStyle(sel ? p.accent : p.ink2)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 9)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(sel ? p.accent.opacity(0.14) : .clear)
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(sel ? p.accent : .clear, lineWidth: 0.7))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - YAML Sheet, Empty States & Disabled Overlay

    private func yamlPreviewSheet(chain: ProxyChainModel) -> some View {
        let yaml = ProxyChainYAMLGenerator.render(chain: chain, knownNodes: state.allNodesByName)
        return VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("dialer-proxy YAML 预览 · \(chain.groupName)")
                        .font(.system(size: 15, weight: .bold))
                    Text("应用后将自动注入至 \(state.affectedTargetGroupName)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("复制 YAML") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(yaml, forType: .string)
                    state.showToast("已复制链式代理 YAML")
                }
                .buttonStyle(.borderedProminent)
                Button("关闭") { showYAMLSheet = false }
            }
            .padding(16)
            Divider()
            ScrollView {
                Text(yaml)
                    .font(.system(size: 12.5, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
        }
        .frame(width: 640, height: 420)
    }

    private var emptyChainsState: some View {
        VStack(spacing: 12) {
            TintedIconBadge(color: p.accent, systemName: "infinity", isDark: p.isDark, size: 52)
            Text("当前配置尚未创建链式代理")
                .font(.system(size: 15.5, weight: .bold))
                .foregroundStyle(p.ink1)
            Text("通过将高速中转节点（入口）与纯净住宅节点（落地）编排为双跳链路，可同时兼顾速度与出口 IP 纯净度。")
                .font(.system(size: 12.5))
                .foregroundStyle(p.ink2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            Button {
                handleCreateNewChain()
            } label: {
                Text("+ 新建第一条链")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8.5)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(p.accent))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var noActiveProfileState: some View {
        VStack(spacing: 14) {
            TintedIconBadge(color: p.accent, systemName: "infinity", isDark: p.isDark, size: 54)
            Text("请先导入并启用配置文件")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(p.ink1)
            Text("链式代理工作台需要读取当前配置中的真实节点池来编排入口与落地。")
                .font(.system(size: 13))
                .foregroundStyle(p.ink2)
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
    }

    private var disabledOverlay: some View {
        ZStack {
            Color.black.opacity(p.isDark ? 0.45 : 0.25)
            VStack(spacing: 12) {
                Image(systemName: "infinity")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(p.accent)
                Text("当前配置已停用链式代理")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(p.ink1)
                Text("重新启用后即可编排双跳拓扑并自动注入至代理组。")
                    .font(.system(size: 12))
                    .foregroundStyle(p.ink2)
                    .multilineTextAlignment(.center)
                Button {
                    state.toggleProfileChainsEnabled()
                } label: {
                    Text("重新启用链式代理")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.accent))
                }
                .buttonStyle(.plain)
            }
            .padding(24)
            .frame(width: 320)
            .surfaceCard(palette: p, cornerRadius: 18)
        }
    }

    // MARK: - Helpers

    private func requestSelectChain(_ nextId: UUID) {
        guard nextId != activeChainId else { return }
        if isDirty {
            pendingSwitchChainId = nextId
        } else {
            state.selectedDiscoveredChainId = nil
            state.selectedChainId = nextId
        }
    }

    private func handleCreateNewChain() {
        state.selectedDiscoveredChainId = nil
        if isDirty, let cur = activeChainId {
            // Keep workflow safe: create directly only if clean, else prompt
            if state.isChainDirty(cur) {
                state.showToast("请先应用或放弃当前链的未保存修改", isError: true)
                return
            }
        }
        _ = state.createNewChain()
    }

    private func triggerFlash(_ key: String) {
        flashingTargetKey = key
        Task {
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            await MainActor.run {
                if flashingTargetKey == key { flashingTargetKey = nil }
            }
        }
    }

    @ViewBuilder
    private func managedNativeChainCanvas(chain: DiscoveredSubscriptionChain) -> some View {
        let entryGroup = state.proxyGroups.first { $0.name == chain.entryGroupName }
        let exitGroup = state.proxyGroups.first { $0.name == chain.exitGroupName }
        let entryNow = entryGroup?.now ?? ""
        let exitNow = exitGroup?.now ?? ""
        let entryMembers = entryGroup?.memberNames ?? []
        let allExitMembers = exitGroup?.memberNames ?? []
        let q = managedExitSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let exitMembers = q.isEmpty ? allExitMembers : allExitMembers.filter { $0.lowercased().contains(q) }

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "infinity")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(p.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(chain.name)（订阅自带原生链）")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(p.ink1)
                    Text("直接复用原订阅 dialer-proxy 拓扑 · 零克隆不重复加载 · 不可直连保护已开启")
                        .font(.system(size: 12))
                        .foregroundStyle(p.ink2)
                }
                Spacer()
                if chain.hasDualExitSplit {
                    Button("去智能路由统一出口") {
                        state.currentPage = .routing
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.cardGradient).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(p.cardBorder, lineWidth: 0.7)))

            if chain.hasDualExitSplit {
                Text("⚠️ 检测到 \(chain.dualExitRuleCount) 条规则直接指向前置「\(chain.entryGroupName)」，可能导致不同网站出口 IP 不一致。可点击右上角切换到「智能路由 → 纯净统一出口」。")
                    .font(.system(size: 12))
                    .foregroundStyle(p.orange)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(p.orange.opacity(p.isDark ? 0.16 : 0.10)))
            } else if state.activeRoutingPackId != followSubscriptionRoutingPackId {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 12))
                    Text("已由智能路由「\(state.activeRoutingPackDisplayName)」统一接管规则")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                }
                .foregroundStyle(p.green)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(p.green.opacity(p.isDark ? 0.14 : 0.09)))
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("前置入口 · \(chain.entryGroupName)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Text("当前：\(entryNow)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(p.accent)
                        .lineLimit(1)
                    List(entryMembers, id: \.self) { name in
                        Button {
                            state.selectProxy(groupName: chain.entryGroupName, nodeName: name)
                        } label: {
                            HStack {
                                Image(systemName: name == entryNow ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(name == entryNow ? p.accent : p.ink3)
                                Text(name).lineLimit(1)
                                Spacer()
                                if let d = state.nodeDelays[name], d > 0 {
                                    Text("\(d)ms").font(.system(size: 11, design: .monospaced)).foregroundStyle(p.ink3)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .scrollContentBackground(.hidden)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.cardGradient).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(p.cardBorder, lineWidth: 0.7)))

                VStack(spacing: 4) {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(p.accent)
                    Text("严禁直连回退")
                        .font(.system(size: 10))
                        .foregroundStyle(p.ink3)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("落地出口 · \(chain.exitGroupName)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(p.ink1)
                    Text("当前：\(exitNow)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(p.accent)
                        .lineLimit(1)
                    TextField("搜索落地节点 / 地区 / IP…", text: $managedExitSearch)
                        .textFieldStyle(.roundedBorder)
                    List(exitMembers, id: \.self) { name in
                        Button {
                            state.selectProxy(groupName: chain.exitGroupName, nodeName: name)
                        } label: {
                            HStack {
                                Image(systemName: name == exitNow ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(name == exitNow ? p.accent : p.ink3)
                                Text(name).lineLimit(1)
                                Spacer()
                                if let d = state.nodeDelays[name], d > 0 {
                                    Text("\(d)ms").font(.system(size: 11, design: .monospaced)).foregroundStyle(p.ink3)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .scrollContentBackground(.hidden)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.cardGradient).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(p.cardBorder, lineWidth: 0.7)))
            }
        }
        .padding(16)
    }
}
