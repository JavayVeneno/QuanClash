import Foundation

// MARK: - Navigation & Core Enums

public enum SidebarDestination: String, CaseIterable, Identifiable, Hashable, Codable {
    case dashboard
    case proxies
    case chains
    case appFlow
    case profiles
    case connections
    case logs
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .dashboard: return "仪表盘"
        case .proxies: return "代理节点"
        case .chains: return "链式代理"
        case .appFlow: return "应用分流"
        case .profiles: return "配置订阅"
        case .connections: return "连接监控"
        case .logs: return "运行日志"
        case .settings: return "偏好设置"
        }
    }

    public var systemImage: String {
        switch self {
        case .dashboard: return "gauge.with.dots.needle.67percent"
        case .proxies: return "globe"
        case .chains: return "point.3.connected.trianglepath.dotted"
        case .appFlow: return "app.badge.checkmark"
        case .profiles: return "doc.text"
        case .connections: return "arrow.left.arrow.right"
        case .logs: return "terminal"
        case .settings: return "gearshape"
        }
    }

    public var shortcutKey: String? {
        switch self {
        case .dashboard: return "1"
        case .proxies: return "2"
        case .chains: return "3"
        case .appFlow: return "4"
        case .profiles: return "5"
        case .connections: return "6"
        case .logs: return "7"
        case .settings: return ","
        }
    }

    public static var primaryItems: [SidebarDestination] {
        [.dashboard, .proxies, .chains, .profiles]
    }

    public static var systemItems: [SidebarDestination] {
        [.appFlow, .connections, .logs, .settings]
    }
}

public enum OutboundMode: String, CaseIterable, Identifiable, Codable {
    case rule
    case global
    case direct

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .rule: return "规则"
        case .global: return "全局"
        case .direct: return "直连"
        }
    }

    public var systemImage: String {
        switch self {
        case .rule: return "arrow.triangle.branch"
        case .global: return "globe"
        case .direct: return "arrow.right"
        }
    }
}

public enum CoreStatus: String, Codable {
    case disconnected
    case connecting
    case connected
    case error

    public var label: String {
        switch self {
        case .disconnected: return "未连接"
        case .connecting: return "连接中"
        case .connected: return "已连接"
        case .error: return "异常"
        }
    }
}

public enum CoreLogLevel: String, CaseIterable, Identifiable, Codable {
    case debug
    case info
    case warning
    case error
    case silent

    public var id: String { rawValue }
    public var displayName: String { rawValue.uppercased() }
}

public enum TunStack: String, CaseIterable, Identifiable, Codable {
    case system
    case gvisor
    case mixed

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .system: return "System"
        case .gvisor: return "gVisor"
        case .mixed: return "Mixed"
        }
    }
}

public enum AppAppearance: String, CaseIterable, Identifiable, Codable {
    case system
    case light
    case dark

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
}

// MARK: - Go Core Wire Protocol (core/action.go & core/constant.go)

public enum CoreActionMethod: String, Codable {
    case message
    case initClash
    case getIsInit
    case forceGc
    case shutdown
    case validateConfig
    case updateConfig
    case setupConfig
    case getProxies
    case changeProxy
    case getTraffic
    case getTotalTraffic
    case resetTraffic
    case asyncTestDelay
    case testNodeQuality
    case getConnections
    case closeConnections
    case resetConnections
    case closeConnection
    case getAppFlowRules
    case setAppFlowRules
    case getExternalProviders
    case updateGeoData
    case startLog
    case stopLog
    case startListener
    case stopListener
    case getMemory
    case getVersion
}

public struct CoreInitParams: Codable {
    public let homeDir: String
    public let version: Int

    public init(homeDir: String, version: Int = 1) {
        self.homeDir = homeDir
        self.version = version
    }

    enum CodingKeys: String, CodingKey {
        case homeDir = "home-dir"
        case version
    }
}

public struct CoreSetupParams: Codable {
    public let selectedMap: [String: String]
    public let testURL: String

    public init(selectedMap: [String: String] = [:], testURL: String) {
        self.selectedMap = selectedMap
        self.testURL = testURL
    }

