import AppKit
import QuanClashCoreKit
import SwiftUI
import UniformTypeIdentifiers

public struct AppFlowView: View {
    @Bindable var store: AppStore
    @State private var selectedRuleID: String?
    @State private var searchText = ""
    @State private var showAddAppSheet = false
    @State private var showStopAllConfirm = false
    @State private var pendingRemoveRule: AppFlowRuleSpec?

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 12) {
            topActionBar

            HStack(spacing: 14) {
                rulesListPanel
                    .frame(minWidth: 270, maxWidth: 330, maxHeight: .infinity)
                detailPanel
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(20)
        .sheet(isPresented: $showAddAppSheet) {
            AddMacAppSheet(store: store) { app in
                let defaultEgress = store.primaryGroup?.name ?? "DIRECT"
                Task {
                    await store.addAppFlowRule(app, targetProxy: defaultEgress)
                    selectedRuleID = store.appFlowRules.first(where: { $0.executablePath == app.executablePath })?.sessionId
                }
            }
        }
        .confirmationDialog("停用全部应用分流规则？", isPresented: $showStopAllConfirm, titleVisibility: .visible) {
            Button("全部停用", role: .destructive) {
                Task { await store.stopAllAppFlowRules() }
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(
            "移除「\(pendingRemoveRule?.appName ?? "")」的分流规则？",
            isPresented: Binding(
                get: { pendingRemoveRule != nil },
                set: { if !$0 { pendingRemoveRule = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("移除规则", role: .destructive) {
                if let rule = pendingRemoveRule {
                    Task { await store.removeAppFlowRule(sessionId: rule.sessionId) }
                    if selectedRuleID == rule.sessionId { selectedRuleID = nil }
                }
                pendingRemoveRule = nil
            }
            Button("取消", role: .cancel) { pendingRemoveRule = nil }
        }
        .onAppear {
            if selectedRuleID == nil {
                selectedRuleID = store.appFlowRules.first?.sessionId
            }
            Task { await store.refreshAppFlowStatuses() }
        }
    }

    private var topActionBar: some View {
        GlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                // Clickable VIF / utun Status Pill
                Button {
                    Task { await store.setTunEnabled(!store.preferences.tunEnabled) }
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(store.preferences.tunEnabled ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        Text(store.preferences.tunEnabled ? "VIF (utun) 已启用" : "VIF (utun) 未启用 · 点击开启")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .liquidGlassCapsule(
                        variant: store.preferences.tunEnabled ? .tinted(.green) : .tinted(.orange),
                        interactive: true
                    )
                }
                .buttonStyle(.plain)
                .help("AppFlow 依赖 macOS utun 虚拟网卡按进程分流")

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    TextField("搜索已添加应用…", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .frame(maxWidth: 220)
                .liquidGlassCapsule(variant: .clear, interactive: true)

                Spacer()

                if store.appFlowRules.contains(where: \.enabled) {
                    Button {
                        showStopAllConfirm = true
                    } label: {
                        Label("全部停用", systemImage: "stop.circle")
                            .font(.system(size: 12))
                    }
                    .liquidGlassButton()
                }

                Button {
                    showAddAppSheet = true
                } label: {
                    Label("添加 macOS 应用", systemImage: "plus")
                        .font(.system(size: 12, weight: .semibold))
                }
                .liquidGlassButton(prominent: true)
            }
        }
    }

    private var filteredRules: [AppFlowRuleSpec] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return store.appFlowRules }
        return store.appFlowRules.filter {
            $0.appName.lowercased().contains(q)
                || $0.targetProxy.lowercased().contains(q)
                || $0.bundlePath.lowercased().contains(q)
        }
    }

    private var rulesListPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("应用规则 (\(store.appFlowRules.count))")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
            }

            if filteredRules.isEmpty {
                ContentUnavailableView(
                    "尚未添加应用",
                    systemImage: "app.badge.checkmark",
                    description: Text("点击右上角「添加 macOS 应用」为单个 App 指定独立出口节点")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(filteredRules) { rule in
                            let selected = rule.sessionId == selectedRuleID
                            let status = store.appFlowStatuses[rule.sessionId]
                            HStack(spacing: 10) {
                                Image(nsImage: InstalledAppScanner.icon(forPath: rule.bundlePath))
                                    .resizable()
                                    .frame(width: 28, height: 28)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rule.appName)
                                        .font(.system(size: 13, weight: .semibold))
                                        .lineLimit(1)
                                    HStack(spacing: 6) {
                                        Text(rule.targetProxy)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                        if let status, (status.matchedTcpCount + status.matchedUdpCount) > 0 {
                                            Text("· \(status.matchedTcpCount + status.matchedUdpCount) 命中")
                                                .font(.caption2.monospacedDigit())
                                                .foregroundStyle(.green)
                                        }
                                    }
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { rule.enabled },
                                    set: { next in
                                        var updated = rule
                                        updated.enabled = next
                                        Task { await store.updateAppFlowRule(updated) }
                                    }
                                ))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .liquidGlassCard(
                                cornerRadius: 12,
                                variant: selected ? .tinted(.accentColor) : .clear,
                                interactive: true
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                            .onTapGesture { selectedRuleID = rule.sessionId }
                        }
                    }
                }
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    @ViewBuilder
    private var detailPanel: some View {
        if let rule = store.appFlowRules.first(where: { $0.sessionId == selectedRuleID }) {
            let status = store.appFlowStatuses[rule.sessionId]
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // App Header
                    HStack(spacing: 12) {
                        Image(nsImage: InstalledAppScanner.icon(forPath: rule.bundlePath))
                            .resizable()
                            .frame(width: 44, height: 44)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(rule.appName)
                                .font(.system(size: 17, weight: .bold))
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(rule.bundlePath, forType: .string)
                                store.showToast("已复制应用路径")
                            } label: {
                                HStack(spacing: 4) {
                                    Text(rule.bundlePath)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                            .help("点击复制 .app 路径")
                        }
                        Spacer()
                        Button(role: .destructive) {
                            pendingRemoveRule = rule
                        } label: {
                            Label("移除", systemImage: "trash")
                                .font(.system(size: 12))
                        }
                        .liquidGlassButton()
                    }

                    Divider()

                    // Rule Settings
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("出口代理 / 策略组")
                                .font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Picker("", selection: Binding(
                                get: { rule.targetProxy },
                                set: { next in
                                    var updated = rule
                                    updated.targetProxy = next
                                    Task { await store.updateAppFlowRule(updated) }
                                }
                            )) {
                                ForEach(store.selectableEgressNames, id: \.self) { name in
                                    Text(name).tag(name)
                                }
                            }
                            .frame(maxWidth: 240)

                            Button {
                                Task { await store.testDelay(nodeName: rule.targetProxy) }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "bolt")
                                    Text(GlassTheme.delayText(store.delays[rule.targetProxy]))
                                        .font(.system(size: 11.5, design: .monospaced))
                                }
                            }
                            .liquidGlassButton()
                            .help("测试目标出口延迟")
                        }

                        Toggle("包含子进程与辅助进程（如浏览器 Helper / 终端子命令）", isOn: Binding(
                            get: { rule.includeChildren },
                            set: { next in
                                var updated = rule
                                updated.includeChildren = next
                                Task { await store.updateAppFlowRule(updated) }
                            }
                        ))
                        .font(.system(size: 12.5))
                    }
                    .padding(14)
                    .liquidGlassCard(cornerRadius: 14, variant: .clear)

                    // Live Hit Telemetry
                    VStack(alignment: .leading, spacing: 8) {
                        Text("实时分流命中统计")
                            .font(.system(size: 13, weight: .semibold))
                        HStack(spacing: 14) {
                            statPill(label: "规则状态", value: status?.active == true ? "已生效" : (rule.enabled ? "待激活" : "已停用"))
                            statPill(label: "TCP 命中", value: "\(status?.matchedTcpCount ?? 0)")
                            statPill(label: "UDP 命中", value: "\(status?.matchedUdpCount ?? 0)")
                            statPill(label: "最近进程", value: status?.lastMatchedProcess ?? "—")
                        }
                        if let invalid = status?.invalidReason, !invalid.isEmpty {
                            Text("提示：\(invalid)")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    .padding(14)
                    .liquidGlassCard(cornerRadius: 14, variant: .clear)
                }
                .padding(16)
            }
            .liquidGlassCard(cornerRadius: 18, variant: .regular)
        } else {
            ContentUnavailableView(
                "选择一个应用规则",
                systemImage: "slider.horizontal.3",
                description: Text("在左侧选择应用即可配置专属出口节点与子进程继承策略")
            )
            .liquidGlassCard(cornerRadius: 18, variant: .regular)
        }
    }

    private func statPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Add macOS App Picker Sheet

