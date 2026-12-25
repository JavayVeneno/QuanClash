import Foundation

struct ParsedClashConfig {
    let nodes: [ProxyNodeItem]
    let groups: [ProxyGroupItem]
}

/// Pure-Swift Clash / Mihomo YAML parser that handles both block mappings and inline `{ ... }`
/// syntax for `proxies:` and `proxy-groups:`, plus `Subscription-Userinfo` header decoding.
enum ClashConfigParser {
    static func parse(yaml: String) -> ParsedClashConfig {
        let lines = yaml.components(separatedBy: .newlines)
        var rawProxies: [[String: String]] = []
        var rawGroups: [(fields: [String: String], proxies: [String])] = []

        enum Section { case none, proxies, proxyGroups }
        var section: Section = .none

        var currentProxy: [String: String]? = nil
        var currentGroupFields: [String: String]? = nil
        var currentGroupProxies: [String] = []
        var inGroupProxiesList = false
        var groupProxiesIndent = 0

        func flushProxy() {
            if let p = currentProxy, let name = p["name"], !name.isEmpty {
                rawProxies.append(p)
            }
            currentProxy = nil
        }

        func flushGroup() {
            if let g = currentGroupFields, let name = g["name"], !name.isEmpty {
                rawGroups.append((g, currentGroupProxies))
            }
            currentGroupFields = nil
            currentGroupProxies = []
            inGroupProxiesList = false
        }

        for rawLine in lines {
            let line = stripInlineComment(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }

            let indent = leadingSpaces(line)

            // Top-level YAML section detection
            if indent == 0 && !trimmed.hasPrefix("-") {
                flushProxy()
                flushGroup()
                if trimmed.hasPrefix("proxies:") {
                    section = .proxies
                } else if trimmed.hasPrefix("proxy-groups:") {
                    section = .proxyGroups
                } else {
                    section = .none
                }
                continue
            }

            switch section {
            case .none:
                continue

            case .proxies:
                if trimmed.hasPrefix("- ") {
                    flushProxy()
                    let rest = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                    if rest.hasPrefix("{") && rest.hasSuffix("}") {
                        let parsed = parseInlineMapping(rest)
                        if let name = parsed["name"], !name.isEmpty {
                            rawProxies.append(parsed)
                        }
                    } else if let (k, v) = parseKeyValue(rest) {
                        currentProxy = [k: v]
                    } else {
                        currentProxy = [:]
                    }
                } else if currentProxy != nil, let (k, v) = parseKeyValue(trimmed) {
                    currentProxy?[k] = v
                }

            case .proxyGroups:
                if inGroupProxiesList && indent >= groupProxiesIndent && trimmed.hasPrefix("- ") {
                    let item = unquote(String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces))
                    if !item.isEmpty {
                        currentGroupProxies.append(item)
                    }
                    continue
                } else if inGroupProxiesList && indent < groupProxiesIndent {
                    inGroupProxiesList = false
                }

                if trimmed.hasPrefix("- ") && indent <= 2 {
                    flushGroup()
                    let rest = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                    if rest.hasPrefix("{") && rest.hasSuffix("}") {
                        let parsed = parseInlineGroup(rest)
                        if let name = parsed.fields["name"], !name.isEmpty {
                            rawGroups.append(parsed)
                        }
                    } else if let (k, v) = parseKeyValue(rest) {
                        currentGroupFields = [k: v]
                        currentGroupProxies = []
                        inGroupProxiesList = false
                    } else {
                        currentGroupFields = [:]
                        currentGroupProxies = []
                    }
                } else if currentGroupFields != nil {
                    if let (k, v) = parseKeyValue(trimmed) {
                        if k == "proxies" {
                            if v.hasPrefix("[") && v.hasSuffix("]") {
                                currentGroupProxies.append(contentsOf: parseInlineList(v))
                                inGroupProxiesList = false
                            } else {
                                inGroupProxiesList = true
                                groupProxiesIndent = indent + 1
                            }
                        } else {
                            inGroupProxiesList = false
                            currentGroupFields?[k] = v
                        }
                    }
                }
            }
        }

        flushProxy()
        flushGroup()

        // Build typed ProxyNodeItem list
        var nodes: [ProxyNodeItem] = []
        var seenNames = Set<String>()
        for map in rawProxies {
            guard let name = map["name"], !name.isEmpty, !seenNames.contains(name) else { continue }
            seenNames.insert(name)
            let proto = map["type"] ?? "Proxy"
            let server = map["server"]
            let port = map["port"].flatMap(Int.init)
            let udpVal = (map["udp"] ?? "true").lowercased()
            let supportsUdp = udpVal != "false" && udpVal != "0"
            let dialer = map["dialer-proxy"]
            let region = ProxyRegionMatcher.match(name: name)

            nodes.append(ProxyNodeItem(
                name: name,
                protocolName: proto,
                server: server,
                port: port,
                supportsUdp: supportsUdp,
                existingDialer: (dialer?.isEmpty == false) ? dialer : nil,
                regionId: region?.id ?? "other",
                regionLabel: region?.label ?? "其他地区",
                regionFlag: region?.flag,
                isProvider: false,
                isChain: false
            ))
        }

