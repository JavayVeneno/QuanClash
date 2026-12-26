import Foundation

// MARK: - Core Wire Protocol Models (matches core/action.go, core/constant.go & core/appflow_rules.go)

enum CoreActionMethod: String, Codable {
    case initClash
    case getIsInit
    case forceGc
    case shutdown
    case validateConfig
    case updateConfig
    case setupConfig
    case getProxies
    case getDnsDiagnostic
    case changeProxy
    case getTraffic
    case getTotalTraffic
    case resetTraffic
    case asyncTestDelay
    case testNodeQuality
    case getConnections
    case closeConnections
    case closeConnection
    case resetConnections
    case getMemory
    case getVersion
    case startListener
    case stopListener
    case startLog
    case stopLog
    case updateGeoData
    case setAppFlowRules
    case getAppFlowRules
    case message
}

struct CoreInitParams: Codable {
    let homeDir: String
    let version: Int

    enum CodingKeys: String, CodingKey {
        case homeDir = "home-dir"
        case version
    }
}

struct CoreSetupParams: Codable {
    let selectedMap: [String: String]
    let testURL: String

    enum CodingKeys: String, CodingKey {
        case selectedMap = "selected-map"
        case testURL = "test-url"
    }
}

/// Note: `core/common.go:updateConfig` unconditionally dereferences every pointer field inside
/// `tunSchema` when `params.Tun != nil`, so all fields here MUST be non-optional and non-nil.
struct CoreTunSchema: Codable {
    let enable: Bool
    let device: String
    let stack: String
    let dnsHijack: [String]
    let autoRoute: Bool
    let routeAddress: [String]

    enum CodingKeys: String, CodingKey {
        case enable
        case device
        case stack
        case dnsHijack = "dns-hijack"
        case autoRoute = "auto-route"
        case routeAddress = "route-address"
    }
}

struct CoreUpdateParams: Codable {
    var tun: CoreTunSchema?
    var allowLan: Bool?
    var mixedPort: Int?
    var mode: String?
    var unifiedDelay: Bool?

    enum CodingKeys: String, CodingKey {
        case tun
        case allowLan = "allow-lan"
        case mixedPort = "mixed-port"
        case mode
        case unifiedDelay = "unified-delay"
    }
}

struct CoreChangeProxyParams: Codable {
    let groupName: String
    let proxyName: String

    enum CodingKeys: String, CodingKey {
        case groupName = "group-name"
        case proxyName = "proxy-name"
    }
}

struct CoreTestDelayParams: Codable {
    let proxyName: String
    let testUrl: String
    let timeout: Int64

    enum CodingKeys: String, CodingKey {
        case proxyName = "proxy-name"
        case testUrl = "test-url"
        case timeout
    }
}

struct CoreTrafficReading: Codable {
    let up: Int64
    let down: Int64
}

// MARK: - Connections Snapshot (matches mihomo statistic.Snapshot & TrackerInfo)

struct CoreConnectionsSnapshot: Codable {
    let uploadTotal: Int64?
    let downloadTotal: Int64?
    let connections: [CoreConnectionRecord]?
}

struct CoreConnectionRecord: Codable {
    let id: String
    let metadata: CoreConnectionMetadata?
    let upload: Int64?
    let download: Int64?
    let chains: [String]?
    let rule: String?
    let rulePayload: String?
}

struct CoreConnectionMetadata: Codable {
    let network: String?
    let type: String?
    let sourceIP: String?
    let destinationIP: String?
    let destinationPort: String?
    let host: String?
    let process: String?
    let processPath: String?
    let remoteDestination: String?
    let sniffHost: String?
}

// MARK: - AppFlow Rules (matches core/appflow_rules.go)

struct CoreAppFlowRuleSpec: Codable {
    let sessionId: String
    let appName: String
    let bundlePath: String
    let executablePath: String
    let targetProxy: String
    let includeChildren: Bool
    let enabled: Bool
}

struct CoreSetAppFlowRulesRequest: Codable {
    let rules: [CoreAppFlowRuleSpec]
}

struct CoreAppFlowRuleStatus: Codable {
    let sessionId: String
    let appName: String?
    let bundlePath: String?
    let executablePath: String
    let targetProxy: String
    let includeChildren: Bool
    let enabled: Bool
    let active: Bool
    let invalidReason: String?
    let matchedTcpCount: Int64
    let matchedUdpCount: Int64
    let lastMatchedUnixMs: Int64
    let lastMatchedProcess: String?
}

struct CoreAppFlowRulesSnapshot: Codable {
    let coreActive: Bool
    let configEpoch: UInt64
    let rules: [CoreAppFlowRuleStatus]?
}

// MARK: - Delay & Push Events

struct CoreDelayEvent: Codable {
    let url: String?
    let name: String
    let value: Int32
}

struct CoreNodeQualityRequest: Codable {
    let proxyName: String
    let providers: [String]

    enum CodingKeys: String, CodingKey {
        case proxyName = "proxy-name"
        case providers
    }
}

struct CoreNodeQualityProbe: Codable {
    let provider: String?
    let status: String?
    let reason: String?
    let egressIp: String?
    let colo: String?
    let country: String?
    let ttfbMs: Int64?
    let riskScore: Int?
    let isResidential: Bool?
}

struct CoreNodeQualityResult: Codable {
    let schemaVersion: Int?
    let source: String?
    let proxyName: String?
    let sampledAt: String?
    let network: CoreNodeQualityProbe?
    let quality: CoreNodeQualityProbe?
}

struct CorePushEvent: Sendable {
    let type: String
    let rawJSON: String
}

enum CoreIPCError: LocalizedError {
    case binaryNotFound
    case socketCreationFailed(Int32)
    case socketBindFailed(Int32)
    case notConnected
    case timeout(String)
    case coreReturnedError(String)
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .binaryNotFound:
            return "未检测到 QuanClashCore 二进制，当前以本地预览引擎运行"
        case .socketCreationFailed(let code):
            return "Unix Socket 创建失败 (errno=\(code))"
        case .socketBindFailed(let code):
            return "Unix Socket 绑定失败 (errno=\(code))"
        case .notConnected:
            return "Mihomo 内核未连接"
        case .timeout(let method):
            return "内核调用超时：\(method)"
        case .coreReturnedError(let msg):
            return "内核返回错误：\(msg)"
        case .encodingFailed:
            return "IPC 协议编码失败"
        }
    }
}