    enum CodingKeys: String, CodingKey {
        case selectedMap = "selected-map"
        case testURL = "test-url"
    }
}

public struct CoreTunSchema: Codable {
    public var enable: Bool
    public var device: String
    public var stack: String
    public var dnsHijack: [String]
    public var autoRoute: Bool
    public var routeAddress: [String]?

    public init(
        enable: Bool,
        device: String = "utun",
        stack: String = "mixed",
        dnsHijack: [String] = ["any:53"],
        autoRoute: Bool = true,
        routeAddress: [String]? = []
    ) {
        self.enable = enable
        self.device = device
        self.stack = stack
        self.dnsHijack = dnsHijack
        self.autoRoute = autoRoute
        self.routeAddress = routeAddress
    }

    enum CodingKeys: String, CodingKey {
        case enable
        case device
        case stack
        case dnsHijack = "dns-hijack"
        case autoRoute = "auto-route"
        case routeAddress = "route-address"
    }
}

public struct CoreUpdateParams: Codable {
    public var tun: CoreTunSchema?
    public var allowLan: Bool?
    public var mixedPort: Int?
    public var findProcessMode: String?
    public var mode: String?
    public var logLevel: String?
    public var ipv6: Bool?
    public var sniffing: Bool?
    public var tcpConcurrent: Bool?
    public var unifiedDelay: Bool?

    public init(
        tun: CoreTunSchema? = nil,
        allowLan: Bool? = nil,
        mixedPort: Int? = nil,
        findProcessMode: String? = nil,
        mode: String? = nil,
        logLevel: String? = nil,
        ipv6: Bool? = nil,
        sniffing: Bool? = nil,
        tcpConcurrent: Bool? = nil,
        unifiedDelay: Bool? = nil
    ) {
        self.tun = tun
        self.allowLan = allowLan
        self.mixedPort = mixedPort
        self.findProcessMode = findProcessMode
        self.mode = mode
        self.logLevel = logLevel
        self.ipv6 = ipv6
        self.sniffing = sniffing
        self.tcpConcurrent = tcpConcurrent
        self.unifiedDelay = unifiedDelay
    }

    enum CodingKeys: String, CodingKey {
        case tun
        case allowLan = "allow-lan"
        case mixedPort = "mixed-port"
        case findProcessMode = "find-process-mode"
        case mode
        case logLevel = "log-level"
        case ipv6
        case sniffing
        case tcpConcurrent = "tcp-concurrent"
        case unifiedDelay = "unified-delay"
    }
}

public struct CoreChangeProxyParams: Codable {
    public let groupName: String
    public let proxyName: String

    public init(groupName: String, proxyName: String) {
        self.groupName = groupName
        self.proxyName = proxyName
    }

    enum CodingKeys: String, CodingKey {
        case groupName = "group-name"
        case proxyName = "proxy-name"
    }
}

public struct CoreTestDelayParams: Codable {
    public let proxyName: String
    public let testUrl: String
    public let timeout: Int64

    public init(proxyName: String, testUrl: String, timeout: Int64 = 5000) {
        self.proxyName = proxyName
        self.testUrl = testUrl
        self.timeout = timeout
    }

    enum CodingKeys: String, CodingKey {
        case proxyName = "proxy-name"
        case testUrl = "test-url"
        case timeout
    }
}

public struct CoreDelayResult: Codable, Hashable {
    public let url: String?
    public let name: String
    public let value: Int32

    public init(url: String? = nil, name: String, value: Int32) {
        self.url = url
        self.name = name
        self.value = value
    }
}

// MARK: - Proxies & Groups

public struct ProxyHistoryEntry: Codable, Hashable {
    public let time: String?
    public let delay: Int?
}

public struct RawProxyNode: Codable, Hashable {
    public let name: String?
    public let type: String?
    public let now: String?
    public let all: [String]?
    public let udp: Bool?
    public let history: [ProxyHistoryEntry]?
    public let testUrl: String?
}

