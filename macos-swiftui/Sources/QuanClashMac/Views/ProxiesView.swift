import QuanClashCoreKit
import SwiftUI

private enum ProxyDisplayGrouping: String, CaseIterable, Identifiable {
    case region = "按地区"
    case all = "全部"
    var id: String { rawValue }
}

private enum ProxyLayoutStyle: String, CaseIterable, Identifiable {
    case grid
    case list
    var id: String { rawValue }
}

private enum ProxySortMode: String, CaseIterable, Identifiable {
    case original = "默认排序"
    case latency = "延迟优先"
    case name = "名称排序"
    var id: String { rawValue }
}

public struct ProxiesView: View {
    @Bindable var store: AppStore
    @State private var selectedGroupName: String = ""
    @State private var searchText = ""
    @State private var grouping: ProxyDisplayGrouping = .region
    @State private var layoutStyle: ProxyLayoutStyle = .grid
    @State private var sortMode: ProxySortMode = .original
    @Namespace private var tabNamespace

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerControlBar
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)

            if store.groups.isEmpty {
                emptyState
            } else {
                groupTabStrip
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)

                if let group = activeGroup {
                    proxiesContent(for: group)
                }
            }
        }
        .onAppear {
            syncSelectedGroup()
            if store.coreStatus == .connected && store.groups.isEmpty {
                Task { await store.refreshProxies() }
            }
        }
        .onChange(of: store.groups) { _, _ in
            syncSelectedGroup()
        }
    }

    private var activeGroup: ProxyGroupModel? {
        store.groups.first(where: { $0.name == selectedGroupName }) ?? store.groups.first
    }

    private func syncSelectedGroup() {
        if selectedGroupName.isEmpty || !store.groups.contains(where: { $0.name == selectedGroupName }) {
            selectedGroupName = store.primaryGroup?.name ?? store.groups.first?.name ?? ""
        }
    }

    // MARK: - Floating Liquid Glass Control Bar

    private var headerControlBar: some View {
        GlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                // Search Capsule
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    TextField("搜索节点名称或地区…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .frame(maxWidth: 240)
                .liquidGlassCapsule(variant: .regular, interactive: true)

                // Region / All Picker
                Picker("", selection: $grouping) {
                    ForEach(ProxyDisplayGrouping.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 126)

                // Sort Menu
                Menu {
                    ForEach(ProxySortMode.allCases) { mode in
                        Button {
                            sortMode = mode
                        } label: {
                            Label(mode.rawValue, systemImage: sortMode == mode ? "checkmark" : "arrow.up.arrow.down")
                        }
                    }
                } label: {
                    Label(sortMode.rawValue, systemImage: "arrow.up.arrow.down")
                        .font(.system(size: 12))
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .liquidGlassCapsule(variant: .clear, interactive: true)

                // Grid / List Toggle
                Button {
                    layoutStyle = (layoutStyle == .grid ? .list : .grid)
                } label: {
                    Image(systemName: layoutStyle == .grid ? "list.bullet" : "square.grid.2x2")
                        .font(.system(size: 12.5))
                }
                .liquidGlassButton()
                .help(layoutStyle == .grid ? "切换列表视图" : "切换网格视图")

                Spacer(minLength: 4)

                Button {
                    store.selectedDestination = .chains
                } label: {
                    Label("链式代理", systemImage: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 12))
                }
                .liquidGlassButton()

                Button {
                    if let group = activeGroup {
                        Task { await store.testGroupDelays(group) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if store.isBatchTesting {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 11.5))
                        }
                        Text(store.isBatchTesting ? "测速中…" : "一键测速")
                            .font(.system(size: 12, weight: .semibold))
                    }
                }
                .liquidGlassButton(prominent: true)
                .disabled(store.coreStatus != .connected || store.isBatchTesting || activeGroup == nil)
            }
        }
    }

    // MARK: - Group Tab Strip

    private var groupTabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(store.groups) { group in
                        let isSelected = group.name == activeGroup?.name
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                selectedGroupName = group.name
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(group.name)
                                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                                Text("\(group.all.count)")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .liquidGlassCapsule(
                                variant: isSelected ? .tinted(.accentColor) : .clear,
                                interactive: true
                            )
                            .liquidGlassID("group-\(group.name)", in: tabNamespace)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - Nodes Content

    private func proxiesContent(for group: ProxyGroupModel) -> some View {
        let filtered = filteredNodeNames(in: group)
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if grouping == .region {
                    let grouped = groupedByRegion(filtered)
                    ForEach(grouped, id: \.region) { section in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(section.region)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text("\(section.nodes.count)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.tertiary)
                                Spacer()
                            }
                            nodeCollection(section.nodes, group: group)
                        }
                    }
                } else {
                    nodeCollection(filtered, group: group)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 22)
        }
    }

    @ViewBuilder
    private func nodeCollection(_ names: [String], group: ProxyGroupModel) -> some View {
        if layoutStyle == .grid {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 206), spacing: 10)],
                spacing: 10
            ) {
                ForEach(names, id: \.self) { name in
                    proxyCard(name: name, group: group)
                }
            }
        } else {
            LazyVStack(spacing: 6) {
                ForEach(names, id: \.self) { name in
                    proxyRow(name: name, group: group)
                }
            }
        }
    }

    private func proxyCard(name: String, group: ProxyGroupModel) -> some View {
        let isSelected = group.now == name
        let meta = store.nodesByName[name]
        let delay = store.delays[name]
        let isTesting = store.testingNodes.contains(name)
        let quality = store.nodeQualities[name]

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 6) {
                Text(name)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.accentColor)
                }
            }

            HStack(spacing: 6) {
                Text(meta?.type ?? "Proxy")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))

                if let score = quality?.quality.riskScore {
                    Button {
                        store.inspectingQualityNode = name
                    } label: {
                        Text("风险 \(score)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(score < 35 ? .green : (score < 70 ? .orange : .red))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 4)

                Button {
                    Task { await store.probeNodeQuality(name) }
                } label: {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("检测节点出口质量与 IP 风险")

                Button {
                    Task { await store.testDelay(nodeName: name, testUrl: group.testUrl) }
                } label: {
                    if isTesting {
                        ProgressView().controlSize(.mini)
                    } else {
                        Text(GlassTheme.delayText(delay))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(GlassTheme.delayColor(delay))
                    }
                }
                .buttonStyle(.plain)
                .help("测试此节点延迟")
            }
        }
        .padding(12)
        .liquidGlassCard(
            cornerRadius: 14,
            variant: isSelected ? .tinted(.accentColor) : .regular,
            interactive: true
        )
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture {
            Task { await store.selectProxy(groupName: group.name, proxyName: name) }
        }
    }

    private func proxyRow(name: String, group: ProxyGroupModel) -> some View {
        let isSelected = group.now == name
        let meta = store.nodesByName[name]
        let delay = store.delays[name]
        let isTesting = store.testingNodes.contains(name)
        let quality = store.nodeQualities[name]

        return HStack(spacing: 10) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 13))
                .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.4))

            Text(name)
                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                .lineLimit(1)

            Text(meta?.type ?? "Proxy")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))

            Spacer()

            if let score = quality?.quality.riskScore {
                Button {
                    store.inspectingQualityNode = name
                } label: {
                    Text("风险 \(score)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(score < 35 ? .green : (score < 70 ? .orange : .red))
                }
                .buttonStyle(.plain)
            }

            Button {
                Task { await store.probeNodeQuality(name) }
            } label: {
                Image(systemName: "checkmark.shield")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("节点质量检测")

            Button {
                Task { await store.testDelay(nodeName: name, testUrl: group.testUrl) }
            } label: {
                if isTesting {
                    ProgressView().controlSize(.mini)
                } else {
                    Text(GlassTheme.delayText(delay))
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(GlassTheme.delayColor(delay))
                        .frame(width: 58, alignment: .trailing)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidGlassCard(
            cornerRadius: 12,
            variant: isSelected ? .tinted(.accentColor) : .clear,
            interactive: true
        )
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture {
            Task { await store.selectProxy(groupName: group.name, proxyName: name) }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("暂无可用代理节点", systemImage: "globe")
        } description: {
            Text(store.coreStatus == .connected ? "请先在「配置订阅」中导入包含节点的 YAML 订阅" : "启动代理核心并加载订阅后将在此显示节点")
        } actions: {
            if store.coreStatus != .connected {
                Button("启动核心") {
                    Task { await store.startCore() }
                }
                .liquidGlassButton(prominent: true)
            } else {
                Button("导入订阅") {
                    store.selectedDestination = .profiles
                }
                .liquidGlassButton(prominent: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Filtering & Sorting

    private func filteredNodeNames(in group: ProxyGroupModel) -> [String] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var list = group.all.filter { name in
            guard !q.isEmpty else { return true }
            return name.lowercased().contains(q)
                || RegionClassifier.classify(name).lowercased().contains(q)
        }
        switch sortMode {
        case .original:
            break
        case .name:
            list.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        case .latency:
            list.sort { a, b in
                let da = store.delays[a].flatMap { $0 > 0 ? $0 : nil } ?? Int32.max
                let db = store.delays[b].flatMap { $0 > 0 ? $0 : nil } ?? Int32.max
                if da != db { return da < db }
                return a < b
            }
        }
        return list
    }

    private func groupedByRegion(_ names: [String]) -> [(region: String, nodes: [String])] {
        var order: [String] = []
        var map: [String: [String]] = [:]
        for name in names {
            let region = RegionClassifier.classify(name)
            if map[region] == nil {
                order.append(region)
                map[region] = []
            }
            map[region]?.append(name)
        }
        return order.map { ($0, map[$0] ?? []) }
    }
}
