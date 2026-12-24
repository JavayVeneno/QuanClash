import QuanClashCoreKit
import SwiftUI

public struct ProxyChainsView: View {
    @Bindable var store: AppStore
    @State private var editingChain: ProxyChainConfig?
    @State private var chainName = ""
    @State private var hops: [String] = []
    @State private var selectedHopToAdd = ""

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        HStack(spacing: 16) {
            // Left: Saved Proxy Chains
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("已配置链式代理")
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Button {
                        startNewChain()
                    } label: {
                        Label("新建链", systemImage: "plus")
                            .font(.system(size: 12))
                    }
                    .liquidGlassButton(prominent: true)
                }

                if store.proxyChains.isEmpty {
                    ContentUnavailableView(
                        "暂无链式代理",
                        systemImage: "point.3.connected.trianglepath.dotted",
                        description: Text("将多个节点串联为 Mihomo relay 链路，支持中转落地组合")
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(store.proxyChains) { chain in
                                chainListCard(chain)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .frame(minWidth: 280, maxWidth: 340, maxHeight: .infinity)
            .liquidGlassCard(cornerRadius: 18, variant: .regular)

            // Right: Chain Editor Canvas
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    MonochromeSymbolTile("point.3.connected.trianglepath.dotted")
                    Text(editingChain == nil ? "创建多跳链路" : "编辑链路")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Button("保存并应用") {
                        Task { await saveCurrentChain() }
                    }
                    .liquidGlassButton(prominent: true)
                    .disabled(chainName.trimmingCharacters(in: .whitespaces).isEmpty || hops.count < 2)
                }

                TextField("链路名称（如：香港中转 → 美国落地）", text: $chainName)
                    .textFieldStyle(.roundedBorder)

                // Live Route Preview
                HStack(spacing: 6) {
                    Text("本地")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule(variant: .clear)
                    ForEach(Array(hops.enumerated()), id: \.offset) { idx, hop in
                        Image(systemName: "arrow.right")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("\(idx + 1). \(hop)")
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .liquidGlassCapsule(variant: .tinted(.accentColor))
                    }
                    Spacer()
                }
                .padding(10)
                .liquidGlassCard(cornerRadius: 12, variant: .clear)

                // Add Hop Picker
                HStack(spacing: 8) {
                    Picker("添加节点", selection: $selectedHopToAdd) {
                        Text("选择节点…").tag("")
                        ForEach(store.leafNodeNames, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    .labelsHidden()
                    Button("加入链路") {
                        if !selectedHopToAdd.isEmpty {
                            hops.append(selectedHopToAdd)
                            selectedHopToAdd = ""
                        }
                    }
                    .liquidGlassButton()
                    .disabled(selectedHopToAdd.isEmpty)
                }

                // Hops Ordered List
                if hops.isEmpty {
                    Text("请至少添加 2 个节点构成链式代理（入口中转 → 出口落地）。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(Array(hops.enumerated()), id: \.offset) { idx, hop in
                                HStack(spacing: 10) {
                                    Text("第 \(idx + 1) 跳")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .frame(width: 48, alignment: .leading)
                                    Text(hop)
                                        .font(.system(size: 13, weight: .medium))
                                    Spacer()
                                    if idx > 0 {
                                        Button {
                                            hops.swapAt(idx, idx - 1)
                                        } label: {
                                            Image(systemName: "arrow.up")
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    if idx < hops.count - 1 {
                                        Button {
                                            hops.swapAt(idx, idx + 1)
                                        } label: {
                                            Image(systemName: "arrow.down")
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Button(role: .destructive) {
                                        hops.remove(at: idx)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(.red)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .liquidGlassCard(cornerRadius: 10, variant: .clear)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .liquidGlassCard(cornerRadius: 18, variant: .regular)
        }
        .padding(20)
    }

    private func chainListCard(_ chain: ProxyChainConfig) -> some View {
        let isEditing = editingChain?.id == chain.id
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(chain.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Toggle("", isOn: Binding(
                    get: { chain.enabled },
                    set: { next in
                        var updated = chain
                        updated.enabled = next
                        Task { await store.saveProxyChain(updated) }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
            Text(chain.hops.joined(separator: " → "))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            HStack {
                Button("编辑") {
                    editingChain = chain
                    chainName = chain.name
                    hops = chain.hops
                }
                .font(.caption)
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                Spacer()
                Button("删除", role: .destructive) {
                    if editingChain?.id == chain.id { startNewChain() }
                    Task { await store.deleteProxyChain(id: chain.id) }
                }
                .font(.caption)
                .buttonStyle(.plain)
                .foregroundStyle(.red)
            }
        }
        .padding(12)
        .liquidGlassCard(
            cornerRadius: 12,
            variant: isEditing ? .tinted(.accentColor) : .clear,
            interactive: true
        )
    }

    private func startNewChain() {
        editingChain = nil
        chainName = ""
        hops = []
        selectedHopToAdd = ""
    }

    private func saveCurrentChain() async {
        let trimmed = chainName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, hops.count >= 2 else { return }
        let model = ProxyChainConfig(
            id: editingChain?.id ?? UUID().uuidString,
            name: trimmed,
            hops: hops,
            enabled: editingChain?.enabled ?? true
        )
        await store.saveProxyChain(model)
        editingChain = model
    }
}
