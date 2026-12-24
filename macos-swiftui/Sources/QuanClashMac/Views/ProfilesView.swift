import AppKit
import QuanClashCoreKit
import SwiftUI
import UniformTypeIdentifiers

public struct ProfilesView: View {
    @Bindable var store: AppStore
    @State private var showImportURLSheet = false
    @State private var importName = ""
    @State private var importURL = ""
    @State private var editingProfile: ProfileItem?
    @State private var editorContent = ""
    @State private var editorError: String?

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 14) {
            topBar

            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 290), spacing: 14)],
                    spacing: 14
                ) {
                    ForEach(store.profiles) { profile in
                        profileCard(profile)
                    }
                }
                .padding(.bottom, 20)
            }
        }
        .padding(20)
        .sheet(isPresented: $showImportURLSheet) {
            importURLSheet
        }
        .sheet(item: $editingProfile) { profile in
            yamlEditorSheet(profile: profile)
        }
    }

    private var topBar: some View {
        GlassContainer(spacing: 8) {
            HStack(spacing: 10) {
                Text("共 \(store.profiles.count) 个配置文件")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    openLocalYamlPicker()
                } label: {
                    Label("导入本地 YAML", systemImage: "folder")
                        .font(.system(size: 12))
                }
                .liquidGlassButton()

                Button {
                    importName = ""
                    importURL = ""
                    showImportURLSheet = true
                } label: {
                    Label("从订阅链接导入", systemImage: "link.badge.plus")
                        .font(.system(size: 12, weight: .semibold))
                }
                .liquidGlassButton(prominent: true)
            }
        }
    }

    private func profileCard(_ profile: ProfileItem) -> some View {
        let isActive = store.activeProfile?.id == profile.id
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                MonochromeSymbolTile(profile.url == nil ? "doc.text" : "cloud", size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(profile.name)
                            .font(.system(size: 14.5, weight: .semibold))
                            .lineLimit(1)
                        if isActive {
                            Text("当前使用")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.14), in: Capsule())
                        }
                    }
                    Text(profile.url ?? "本地配置文件")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
            }

            if let info = profile.subscriptionInfo, info.total > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: info.usedRatio)
                        .tint(.accentColor)
                    HStack {
                        Text("已用 \(TrafficFormatter.bytes(info.upload + info.download)) / \(TrafficFormatter.bytes(info.total))")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Spacer()
                        if info.expire > 0 {
                            let date = Date(timeIntervalSince1970: TimeInterval(info.expire))
                            Text("到期 \(date.formatted(date: .numeric, time: .omitted))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                Text("更新于 \(profile.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()

                if profile.url != nil {
                    Button {
                        Task { await store.refreshProfile(profile) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5))
                    }
                    .liquidGlassButton()
                    .disabled(store.isImportingProfile)
                    .help("更新订阅")
                }

                Button {
                    editorContent = store.readProfileYAML(profile)
                    editorError = nil
                    editingProfile = profile
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11.5))
                }
                .liquidGlassButton()
                .help("编辑 YAML")

                if store.profiles.count > 1 {
                    Button(role: .destructive) {
                        Task { await store.deleteProfile(profile) }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.red)
                    }
                    .liquidGlassButton()
                    .help("删除配置")
                }
            }
        }
        .padding(16)
        .liquidGlassCard(
            cornerRadius: 16,
            variant: isActive ? .tinted(.accentColor) : .regular,
            interactive: true
        )
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .onTapGesture {
            if !isActive {
                Task { await store.selectProfile(profile) }
            }
        }
    }

    private var importURLSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("导入远程订阅")
                    .font(.system(size: 16, weight: .bold))
                Spacer()
                Button {
                    showImportURLSheet = false
                } label: {
                    Image(systemName: "xmark")
                }
                .liquidGlassButton()
            }

            TextField("配置名称（选填，留空自动取域名）", text: $importName)
                .textFieldStyle(.roundedBorder)

            TextField("https://example.com/clash.yaml", text: $importURL)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button("取消") { showImportURLSheet = false }
                    .liquidGlassButton()
                Button {
                    Task {
                        await store.importProfileFromURL(name: importName, urlString: importURL)
                        showImportURLSheet = false
                    }
                } label: {
                    if store.isImportingProfile {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("下载并导入")
                    }
                }
                .liquidGlassButton(prominent: true)
                .disabled(importURL.trimmingCharacters(in: .whitespaces).isEmpty || store.isImportingProfile)
            }
        }
        .padding(20)
        .frame(width: 460)
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    private func yamlEditorSheet(profile: ProfileItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("编辑配置 · \(profile.name)")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Button("取消") { editingProfile = nil }
                    .liquidGlassButton()
                Button("校验并保存") {
                    Task {
                        let err = await store.saveProfileYAML(profile, content: editorContent)
                        if let err {
                            editorError = err
                        } else {
                            editingProfile = nil
                        }
                    }
                }
                .liquidGlassButton(prominent: true)
            }

            if let editorError {
                Text("配置语法校验失败：\(editorError)")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }

            TextEditor(text: $editorContent)
                .font(.system(size: 12, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .liquidGlassCard(cornerRadius: 12, variant: .clear)
        }
        .padding(18)
        .frame(width: 720, height: 520)
        .liquidGlassCard(cornerRadius: 18, variant: .regular)
    }

    private func openLocalYamlPicker() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [
            UTType(filenameExtension: "yaml") ?? .plainText,
            UTType(filenameExtension: "yml") ?? .plainText,
        ]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            Task { await store.importProfileFromFile(url) }
        }
    }
}
