import AppKit
import QuanClashCoreKit
import SwiftUI

public struct LogsView: View {
    @Bindable var store: AppStore
    @State private var levelFilter: String = "all"
    @State private var query = ""

    private let filters = ["all", "info", "warning", "error", "debug"]

    public init(store: AppStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 12) {
            GlassContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Picker("", selection: $levelFilter) {
                        ForEach(filters, id: \.self) { level in
                            Text(level.uppercased()).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 280)

                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        TextField("搜索日志内容…", text: $query)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                        if !query.isEmpty {
                            Button { query = "" } label: {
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

                    Button {
                        store.logsPaused.toggle()
                    } label: {
                        Label(store.logsPaused ? "继续" : "暂停", systemImage: store.logsPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 12))
                    }
                    .liquidGlassButton()

                    Button {
                        let text = filteredLogs
                            .map { "[\($0.level.uppercased())] \($0.payload)" }
                            .joined(separator: "\n")
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        store.showToast("已复制 \(filteredLogs.count) 条日志")
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .liquidGlassButton()
                    .disabled(filteredLogs.isEmpty)
                    .help("复制日志")

                    Button {
                        store.logs.removeAll()
                    } label: {
                        Image(systemName: "trash")
                    }
                    .liquidGlassButton()
                    .disabled(store.logs.isEmpty)
                    .help("清空日志")
                }
            }

            if filteredLogs.isEmpty {
                ContentUnavailableView(
                    "暂无日志输出",
                    systemImage: "terminal",
                    description: Text("核心启动后将实时推送路由与连接日志")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(filteredLogs) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                Text(entry.timestamp.formatted(date: .omitted, time: .standard))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                                    .frame(width: 64, alignment: .leading)
                                Text(entry.level.uppercased())
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(levelColor(entry.level))
                                    .frame(width: 52, alignment: .leading)
                                Text(entry.payload)
                                    .font(.system(size: 12, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(10)
                }
                .liquidGlassCard(cornerRadius: 16, variant: .regular)
            }
        }
        .padding(20)
    }

    private var filteredLogs: [LogEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.logs.filter { entry in
            let levelOK = (levelFilter == "all") || entry.level.lowercased().contains(levelFilter)
            let queryOK = q.isEmpty || entry.payload.lowercased().contains(q)
            return levelOK && queryOK
        }
    }

    private func levelColor(_ level: String) -> Color {
        switch level.lowercased() {
        case "error": return .red
        case "warning": return .orange
        case "debug": return .secondary
        default: return .accentColor
        }
    }
}