public struct ProxiesResponse: Codable {
    public let all: [String]?
    public let proxies: [String: RawProxyNode]?
}

public struct ProxyGroupModel: Identifiable, Hashable {
    public var id: String { name }
    public let name: String
    public let type: String
    public var now: String
    public let all: [String]
    public let testUrl: String?

    public var isSelectable: Bool {
        let lower = type.lowercased()
        return lower == "selector" || lower == "fallback" || lower == "urltest" || lower == "relay"
    }

    public init(name: String, type: String, now: String, all: [String], testUrl: String? = nil) {
        self.name = name
        self.type = type
        self.now = now
        self.all = all
        self.testUrl = testUrl
    }
}

public struct ProxyNodeModel: Identifiable, Hashable {
    public var id: String { name }
    public let name: String
    public let type: String
    public let udp: Bool
    public let isGroup: Bool
    public let region: String

    public init(name: String, type: String, udp: Bool = true, isGroup: Bool = false, region: String? = nil) {
        self.name = name
        self.type = type
        self.udp = udp
        self.isGroup = isGroup
        self.region = region ?? RegionClassifier.classify(name)
    }
}

// MARK: - Node Quality (core/node_quality.go)

public struct NodeQualityRequestPayload: Codable {
    public let proxyName: String
    public let providers: [String]
    public let qualityURLs: [String]?

    public init(proxyName: String, providers: [String] = ["cloudflare", "ippure"], qualityURLs: [String]? = nil) {
        self.proxyName = proxyName
        self.providers = providers
        self.qualityURLs = qualityURLs
    }

    enum CodingKeys: String, CodingKey {
        case proxyName = "proxy-name"
        case providers
        case qualityURLs = "quality-urls"
    }
}

public struct NodeQualityProbe: Codable, Hashable {
    public let provider: String
    public let status: String
    public let reason: String?
    public let egressIp: String?
    public let colo: String?
    public let country: String?
    public let ttfbMs: Int64?
    public let riskScore: Int?
    public let isResidential: Bool?
}

public struct NodeQualityResult: Codable, Hashable {
    public let schemaVersion: Int
    public let source: String
    public let proxyName: String
    public let sampledAt: String
    public let network: NodeQualityProbe
    public let quality: NodeQualityProbe
}

// MARK: - AppFlow Rules (core/appflow_rules.go)

public struct AppFlowRuleSpec: Codable, Identifiable, Hashable {
    public var id: String { sessionId }
    public let sessionId: String
    public var appName: String
    public var bundlePath: String
    public var executablePath: String
    public var targetProxy: String
    public var includeChildren: Bool
    public var enabled: Bool

    public init(
        sessionId: String = UUID().uuidString,
        appName: String,
        bundlePath: String,
        executablePath: String,
        targetProxy: String,
        includeChildren: Bool = true,
        enabled: Bool = true
    ) {
        self.sessionId = sessionId
        self.appName = appName
        self.bundlePath = bundlePath
        self.executablePath = executablePath
        self.targetProxy = targetProxy
        self.includeChildren = includeChildren
        self.enabled = enabled
    }
}

public struct AppFlowRuleStatus: Codable, Identifiable, Hashable {
    public var id: String { sessionId }
    public let sessionId: String
    public let appName: String?
    public let bundlePath: String?
    public let executablePath: String
    public let targetProxy: String
    public let includeChildren: Bool
    public let enabled: Bool
    public let active: Bool
    public let invalidReason: String?
    public let matchedTcpCount: Int64
    public let matchedUdpCount: Int64
    public let lastMatchedUnixMs: Int64
    public let lastMatchedProcess: String?
}

public struct AppFlowRulesSnapshot: Codable {
    public let coreActive: Bool
    public let configEpoch: UInt64
    public let rules: [AppFlowRuleStatus]
}

// MARK: - Traffic, Connections & Logs

public struct TrafficSample: Identifiable, Hashable {
    public let id = UUID()
    public let timestamp: Date
    public let up: Int64
    public let down: Int64

    public init(timestamp: Date = Date(), up: Int64, down: Int64) {
        self.timestamp = timestamp
        self.up = up
        self.down = down
    }
}

