import SwiftUI

struct CommandPaletteView: View {
    @Bindable var state: AppState
    @State private var query: String = ""
    @FocusState private var inputFocused: Bool

    private var p: ThemePalette { state.palette }

    private struct CommandEntry: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let symbol: String
        let action: () -> Void
    }

    private var entries: [CommandEntry] {
        let all: [CommandEntry] = [
            CommandEntry(title: "仪表盘", subtitle: "⌘1 · 实时速率与核心遥测", symbol: "square.grid.2x2") {
                state.currentPage = .dashboard
            },
            CommandEntry(title: "链式代理工作室", subtitle: "⌘3 · 编排双跳入口与纯净落地", symbol: "infinity") {
                state.currentPage = .chains
            },
            CommandEntry(title: "代理节点", subtitle: "⌘2 · 切换节点与极速测速", symbol: "globe") {
                state.currentPage = .proxies
            },
            CommandEntry(title: "智能路由", subtitle: "⌘4 · 官方内置规则、社区高星与自动发现", symbol: "arrow.triangle.branch") {
                state.currentPage = .routing
            },
            CommandEntry(title: "配置订阅（3D 叠卡）", subtitle: "⌘5 · 管理与导入订阅", symbol: "folder") {
                state.currentPage = .profiles
            },
            CommandEntry(title: "连接监控", subtitle: "⌘6 · 实时活跃连接与检查器", symbol: "waveform.path.ecg") {
                state.currentPage = .connections
            },
            CommandEntry(title: "应用流 AppFlow", subtitle: "⌘7 · 按 macOS 应用指定分流出口", symbol: "point.3.connected.trianglepath.dotted") {
                state.currentPage = .appflow
            },
            CommandEntry(title: "设置 → 通用与外观", subtitle: "主题、自定义颜色与启动行为", symbol: "sparkles") {
                state.currentPage = .settings
                state.isSettingsExpanded = true
                state.settingsSubPage = .appearance
            },
            CommandEntry(title: "设置 → 网络与虚拟网卡", subtitle: "协议栈与系统代理", symbol: "shield.lefthalf.filled") {
                state.currentPage = .settings
                state.isSettingsExpanded = true
                state.settingsSubPage = .network
            },
            CommandEntry(title: "设置 → 内核与 DNS", subtitle: "内核状态、DNS 与规则库", symbol: "cpu") {
                state.currentPage = .settings
                state.isSettingsExpanded = true
                state.settingsSubPage = .core
            },
            CommandEntry(title: "设置 → 关于", subtitle: "版本、仓库与使用条款", symbol: "info.circle") {
                state.currentPage = .settings
                state.isSettingsExpanded = true
                state.settingsSubPage = .about
            },
            CommandEntry(title: "切换主题（浅色 / 深色 / OLED）", subtitle: "切换界面外观主题", symbol: "circle.lefthalf.filled") {
                let modes = AppThemeMode.allCases
                let next = modes[((modes.firstIndex(of: state.themeMode) ?? 0) + 1) % modes.count]
                state.themeMode = next
            },
            CommandEntry(title: "对当前代理组执行测速", subtitle: "探测当前选中代理组节点延迟", symbol: "bolt.fill") {
                state.delayTestCurrentGroup()
            }
        ]

        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return all }
        return all.filter { $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q) }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(p.isDark ? 0.45 : 0.24)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }

            SpatialCrystalCard(palette: p, cornerRadius: 20) {
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(p.ink3)
                        TextField("搜索页面、设置子菜单、节点或快捷操作…", text: $query)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .foregroundStyle(p.ink1)
                            .focused($inputFocused)
                            .onSubmit {
                                if let first = entries.first {
                                    first.action()
                                    dismiss()
                                }
                            }
                        Button { dismiss() } label: {
                            Text("ESC")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(p.ink3)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 5).fill(p.wellBackground))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)

                    Rectangle().fill(p.hairline).frame(height: 0.6)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 3) {
                            ForEach(entries) { entry in
                                Button {
                                    entry.action()
                                    dismiss()
                                } label: {
                                    HStack(spacing: 11) {
                                        Image(systemName: entry.symbol)
                                            .font(.system(size: 13.5, weight: .medium))
                                            .foregroundStyle(p.accent)
                                            .frame(width: 24)
                                        VStack(alignment: .leading, spacing: 1.5) {
                                            Text(entry.title)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(p.ink1)
                                            Text(entry.subtitle)
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(p.ink3)
                                        }
                                        Spacer()
                                        Text("↵")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(p.accent)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8.5)
                                    .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(8)
                    }
                    .frame(maxHeight: 320)
                }
            }
            .frame(width: 490)
            .padding(.top, 78)
        }
        .onAppear {
            inputFocused = true
        }
        .onExitCommand {
            dismiss()
        }
    }

    private func dismiss() {
        withAnimation(.easeOut(duration: 0.16)) {
            state.showCommandPalette = false
        }
    }
}
