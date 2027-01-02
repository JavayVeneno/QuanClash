import CoreTransferable
import Foundation
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Navigation & Settings Tree

enum NavPage: String, CaseIterable, Identifiable, Hashable {
    case dashboard
    case proxies
    case chains
    case routing
    case profiles
    case connections
    case appflow
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "仪表盘"
        case .proxies: return "代理"
        case .chains: return "链式代理"
        case .routing: return "智能路由"
        case .profiles: return "配置"
        case .connections: return "连接"
        case .appflow: return "应用流"
        case .settings: return "设置"
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .proxies: return "globe"
        case .chains: return "infinity"
        case .routing: return "arrow.triangle.branch"
        case .profiles: return "folder"
        case .connections: return "waveform.path.ecg"
        case .appflow: return "point.3.connected.trianglepath.dotted"
        case .settings: return "gearshape"
        }
    }

    var shortcutLabel: String {
        switch self {
        case .dashboard: return "⌘1"
        case .proxies: return "⌘2"
        case .chains: return "⌘3"
        case .routing: return "⌘4"
        case .profiles: return "⌘5"
        case .connections: return "⌘6"
        case .appflow: return "⌘7"
        case .settings: return "⌘,"
        }
    }
}

enum SettingsSubPage: String, CaseIterable, Identifiable, Hashable {
    case appearance
    case network
    case core
    case sync
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appearance: return "通用与外观"
        case .network: return "网络与虚拟网卡"
        case .core: return "内核与 DNS"
        case .sync: return "云端同步"
        case .about: return "关于"
        }
    }

    var subtitle: String {
        switch self {
        case .appearance: return ""
        case .network: return ""
        case .core: return ""
        case .sync: return ""
        case .about: return ""
        }
    }
}

// MARK: - Theme & Preferences

enum AppThemeMode: String, CaseIterable, Identifiable, Codable {
    case light
    case dark
    case oled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "浅色"
        case .dark: return "深色"
        case .oled: return "纯黑 OLED"
        }
    }

    var subtitle: String {
        switch self {
        case .light: return ""
        case .dark: return ""
        case .oled: return ""
        }
    }

    var isDark: Bool { self != .light }

    var preferredColorScheme: ColorScheme {
        self == .light ? .light : .dark
    }
}

enum AccentPreset: String, CaseIterable, Identifiable, Codable {
    case indigo = "#6C5CE7"
    case ocean = "#007AFF"
    case emerald = "#10B981"
    case sunset = "#F97316"
    case rose = "#EC4899"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .indigo: return "靛蓝紫"
        case .ocean: return "海洋蓝"
        case .emerald: return "翡翠绿"
        case .sunset: return "暖日橙"
        case .rose: return "玫瑰绯"
        }
    }

    var color: Color { Color(hex: rawValue) }
}

enum CoreEngineKind: String, CaseIterable, Identifiable, Codable {
    case mihomo
    case seraph = "seraph"

    /// Enable the selectable core switcher now that Seraph is integrated as an optional kernel.
    static let showExperimentalEngineSwitcher: Bool = true

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mihomo: return "Mihomo"
        case .seraph: return "Seraph"
        }
    }

    var shortBadge: String {
        switch self {
        case .mihomo: return "mihomo"
        case .seraph: return "seraph"
        }
    }

    var binaryNames: [String] {
        switch self {
        case .mihomo: return ["QuanClashCore"]
        case .seraph: return ["seraph", "seraph-slim", "QuanCore", "quan-core"]
        }
    }

    init?(persistedRawValue: String) {
        if let exact = CoreEngineKind(rawValue: persistedRawValue) {
            self = exact
        } else if persistedRawValue == "rust" || persistedRawValue == "quancore" {
            self = .seraph
        } else {
            return nil
        }
    }
}

enum BackupRestoreStrategy: String, CaseIterable, Identifiable, Codable {
    case merge
    case overwrite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .merge: return "合并"
        case .overwrite: return "覆盖"
        }
    }
}