public struct TrafficPair: Codable, Hashable {
    public let up: Int64
    public let down: Int64

    public init(up: Int64 = 0, down: Int64 = 0) {
        self.up = up
        self.down = down
    }
}

public struct ConnectionMetadata: Codable, Hashable {
    public let network: String?
    public let type: String?
    public let sourceIP: String?
    public let destinationIP: String?
    public let sourcePort: String?
    public let destinationPort: String?
    public let host: String?
    public let process: String?
    public let processPath: String?

    public var displayHost: String {
        if let host, !host.isEmpty {
            return destinationPort.map { "\(host):\($0)" } ?? host
        }
        let ip = destinationIP ?? "unknown"
        return destinationPort.map { "\(ip):\($0)" } ?? ip
    }
}

public struct ConnectionTracker: Codable, Identifiable, Hashable {
    public let id: String
    public let metadata: ConnectionMetadata
    public let upload: Int64
    public let download: Int64
    public let start: String?
    public let chains: [String]?
    public let rule: String?
    public let rulePayload: String?

    public var outboundSummary: String {
        (chains ?? []).reversed().joined(separator: " → ")
    }
}

public struct ConnectionsSnapshot: Codable {
    public let downloadTotal: Int64?
    public let uploadTotal: Int64?
    public let connections: [ConnectionTracker]?
}

public struct LogEntry: Identifiable, Hashable {
    public let id = UUID()
    public let timestamp: Date
    public let level: String
    public let payload: String

    public init(timestamp: Date = Date(), level: String, payload: String) {
        self.timestamp = timestamp
        self.level = level
        self.payload = payload
    }
}

// MARK: - Profiles & Proxy Chains

public struct SubscriptionInfo: Codable, Hashable {
    public var upload: Int64
    public var download: Int64
    public var total: Int64
    public var expire: Int64

    public init(upload: Int64 = 0, download: Int64 = 0, total: Int64 = 0, expire: Int64 = 0) {
        self.upload = upload
        self.download = download
        self.total = total
        self.expire = expire
    }

    public var usedRatio: Double {
        guard total > 0 else { return 0 }
        return min(max(Double(upload + download) / Double(total), 0), 1)
    }