        // Build typed ProxyGroupItem list
        var groups: [ProxyGroupItem] = []
        var seenGroups = Set<String>()
        for entry in rawGroups {
            guard let name = entry.fields["name"], !name.isEmpty, !seenGroups.contains(name) else { continue }
            seenGroups.insert(name)
            let gType = ProxyGroupType(yamlOrCoreType: entry.fields["type"] ?? "select")
            groups.append(ProxyGroupItem(
                name: name,
                type: gType,
                memberNames: entry.proxies,
                now: entry.proxies.first,
                testUrl: entry.fields["url"]
            ))
        }

        // If YAML had proxies but no proxy-groups, synthesize a standard GLOBAL selector group
        if groups.isEmpty && !nodes.isEmpty {
            let names = nodes.map(\.name)
            groups.append(ProxyGroupItem(
                name: "GLOBAL",
                type: .selector,
                memberNames: names,
                now: names.first,
                testUrl: "https://www.gstatic.com/generate_204"
            ))
        }

        return ParsedClashConfig(nodes: nodes, groups: groups)
    }

    /// Parses standard Clash `Subscription-Userinfo: upload=123; download=456; total=789; expire=1799999999` header.
    static func parseSubscriptionUserInfo(_ header: String?) -> ProfileSubscriptionInfo? {
        guard let header, !header.isEmpty else { return nil }
        var info = ProfileSubscriptionInfo()
        var foundAny = false
        for part in header.split(separator: ";") {
            let kv = part.split(separator: "=", maxSplits: 1)
            guard kv.count == 2 else { continue }
            let key = kv[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let rawVal = kv[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard let num = Double(rawVal), num >= 0 else { continue }
            let val = Int64(num)
            switch key {
            case "upload": info.uploadBytes = val; foundAny = true
            case "download": info.downloadBytes = val; foundAny = true
            case "total": info.totalBytes = val; foundAny = true
            case "expire": info.expireTimestamp = val; foundAny = true
            default: break
            }
        }
        return foundAny ? info : nil
    }

    // MARK: - Low-Level YAML Line Helpers

    private static func leadingSpaces(_ line: String) -> Int {
        var count = 0
        for ch in line {
            if ch == " " { count += 1 }
            else if ch == "\t" { count += 2 }
            else { break }
        }
        return count
    }

    private static func stripInlineComment(_ line: String) -> String {
        var inSingle = false
        var inDouble = false
        var prev: Character = " "
        var out = ""
        for ch in line {
            if ch == "'" && !inDouble { inSingle.toggle() }
            else if ch == "\"" && !inSingle && prev != "\\" { inDouble.toggle() }
            else if ch == "#" && !inSingle && !inDouble && prev == " " {
                break
            }
            out.append(ch)
            prev = ch
        }
        return out
    }

    private static func parseKeyValue(_ text: String) -> (String, String)? {
        guard let colonIdx = text.firstIndex(of: ":") else { return nil }
        let key = unquote(String(text[..<colonIdx]).trimmingCharacters(in: .whitespaces))
        let val = unquote(String(text[text.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces))
        guard !key.isEmpty else { return nil }
        return (key, val)
    }

    private static func unquote(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.count >= 2 && ((t.hasPrefix("\"") && t.hasSuffix("\"")) || (t.hasPrefix("'") && t.hasSuffix("'"))) {
            return String(t.dropFirst().dropLast())
                .replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\\\", with: "\\")
        }
        return t
    }

    private static func splitTopLevel(_ inner: String, separator: Character = ",") -> [String] {
        var items: [String] = []
        var cur = ""
        var inSingle = false
        var inDouble = false
        var depthBracket = 0
        var depthBrace = 0
        var prev: Character = " "

        for ch in inner {
            if ch == "'" && !inDouble { inSingle.toggle() }
            else if ch == "\"" && !inSingle && prev != "\\" { inDouble.toggle() }
            else if !inSingle && !inDouble {
                if ch == "[" { depthBracket += 1 }
                else if ch == "]" { depthBracket = max(0, depthBracket - 1) }
                else if ch == "{" { depthBrace += 1 }
                else if ch == "}" { depthBrace = max(0, depthBrace - 1) }
                else if ch == separator && depthBracket == 0 && depthBrace == 0 {
                    items.append(cur)
                    cur = ""
                    prev = ch
                    continue
                }
            }
            cur.append(ch)
            prev = ch
        }
        if !cur.trimmingCharacters(in: .whitespaces).isEmpty {
            items.append(cur)
        }
        return items
    }

    private static func parseInlineMapping(_ braced: String) -> [String: String] {
        let inner = String(braced.dropFirst().dropLast())
        var result: [String: String] = [:]
        for piece in splitTopLevel(inner) {
            if let (k, v) = parseKeyValue(piece.trimmingCharacters(in: .whitespaces)) {
                result[k] = v
            }
        }
        return result
    }

    private static func parseInlineGroup(_ braced: String) -> (fields: [String: String], proxies: [String]) {
        let inner = String(braced.dropFirst().dropLast())
        var fields: [String: String] = [:]
        var proxies: [String] = []
        for piece in splitTopLevel(inner) {
            let trimmed = piece.trimmingCharacters(in: .whitespaces)
            guard let colonIdx = trimmed.firstIndex(of: ":") else { continue }
            let key = unquote(String(trimmed[..<colonIdx]).trimmingCharacters(in: .whitespaces))
            let rawVal = String(trimmed[trimmed.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
            if key == "proxies" && rawVal.hasPrefix("[") && rawVal.hasSuffix("]") {
                proxies = parseInlineList(rawVal)
            } else {
                fields[key] = unquote(rawVal)
            }
        }
        return (fields, proxies)
    }

    private static func parseInlineList(_ bracketed: String) -> [String] {
        let inner = String(bracketed.dropFirst().dropLast())
        return splitTopLevel(inner)
            .map { unquote($0.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.isEmpty }
    }
}

// MARK: - Local Profile & Chain Persistence Store

struct SavedAppFlowRule: Codable, Hashable {
    var bundlePath: String
    var targetEgress: String
    var isEnabled: Bool
}

struct PersistedStoreSnapshot: Codable {
    var profiles: [ProfileSubscription] = []
    var activeProfileId: UUID? = nil
    var chains: [ProxyChainModel] = []
    var appFlowRules: [SavedAppFlowRule] = []

    enum CodingKeys: String, CodingKey {
        case profiles
        case activeProfileId
        case chains
        case appFlowRules
    }

    init(
        profiles: [ProfileSubscription] = [],
        activeProfileId: UUID? = nil,
        chains: [ProxyChainModel] = [],
        appFlowRules: [SavedAppFlowRule] = []
    ) {
        self.profiles = profiles
        self.activeProfileId = activeProfileId
        self.chains = chains
        self.appFlowRules = appFlowRules
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.profiles = try c.decodeIfPresent([ProfileSubscription].self, forKey: .profiles) ?? []
        self.activeProfileId = try c.decodeIfPresent(UUID.self, forKey: .activeProfileId)
        self.chains = try c.decodeIfPresent([ProxyChainModel].self, forKey: .chains) ?? []
        self.appFlowRules = try c.decodeIfPresent([SavedAppFlowRule].self, forKey: .appFlowRules) ?? []
    }
}

final class ProfileStorage {
    static let shared = ProfileStorage()

    let baseDirectory: URL
    let profilesDirectory: URL
    private let metadataURL: URL

    init(customBaseDirectory: URL? = nil) {
        if let customBaseDirectory {
            self.baseDirectory = customBaseDirectory
        } else if let envDir = ProcessInfo.processInfo.environment["QUANCLASH_DATA_DIR"], !envDir.isEmpty {
            self.baseDirectory = URL(fileURLWithPath: envDir, isDirectory: true)
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("QuanClash", isDirectory: true)
        }
        self.profilesDirectory = baseDirectory.appendingPathComponent("profiles", isDirectory: true)
        self.metadataURL = baseDirectory.appendingPathComponent("store.json")
        try? FileManager.default.createDirectory(at: profilesDirectory, withIntermediateDirectories: true)
    }

    func loadSnapshot() -> PersistedStoreSnapshot {
        guard let data = try? Data(contentsOf: metadataURL) else {
            return PersistedStoreSnapshot()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(PersistedStoreSnapshot.self, from: data)) ?? PersistedStoreSnapshot()
    }

    func saveSnapshot(_ snapshot: PersistedStoreSnapshot) {
        try? FileManager.default.createDirectory(at: profilesDirectory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(snapshot) {
            try? data.write(to: metadataURL, options: .atomic)
        }
    }

    func yamlURL(for profile: ProfileSubscription) -> URL {
        profilesDirectory.appendingPathComponent(profile.localFileName)
    }

    func saveYAML(_ content: String, for profile: ProfileSubscription) throws {
        try FileManager.default.createDirectory(at: profilesDirectory, withIntermediateDirectories: true)
        try content.write(to: yamlURL(for: profile), atomically: true, encoding: .utf8)
    }

    func readYAML(for profile: ProfileSubscription) -> String? {
        try? String(contentsOf: yamlURL(for: profile), encoding: .utf8)
    }

    func deleteYAML(for profile: ProfileSubscription) {
        try? FileManager.default.removeItem(at: yamlURL(for: profile))
    }

    func writeActiveCoreConfig(_ yamlContent: String) {
        let target = baseDirectory.appendingPathComponent("config.yaml")
        try? yamlContent.write(to: target, atomically: true, encoding: .utf8)
    }
}