struct AppBackupBundle: Codable {
    var version: Int
    var exportedAt: Date
    var profiles: [ProfileSubscription]
    var activeProfileId: UUID?
    var chains: [ProxyChainModel]
    var appFlowRules: [SavedAppFlowRule]
    var profileYAMLs: [String: String]

    init(
        version: Int = 2,
        exportedAt: Date = Date(),
        profiles: [ProfileSubscription],
        activeProfileId: UUID?,
        chains: [ProxyChainModel],
        appFlowRules: [SavedAppFlowRule],
        profileYAMLs: [String: String]
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.profiles = profiles
        self.activeProfileId = activeProfileId
        self.chains = chains
        self.appFlowRules = appFlowRules
        self.profileYAMLs = profileYAMLs
    }
}

enum OutboundMode: String, CaseIterable, Identifiable, Codable {
    case rule = "rule"
    case global = "global"
    case direct = "direct"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rule: return "规则"
        case .global: return "全局"
        case .direct: return "直连"
        }
    }
}

enum TunStackMode: String, CaseIterable, Identifiable, Codable {
    case mixed
    case system
    case gvisor

    var id: String { rawValue }
}

enum DNSSecurityMode: String, CaseIterable, Identifiable, Codable {
    case proxyOnly
    case compatible

    var id: String { rawValue }

    var title: String {
        switch self {
        case .proxyOnly: return "严格防泄漏"
        case .compatible: return "兼容模式"
        }
    }
}

enum ProxiesGroupMode: String, CaseIterable, Identifiable, Codable {
    case region
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .region: return "按地区"
        case .all: return "全部"
        }
    }
}

enum ProxiesLayoutMode: String, CaseIterable, Identifiable, Codable {
    case card
    case list

    var id: String { rawValue }
}

enum ProxiesSortType: String, CaseIterable, Identifiable, Codable {
    case none
    case delay
    case name
    case purity

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .none: return "默认顺序"
        case .delay: return "按延迟排序"
        case .name: return "按名称排序"
        case .purity: return "按纯净度排序"
        }
    }

    var shortLabel: String {
        switch self {
        case .none: return ""
        case .delay: return "延迟"
        case .name: return "名称"
        case .purity: return "纯净"
        }
    }
}

// MARK: - Proxy Groups & Nodes

enum ProxyGroupType: String, Codable, Hashable {
    case selector = "Selector"
    case urlTest = "URLTest"
    case fallback = "Fallback"
    case loadBalance = "LoadBalance"
    case relay = "Relay"

    init(yamlOrCoreType raw: String) {
        switch raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) {
        case "select", "selector": self = .selector
        case "url-test", "urltest": self = .urlTest
        case "fallback": self = .fallback
        case "load-balance", "loadbalance": self = .loadBalance
        case "relay": self = .relay
        default: self = .selector
        }
    }

    var isComputedSelected: Bool {
        self == .urlTest || self == .fallback || self == .loadBalance
    }

    var displayLabel: String {
        switch self {
        case .selector: return "手动选择"
        case .urlTest: return "自动测速"
        case .fallback: return "故障转移"
        case .loadBalance: return "负载均衡"
        case .relay: return "中继"
        }
    }
}

struct ProxyNodeItem: Identifiable, Hashable, Codable {
    var id: String { name }
    let name: String
    let protocolName: String
    let server: String?
    let port: Int?
    let supportsUdp: Bool
    let existingDialer: String?
    let regionId: String
    let regionLabel: String
    let regionFlag: String?
    var isProvider: Bool = false
    var isChain: Bool = false

    var isQuic: Bool {
        let lower = protocolName.lowercased()
        return lower.contains("hysteria") || lower.contains("tuic") || lower.contains("quic")
    }
}

struct ProxyGroupItem: Identifiable, Hashable, Codable {
    var id: String { name }
    let name: String
    let type: ProxyGroupType
    var memberNames: [String]
    var now: String?
    var testUrl: String?
}

struct ProxySectionModel: Identifiable, Hashable {
    let id: String
    let title: String?
    let flag: String?
    let members: [ProxyNodeItem]
    let collapsible: Bool
    let expandedByDefault: Bool
}