private struct AddMacAppSheet: View {
    @Bindable var store: AppStore
    let onSelect: (MacAppDescriptor) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var query = ""
    @State private var installedApps: [MacAppDescriptor] = []
    @State private var runningApps: [MacAppDescriptor] = []

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("添加 macOS 应用")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                }
                .liquidGlassButton()
            }

            HStack(spacing: 8) {
                Picker("", selection: $tab) {
                    Text("已安装 (/Applications)").tag(0)
                    Text("正在运行").tag(1)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 240)

                if tab == 1 {
                    Button {
                        runningApps = InstalledAppScanner.scanRunningApps()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .liquidGlassButton()
                    .help("刷新正在运行的应用")
                }

                Spacer()

                Button("浏览 .app…") {
                    pickAppManually()
                }
                .liquidGlassButton()
            }

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索应用名或 Bundle ID…", text: $query)
                    .textFieldStyle(.plain)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .liquidGlassCapsule(variant: .clear)

            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(displayedApps) { app in
                        Button {
                            onSelect(app)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                Image(nsImage: InstalledAppScanner.icon(forPath: app.bundlePath))
                                    .resizable()
                                    .frame(width: 26, height: 26)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(app.name)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(.primary)
                                    Text(app.bundlePath)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if app.isRunning {
                                    Text("运行中")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.green)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .liquidGlassCard(cornerRadius: 10, variant: .clear, interactive: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 560, height: 460)
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
        .onAppear {
            installedApps = InstalledAppScanner.scanInstalledApps()
            runningApps = InstalledAppScanner.scanRunningApps()
        }
    }

    private var displayedApps: [MacAppDescriptor] {
        let base = tab == 0 ? installedApps : runningApps
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.name.lowercased().contains(q)
                || $0.bundleId.lowercased().contains(q)
                || $0.bundlePath.lowercased().contains(q)
        }
    }

    private func pickAppManually() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle, .unixExecutable]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        if panel.runModal() == .OK, let url = panel.url {
            let bundle = Bundle(url: url)
            let exec = bundle?.executablePath ?? url.path
            let name = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? url.deletingPathExtension().lastPathComponent
            onSelect(
                MacAppDescriptor(
                    name: name,
                    bundleId: bundle?.bundleIdentifier ?? name,
                    bundlePath: url.path,
                    executablePath: exec,
                    isRunning: false
                )
            )
            dismiss()
        }
    }
}
