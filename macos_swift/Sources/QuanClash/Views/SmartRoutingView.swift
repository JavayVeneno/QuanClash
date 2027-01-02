import SwiftUI

struct SmartRoutingView: View {
    @Bindable var state: AppState
    @State private var autoExpanded: Bool = true
    @State private var showAddGitHubSheet: Bool = false
    @State private var githubNameInput: String = ""
    @State private var githubURLInput: String = ""
    @State private var editingPack: RoutingPack? = nil

    private var p: ThemePalette { state.palette }

    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 18) {
                headerBar

                if let err = state.smartRoutingError, !err.isEmpty {
                    Text(err)
                        .font(.system(size: 12))
                        .foregroundStyle(p.orange)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(p.orange.opacity(p.isDark ? 0.16 : 0.10))
                        )
                }

                // Follow current subscription baseline
                packCard(
                    title: "跟随当前订阅原规则",
                    subtitle: "零侵入：完全保留当前订阅自带的 rules 与 proxy-groups（默认）",
                    badge: state.activeRoutingPackId == followSubscriptionRoutingPackId ? "生效中" : "默认基线",
                    active: state.activeRoutingPackId == followSubscriptionRoutingPackId,
                    highlight: false,
                    warning: false,
                    chips: [],
                    onActivate: { state.activateRoutingPack(followSubscriptionRoutingPackId) }
                )

                // Top: Official Built-in (GitHub hot-updated)
                sectionHeader("QuanClash 官方内置", trailing: "GitHub · JavayVeneno/QuanClash/rules")
                VStack(spacing: 10) {
                    ForEach(state.officialRoutingPacks) { pack in
                        packCard(
                            title: pack.name,
                            subtitle: pack.description,
                            badge: pack.stars ?? "官方内置",
                            active: state.activeRoutingPackId == pack.id,
                            highlight: true,
                            warning: false,
                            chips: pack.groups.map { "\($0.name) → \($0.defaultRole.label)" },
                            onActivate: { state.activateRoutingPack(pack.id) },
                            onFork: {
                                let copy = state.forkRoutingPack(pack)
                                editingPack = copy
                            }
                        )
                    }
                }

                // Middle: 1 Default + 2 Runner-ups
                sectionHeader("社区高星精选", trailing: "1 个默认官方推荐 + 2 个次高星")
                VStack(spacing: 10) {
                    ForEach(state.communityRoutingPacks) { pack in
                        packCard(
                            title: pack.name,
                            subtitle: pack.description,
                            badge: pack.stars ?? "精选",
                            active: state.activeRoutingPackId == pack.id,
                            highlight: pack.tier == "default",
                            warning: false,
                            chips: [],
                            onActivate: { state.activateRoutingPack(pack.id) },
                            onFork: {
                                let copy = state.forkRoutingPack(pack)
                                editingPack = copy
                            }
                        )
                    }
                }

                // Custom & External GitHub subscriptions
                if !state.customRoutingPacks.isEmpty {
                    sectionHeader("我的自定义与 GitHub 订阅", trailing: "\(state.customRoutingPacks.count)")
                    VStack(spacing: 10) {
                        ForEach(state.customRoutingPacks) { pack in
                            packCard(
                                title: pack.name,
                                subtitle: (pack.upstreamUrl?.isEmpty == false)
                                    ? "\(pack.description)\n\(pack.upstreamUrl!)"
                                    : pack.description,
                                badge: pack.source == .githubUrl ? "GitHub" : "自定义",
                                active: state.activeRoutingPackId == pack.id,
                                highlight: false,
                                warning: false,
                                chips: [],
                                onActivate: { state.activateRoutingPack(pack.id) },
                                onEdit: { editingPack = pack },
                                onDelete: { state.deleteCustomRoutingPack(pack.id) }
                            )
                        }
                    }
                }

                // Bottom (Magpie style): Collapsible Auto-Discovery
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        autoExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text("QuanClash 自动发现")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(p.ink2)
                        Text("\(state.autoDiscoveredRoutingPacks.count)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(p.ink3)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(p.wellBackground))
                        Image(systemName: autoExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(p.ink3)
                        Spacer()
                    }
                }
                .buttonStyle(.plain)

                if autoExpanded {
                    if state.autoDiscoveredRoutingPacks.isEmpty {
                        Text("暂未从已导入订阅中发现规则。")
                            .font(.system(size: 12))
                            .foregroundStyle(p.ink3)
                            .padding(.horizontal, 6)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(state.autoDiscoveredRoutingPacks) { pack in
                                packCard(
                                    title: pack.name,
                                    subtitle: pack.description,
                                    badge: pack.hasDualExitWarning ? "双出口分流" : "auto",
                                    active: state.activeRoutingPackId == pack.id,
                                    highlight: false,
                                    warning: pack.hasDualExitWarning,
                                    chips: [],
                                    onActivate: { state.activateRoutingPack(pack.id) },
                                    onFork: {
                                        let copy = state.forkRoutingPack(pack)
                                        editingPack = copy
                                    }
                                )
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showAddGitHubSheet) {
            addGitHubSheet
        }
        .sheet(item: $editingPack) { pack in
            RoutingPackEditorSheet(palette: p, initial: pack) { updated in
                state.saveCustomRoutingPack(updated)
                editingPack = nil
            }
        }
    }

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("智能路由")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(p.ink1)
                Text("官方内置（GitHub 热更）· 精选社区高星 · 自动发现订阅规则 · 复制自由编辑")
                    .font(.system(size: 12))
                    .foregroundStyle(p.ink3)
            }
            Spacer()
            Button {
                Task { await state.syncRoutingManifestFromGitHub() }
            } label: {
                HStack(spacing: 5) {
                    if state.isSyncingRoutingManifest {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    Text("同步 GitHub")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(p.ink1)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.wellBackground))
            }
            .buttonStyle(.plain)

            Menu {
                Button("从 GitHub / URL 订阅规则") {
                    githubNameInput = ""
                    githubURLInput = ""
                    showAddGitHubSheet = true
                }
                if let firstOfficial = state.officialRoutingPacks.first {
                    Button("复制官方模板并编辑") {
                        editingPack = state.forkRoutingPack(firstOfficial)
                    }
                }
                Button("空白新建自定义规则") {
                    editingPack = RoutingPack(
                        id: UUID().uuidString,
                        name: "新建自定义规则",
                        description: "支持 @exit_clean / @entry_fast / @proxy / @direct / @reject",
                        source: .custom,
                        tier: "custom",
                        bypassLocalLoopback: true,
                        fallbackRole: .autoCleanExit,
                        rawRules: [
                            "GEOSITE,private,DIRECT",
                            "GEOIP,LAN,DIRECT,no-resolve",
                            "GEOSITE,cn,DIRECT",
                            "GEOIP,CN,DIRECT",
                            "MATCH,@exit_clean"
                        ]
                    )
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("新建 / 导入")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(p.accent))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }

    private func sectionHeader(_ title: String, trailing: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(p.ink1)
            Text(trailing)
                .font(.system(size: 11))
                .foregroundStyle(p.ink3)
            Spacer()
        }
    }

    private func packCard(
        title: String,
        subtitle: String,
        badge: String,
        active: Bool,
        highlight: Bool,
        warning: Bool,
        chips: [String],
        onActivate: @escaping () -> Void,
        onFork: (() -> Void)? = nil,
        onEdit: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil
    ) -> some View {
        let strokeColor: Color = active ? p.accent : (warning ? p.orange.opacity(0.5) : (highlight ? p.accent.opacity(0.35) : p.cardBorder))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(p.ink1)
                Text(badge)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(warning ? p.orange : (active ? p.accent : p.ink2))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill((warning ? p.orange : (active ? p.accent : p.ink3)).opacity(p.isDark ? 0.18 : 0.11)))
                Spacer()
                if let onFork {
                    Button("复制编辑", action: onFork)
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.ink2)
                }
                if let onEdit {
                    Button("编辑", action: onEdit)
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.accent)
                }
                if let onDelete {
                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundStyle(p.red)
                    }
                    .buttonStyle(.plain)
                }
                Button(action: onActivate) {
                    Text(active ? "生效中" : "启用")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(active ? p.accent : .white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(active ? p.accent.opacity(p.isDark ? 0.22 : 0.14) : p.accent)
                        )
                }
                .buttonStyle(.plain)
                .disabled(active)
            }

            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(p.ink2)
                .fixedSize(horizontal: false, vertical: true)

            if !chips.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(chips, id: \.self) { chip in
                            Text(chip)
                                .font(.system(size: 10.5))
                                .foregroundStyle(p.ink2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 6).fill(p.wellBackground))
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(p.cardGradient)
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(strokeColor, lineWidth: active ? 1.4 : 0.8))
        )
    }

    private var addGitHubSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("从 GitHub / URL 订阅规则")
                .font(.system(size: 16, weight: .bold))
            TextField("名称（例如：我的自定义智能路由）", text: $githubNameInput)
                .textFieldStyle(.roundedBorder)
            TextField("Raw YAML / 规则列表 URL", text: $githubURLInput)
                .textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("取消") { showAddGitHubSheet = false }
                Button("拉取并添加") {
                    let name = githubNameInput
                    let url = githubURLInput
                    showAddGitHubSheet = false
                    Task { await state.addGitHubRoutingPack(name: name, url: url) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(githubURLInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}

private struct RoutingPackEditorSheet: View {
    let palette: ThemePalette
    @State var draft: RoutingPack
    @State var rulesText: String
    let onSave: (RoutingPack) -> Void
    @Environment(\.dismiss) private var dismiss

    init(palette: ThemePalette, initial: RoutingPack, onSave: @escaping (RoutingPack) -> Void) {
        self.palette = palette
        self._draft = State(initialValue: initial)
        self._rulesText = State(initialValue: initial.rawRules.joined(separator: "\n"))
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("编辑路由方案")
                .font(.system(size: 16, weight: .bold))
            TextField("方案名称", text: $draft.name)
                .textFieldStyle(.roundedBorder)
            Toggle("绕过本机回环（Magpie / Ollama / 本地 MCP）", isOn: $draft.bypassLocalLoopback)
            HStack {
                Text("默认兜底出口（MATCH）")
                Spacer()
                Picker("", selection: $draft.fallbackRole) {
                    ForEach(RoutingRole.allCases) { role in
                        Text(role.label).tag(role)
                    }
                }
                .frame(width: 150)
            }

            if !draft.groups.isEmpty {
                Divider()
                Text("场景路由组")
                    .font(.system(size: 13, weight: .semibold))
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach($draft.groups) { $group in
                            HStack {
                                Toggle(group.name, isOn: $group.enabled)
                                Spacer()
                                Picker("", selection: $group.defaultRole) {
                                    ForEach(RoutingRole.allCases) { role in
                                        Text(role.label).tag(role)
                                    }
                                }
                                .frame(width: 130)
                            }
                        }
                    }
                }
                .frame(maxHeight: 170)
            }

            Divider()
            Text("附加 / 自定义规则（每行一条，支持 @exit_clean / @entry_fast / @proxy）")
                .font(.system(size: 12, weight: .semibold))
            TextEditor(text: $rulesText)
                .font(.system(size: 12, design: .monospaced))
                .frame(height: 130)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(palette.hairline, lineWidth: 0.8))

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                Button("保存") {
                    draft.rawRules = rulesText
                        .components(separatedBy: "\n")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    onSave(draft)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 580)
    }
}