// MARK: - Proxy Chains (matches lib/models/proxy_chain.dart)

let chainAggregateGroupName = "链式代理"

enum ChainStrategy: String, CaseIterable, Codable, Identifiable {
    case fallback = "fallback"
    case urlTest = "url-test"
    case select = "select"

    var id: String { rawValue }
}

enum ChainFailurePolicy: String, CaseIterable, Codable, Identifiable {
    case block
    case directFallback

    var id: String { rawValue }

    var title: String {
        switch self {
        case .block: return "严格阻断（推荐）"
        case .directFallback: return "直连回退（可能暴露真实 IP）"
        }
    }
}

struct ProxyChainModel: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var profileId: UUID
    var name: String
    var enabled: Bool = true
    var entryStrategy: ChainStrategy = .fallback
    var exitStrategy: ChainStrategy = .fallback
    var entryNodes: [String] = []
    var exitNodes: [String] = []
    var failurePolicy: ChainFailurePolicy = .block
    var toleranceMs: Int = 50
    var intervalSeconds: Int = 300

    var groupName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var entryGroupName: String {
        "\(groupName) · 入口"
    }

    func exitCopyName(for member: String) -> String {
        if exitNodes.count == 1 && failurePolicy == .block {
            return groupName
        }
        return "\(groupName) / \(member)"
    }

    func exitDirectCopyName(for member: String) -> String {
        "\(groupName) / \(member) · 直连"
    }
}

enum ChainDragSource: String, Codable, Hashable {
    case pool
    case entry
    case exit
}

struct ChainDragPayload: Codable, Hashable, Transferable {
    let nodeName: String
    let source: ChainDragSource

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .utf8PlainText)
    }
}

enum ChainPoolSort: String, CaseIterable, Identifiable {
    case delay
    case name

    var id: String { rawValue }

    var title: String {
        switch self {
        case .delay: return "延迟"
        case .name: return "名称"
        }
    }
}

enum ChainIssueSeverity: String, Codable {
    case error
    case warning
}

enum ChainTargetSide: String, Codable {
    case entry
    case exit
    case chain
}

struct ChainValidationIssue: Identifiable, Hashable {
    let id = UUID()
    let severity: ChainIssueSeverity
    let side: ChainTargetSide
    let nodeName: String?
    let message: String

    var isError: Bool { severity == .error }
    var targetKey: String {
        if let nodeName, side == .entry || side == .exit {
            return "card-\(side.rawValue)-\(nodeName)"
        }
        return "box-\(side.rawValue)"
    }
}

// MARK: - Profiles (matches lib/models/profile.dart & profiles.dart)

enum ProfileSourceType: String, Codable {
    case url
    case file

    var label: String {
        switch self {
        case .url: return "订阅"
        case .file: return "本地文件"
        }
    }

    var sourceBadge: String {
        switch self {
        case .url: return "远程订阅"
        case .file: return "本地 YAML"
        }
    }
}

struct ProfileSubscriptionInfo: Hashable, Codable {
    var uploadBytes: Int64 = 0
    var downloadBytes: Int64 = 0
    var totalBytes: Int64 = 0
    var expireTimestamp: Int64 = 0

    var usedBytes: Int64 { max(0, uploadBytes + downloadBytes) }
    var hasTraffic: Bool { totalBytes > 0 }

    var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(max(Double(usedBytes) / Double(totalBytes) * 100.0, 0), 100)
    }

    var remainingPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return max(0, 100.0 - usedPercent)
    }

    var expireDate: Date? {
        guard expireTimestamp > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(expireTimestamp))
    }

    var daysRemaining: Int? {
        guard let expireDate else { return nil }
        let seconds = expireDate.timeIntervalSinceNow
        return max(0, Int(seconds / 86400))
    }
}