    public static func parseHeader(_ header: String?) -> SubscriptionInfo? {
        guard let header, !header.isEmpty else { return nil }
        var upload: Int64 = 0
        var download: Int64 = 0
        var total: Int64 = 0
        var expire: Int64 = 0
        for part in header.split(separator: ";") {
            let kv = part.split(separator: "=", maxSplits: 1)
            guard kv.count == 2 else { continue }
            let key = kv[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let val = Int64(kv[1].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
            switch key {
            case "upload": upload = val
            case "download": download = val
            case "total": total = val
            case "expire": expire = val
            default: break
            }
        }
        return SubscriptionInfo(upload: upload, download: download, total: total, expire: expire)
    }
}

public struct ProfileItem: Codable, Identifiable, Hashable {
    public let id: String
    public var name: String
    public var url: String?
    public var fileName: String
    public var updatedAt: Date
    public var subscriptionInfo: SubscriptionInfo?
    public var autoUpdateHours: Int

    public init(
        id: String = UUID().uuidString,
        name: String,
        url: String? = nil,
        fileName: String,
        updatedAt: Date = Date(),
        subscriptionInfo: SubscriptionInfo? = nil,
        autoUpdateHours: Int = 24
    ) {
        self.id = id
        self.name = name
        self.url = url
        self.fileName = fileName
        self.updatedAt = updatedAt
        self.subscriptionInfo = subscriptionInfo
        self.autoUpdateHours = autoUpdateHours
    }
}

public struct ProxyChainConfig: Codable, Identifiable, Hashable {
    public let id: String
    public var name: String
    public var hops: [String]
    public var enabled: Bool

    public init(
        id: String = UUID().uuidString,
        name: String,
        hops: [String],
        enabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.hops = hops
        self.enabled = enabled
    }
}

public struct AppPreferences: Codable, Hashable {
    public var mixedPort: Int = 7890
    public var allowLan: Bool = false
    public var ipv6: Bool = false
    public var sniffing: Bool = true
    public var tcpConcurrent: Bool = true
    public var unifiedDelay: Bool = true
    public var logLevel: CoreLogLevel = .info
    public var outboundMode: OutboundMode = .rule
    public var tunEnabled: Bool = false
    public var tunStack: TunStack = .mixed
    public var tunDevice: String = "utun"
    public var systemProxyEnabled: Bool = false
    public var testURL: String = "https://www.gstatic.com/generate_204"
    public var appearance: AppAppearance = .system
    public var autoStartCore: Bool = true
    public var launchAtLogin: Bool = false
    public var bypassDomains: [String] = [
        "127.0.0.1", "localhost", "*.local", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16",
    ]

    public init() {}
}

// MARK: - Formatting & Region Classification

public enum TrafficFormatter {
    public static func bytes(_ value: Int64) -> String {
        let absVal = Double(max(value, 0))
        if absVal < 1024 { return "\(Int(absVal)) B" }
        let kb = absVal / 1024
        if kb < 1024 { return String(format: "%.1f KB", kb) }
        let mb = kb / 1024
        if mb < 1024 { return String(format: "%.2f MB", mb) }
        let gb = mb / 1024
        if gb < 1024 { return String(format: "%.2f GB", gb) }
        return String(format: "%.2f TB", gb / 1024)
    }

    public static func speed(_ bytesPerSec: Int64) -> String {
        "\(bytes(bytesPerSec))/s"
    }

    public static func duration(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}

public enum RegionClassifier {
    private static let patterns: [(region: String, substrings: [String], isoCodes: [String])] = [
        ("香港", ["香港", "hong kong", "hongkong", "🇭🇰"], ["hk"]),
        ("台湾", ["台湾", "台灣", "taiwan", "台北", "🇹🇼"], ["tw"]),
        ("日本", ["日本", "japan", "tokyo", "osaka", "东京", "大阪", "🇯🇵"], ["jp"]),
        ("新加坡", ["新加坡", "狮城", "singapore", "🇸🇬"], ["sg"]),
        ("澳大利亚", ["澳洲", "澳大利亚", "australia", "sydney", "🇦🇺"], ["au"]),
        ("美国", ["美国", "美國", "united states", "silicon", "los angeles", "san jose", "seattle", "🇺🇸"], ["us", "usa"]),
        ("韩国", ["韩国", "韓國", "korea", "seoul", "首尔", "🇰🇷"], ["kr"]),
        ("英国", ["英国", "英國", "britain", "london", "伦敦", "🇬🇧"], ["uk", "gb"]),
        ("德国", ["德国", "德國", "germany", "frankfurt", "法兰克福", "🇩🇪"], ["de"]),
        ("加拿大", ["加拿大", "canada", "toronto", "vancouver", "🇨🇦"], ["ca"]),
        ("荷兰", ["荷兰", "netherlands", "amsterdam", "🇳🇱"], ["nl"]),
        ("法国", ["法国", "france", "paris", "🇫🇷"], ["fr"]),
    ]

    public static func classify(_ name: String) -> String {
        let lower = name.lowercased()
        let tokens = asciiLetterTokens(in: lower)
        for entry in patterns {
            if entry.substrings.contains(where: { lower.contains($0) }) {
                return entry.region
            }
            if entry.isoCodes.contains(where: { tokens.contains($0) }) {
                return entry.region
            }
        }
        return "其他"
    }

    private static func asciiLetterTokens(in text: String) -> Set<String> {
        var tokens = Set<String>()
        var current = ""
        for scalar in text.unicodeScalars {
            if (scalar.value >= 97 && scalar.value <= 122) {
                current.unicodeScalars.append(scalar)
            } else if !current.isEmpty {
                tokens.insert(current)
                current.removeAll(keepingCapacity: true)
            }
        }
        if !current.isEmpty {
            tokens.insert(current)
        }
        return tokens
    }
}