struct ProfileSubscription: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    var label: String
    var sourceType: ProfileSourceType
    var url: String
    var localFileName: String
    var originalFilePath: String?
    var autoUpdate: Bool = true
    var autoUpdateHours: Int = 24
    var lastUpdateDate: Date?
    var subscriptionInfo: ProfileSubscriptionInfo?
    var nodeCount: Int = 0
    var groupCount: Int = 0
    var chainsEnabled: Bool = true
    var currentGroupName: String?
    var selectedMap: [String: String] = [:]

    var displayName: String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if sourceType == .url, let host = URL(string: url)?.host, !host.isEmpty {
            return host
        }
        return localFileName
    }

    var autoUpdateSummary: String {
        if sourceType == .file { return "手动" }
        guard autoUpdate else { return "已关闭" }
        return "每 \(autoUpdateHours) 小时"
    }
}

// MARK: - Telemetry, Connections & AppFlow

struct SpeedSample: Identifiable, Hashable {
    let id = UUID()
    let timestamp: String
    let downloadBytesPerSec: Double
    let uploadBytesPerSec: Double
}

struct NodeSpeedMeasurement: Hashable {
    let nodeName: String
    let latencyMs: Int
    let downloadMbps: Double?
    let measuredAt: Date
}

struct ActiveConnectionItem: Identifiable, Hashable {
    let id: String
    let host: String
    let processName: String
    let monogram: String
    let accentHex: String
    let matchedRule: String
    let egress: String
    let isChain: Bool
    let downloadLabel: String
    let uploadLabel: String
    let latencyMs: Int?
    let remoteAddress: String
    let protocolLabel: String
}

struct AppFlowEntry: Identifiable, Hashable, Codable {
    var id: String { bundlePath.isEmpty ? bundleId : bundlePath }
    var name: String
    var bundleId: String
    var bundlePath: String
    var executablePath: String
    var monogram: String
    var accentHex: String
    var targetEgress: String
    var isEnabled: Bool
    var activeConnections: Int
    var trafficLabel: String
}

// MARK: - Formatting & Color Helpers

enum ByteFormatter {
    static func string(bytes: Int64) -> String {
        let b = Double(max(0, bytes))
        let kb = 1024.0
        let mb = kb * 1024.0
        let gb = mb * 1024.0
        let tb = gb * 1024.0
        if b >= tb { return String(format: "%.2f TB", b / tb) }
        if b >= gb { return String(format: "%.2f GB", b / gb) }
        if b >= mb { return String(format: "%.1f MB", b / mb) }
        if b >= kb { return String(format: "%.1f KB", b / kb) }
        return "\(Int(b)) B"
    }

    static func speed(bytesPerSec: Double) -> String {
        let b = max(0, bytesPerSec)
        let kb = 1024.0
        let mb = kb * 1024.0
        if b >= mb { return String(format: "%.1f MB/s", b / mb) }
        if b >= kb { return String(format: "%.1f KB/s", b / kb) }
        return String(format: "%.0f B/s", b)
    }

    /// Ultra-compact speed readout for the two-line stacked macOS menu bar indicator.
    static func compactMenuBarSpeed(bytesPerSec: Double) -> String {
        let b = max(0, bytesPerSec)
        let kb = 1024.0
        let mb = kb * 1024.0
        let gb = mb * 1024.0
        if b >= gb { return String(format: "%.1f GB/s", b / gb) }
        if b >= 100.0 * mb { return String(format: "%.0f MB/s", b / mb) }
        if b >= mb { return String(format: "%.1f MB/s", b / mb) }
        if b >= 10.0 * kb { return String(format: "%.0f KB/s", b / kb) }
        if b >= 100.0 { return String(format: "%.1f KB/s", b / kb) }
        return "0 KB/s"
    }

    static func relativeUpdateString(from date: Date?) -> String {
        guard let date else { return "从未更新" }
        let delta = max(0, Int(Date().timeIntervalSince(date)))
        if delta < 60 { return "刚刚更新" }
        if delta < 3600 { return "\(delta / 60) 分钟前" }
        if delta < 86400 { return "\(delta / 3600) 小时前" }
        let fmt = DateFormatter()
        fmt.dateFormat = "MM-dd HH:mm"
        return fmt.string(from: date)
    }

    static func dateOnly(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: date)
    }
}

extension Color {
    init(hex: String, opacity: Double = 1.0) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (108, 92, 231)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: opacity
        )
    }
}
