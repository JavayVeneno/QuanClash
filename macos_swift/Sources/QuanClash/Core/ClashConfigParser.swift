import Foundation

struct ParsedClashConfig {
    let nodes: [ProxyNodeItem]
    let groups: [ProxyGroupItem]
    let matchRuleTarget: String?
    let rawRules: [String]

    init(
        nodes: [ProxyNodeItem],
        groups: [ProxyGroupItem],
        matchRuleTarget: String? = nil,
        rawRules: [String] = []
    ) {
        self.nodes = nodes
        self.groups = groups
        self.matchRuleTarget = matchRuleTarget
        self.rawRules = rawRules
    }
}

/// Pure-Swift Clash / Mihomo YAML parser that handles both block mappings and inline `{ ... }`
/// syntax for `proxies:` and `proxy-groups:`, plus `Subscription-Userinfo` header decoding.
enum ClashConfigParser {
    static func parse(yaml: String) -> ParsedClashConfig {
        let cleaned = yaml
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = cleaned.components(separatedBy: "\n")
        var rawProxies: [[String: String]] = []
        var rawGroups: [(fields: [String: String], proxies: [String])] = []
        var matchRuleTarget: String? = nil
        var rawRules: [String] = []

        enum Section { case none, proxies, proxyGroups, rules }
        var section: Section = .none

        var currentProxy: [String: String]? = nil
        var proxyItemIndent: Int? = nil
        var proxyFieldIndent: Int? = nil

        var currentGroupFields: [String: String]? = nil
        var currentGroupProxies: [String] = []
        var groupItemIndent: Int? = nil
        var inGroupProxiesList = false
        var groupProxiesKeyIndent = 0

        func flushProxy() {
            if let p = currentProxy, let name = p["name"], !name.isEmpty {
                rawProxies.append(p)
            }
            currentProxy = nil
            proxyFieldIndent = nil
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
                proxyItemIndent = nil
                groupItemIndent = nil
                if trimmed.hasPrefix("proxies:") {
                    section = .proxies
                } else if trimmed.hasPrefix("proxy-groups:") {
                    section = .proxyGroups
                } else if trimmed.hasPrefix("rules:") {
                    section = .rules
                } else {
                    section = .none
                }
                continue
            }

            switch section {
            case .none:
                continue

            case .rules:
                if trimmed.hasPrefix("- ") {
                    let ruleStr = unquote(String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces))
                    if !ruleStr.isEmpty {
                        rawRules.append(ruleStr)
                    }
                    let parts = ruleStr.split(separator: ",", omittingEmptySubsequences: false)
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                    if parts.count >= 2 && parts[0].uppercased() == "MATCH" && !parts[1].isEmpty {
                        matchRuleTarget = parts[1]
                    }
                }
                continue

            case .proxies:
                let isDashItem = trimmed == "-" || trimmed.hasPrefix("- ")
                if isDashItem && (proxyItemIndent == nil || indent <= proxyItemIndent!) {
                    flushProxy()
                    proxyItemIndent = indent
                    let rest = trimmed == "-"
                        ? ""
                        : String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                    if rest.hasPrefix("{") && rest.hasSuffix("}") {
                        let parsed = parseInlineMapping(rest)
                        if let name = parsed["name"], !name.isEmpty {
                            rawProxies.append(parsed)
                        }
                    } else if let (k, v) = parseKeyValue(rest) {
                        currentProxy = [k: v]
                        proxyFieldIndent = indent + 2
                    } else {
                        currentProxy = [:]
                        proxyFieldIndent = nil
                    }
                } else if currentProxy != nil, !isDashItem, let (k, v) = parseKeyValue(trimmed) {
                    if proxyFieldIndent == nil {
                        proxyFieldIndent = indent
                    }
                    // Only capture direct proxy fields (skip nested maps like ws-opts/headers/reality-opts)
                    if let expected = proxyFieldIndent, indent <= expected {
                        currentProxy?[k] = v
                    }
                }

            case .proxyGroups:
                let isDashItem = trimmed == "-" || trimmed.hasPrefix("- ")
                if inGroupProxiesList {
                    if isDashItem && indent >= groupProxiesKeyIndent {
                        let item = trimmed == "-"
                            ? ""
                            : unquote(String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces))
                        if !item.isEmpty {
                            currentGroupProxies.append(item)
                        }
                        continue
                    } else if !isDashItem && indent <= groupProxiesKeyIndent {
                        inGroupProxiesList = false
                    } else if isDashItem && indent < groupProxiesKeyIndent {
                        inGroupProxiesList = false
                    } else {
                        continue
                    }
                }

                if isDashItem && (groupItemIndent == nil || indent <= groupItemIndent!) {
                    flushGroup()
                    groupItemIndent = indent
                    let rest = trimmed == "-"
                        ? ""
                        : String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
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
                        if k == "proxies" || k == "use" {
                            if v.hasPrefix("[") && v.hasSuffix("]") {
                                currentGroupProxies.append(contentsOf: parseInlineList(v))
                                inGroupProxiesList = false
                            } else {
                                inGroupProxiesList = true
                                groupProxiesKeyIndent = indent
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

        return ParsedClashConfig(
            nodes: nodes,
            groups: groups,
            matchRuleTarget: matchRuleTarget,
            rawRules: rawRules
        )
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

    // MARK: - Subscription Normalization (Clash YAML / Base64 YAML / URI List)

    /// Returns true if the text is a structurally valid Clash/Mihomo YAML config
    /// (including `proxy-providers`-only configs that pull nodes remotely inside mihomo).
    static func hasClashStructure(yaml: String) -> Bool {
        let cleaned = yaml.replacingOccurrences(of: "\u{FEFF}", with: "")
        let parsed = parse(yaml: cleaned)
        if !parsed.nodes.isEmpty || !parsed.groups.isEmpty {
            return true
        }
        var hasProviders = false
        var hasRules = false
        var hasGeneral = false
        for rawLine in cleaned.components(separatedBy: .newlines) {
            if rawLine.hasPrefix(" ") || rawLine.hasPrefix("\t") { continue }
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("proxy-providers:") || trimmed.hasPrefix("proxies:") || trimmed.hasPrefix("proxy-groups:") {
                hasProviders = true
            } else if trimmed.hasPrefix("rules:") || trimmed.hasPrefix("rule-providers:") {
                hasRules = true
            } else if trimmed.hasPrefix("mixed-port:") || trimmed.hasPrefix("port:") || trimmed.hasPrefix("dns:") || trimmed.hasPrefix("mode:") {
                hasGeneral = true
            }
        }
        return hasProviders || (hasRules && hasGeneral)
    }

    /// Normalizes a raw subscription response into valid Clash/Mihomo YAML:
    /// 1. Direct Clash/Mihomo YAML (including `proxy-providers`-only configs)
    /// 2. Base64-encoded Clash/Mihomo YAML
    /// 3. Plain or Base64-encoded proxy URI lists (`ss://`, `vmess://`, `vless://`, `trojan://`, `hysteria2://`, `hy2://`, `tuic://`)
    static func normalizeSubscriptionPayload(_ raw: String) -> String? {
        let cleaned = raw
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }

        let lowerHead = String(cleaned.prefix(256)).lowercased()
        if lowerHead.contains("<!doctype html") || lowerHead.contains("<html") {
            return nil
        }

        if hasClashStructure(yaml: cleaned) {
            return cleaned
        }

        if let yamlFromPlainURIs = convertURIListToClashYAML(cleaned) {
            return yamlFromPlainURIs
        }

        if let decoded = decodeFlexibleBase64(cleaned) {
            let decodedCleaned = decoded
                .replacingOccurrences(of: "\u{FEFF}", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if hasClashStructure(yaml: decodedCleaned) {
                return decodedCleaned
            }
            if let yamlFromBase64URIs = convertURIListToClashYAML(decodedCleaned) {
                return yamlFromBase64URIs
            }
        }

        return nil
    }

    private static func decodeFlexibleBase64(_ input: String) -> String? {
        var compact = input
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        guard compact.count >= 16 else { return nil }
        let rem = compact.count % 4
        if rem > 0 {
            compact.append(String(repeating: "=", count: 4 - rem))
        }
        guard let data = Data(base64Encoded: compact, options: [.ignoreUnknownCharacters]),
              !data.isEmpty,
              let decoded = String(data: data, encoding: .utf8) else {
            return nil
        }
        return decoded
    }

    private static func convertURIListToClashYAML(_ text: String) -> String? {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var proxyLines: [String] = []
        var names: [String] = []
        var usedNames = Set<String>()

        func uniqueName(_ base: String) -> String {
            let clean = base.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Node" : base.trimmingCharacters(in: .whitespacesAndNewlines)
            if !usedNames.contains(clean) {
                usedNames.insert(clean)
                return clean
            }
            var idx = 2
            while usedNames.contains("\(clean) \(idx)") { idx += 1 }
            let final = "\(clean) \(idx)"
            usedNames.insert(final)
            return final
        }

        for line in lines {
            if let entry = parseProxyURI(line, uniqueName: uniqueName) {
                proxyLines.append(entry.yamlLine)
                names.append(entry.name)
            }
        }
        guard !proxyLines.isEmpty else { return nil }

        let groupEntries = names.map { "      - \(yamlQuote($0))" }.joined(separator: "\n")
        return """
        mixed-port: 7890
        allow-lan: false
        mode: rule
        log-level: info
        proxies:
        \(proxyLines.joined(separator: "\n"))
        proxy-groups:
          - name: 节点选择
            type: select
            proxies:
              - 自动选择
        \(groupEntries)
              - DIRECT
          - name: 自动选择
            type: url-test
            url: https://www.gstatic.com/generate_204
            interval: 300
            proxies:
        \(groupEntries)
        rules:
          - MATCH,节点选择
        """
    }

    private static func parseProxyURI(
        _ uri: String,
        uniqueName: (String) -> String
    ) -> (name: String, yamlLine: String)? {
        let lower = uri.lowercased()
        if lower.hasPrefix("vmess://") {
            let b64 = String(uri.dropFirst("vmess://".count))
            guard let jsonStr = decodeFlexibleBase64(b64),
                  let data = jsonStr.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let server = obj["add"] as? String, !server.isEmpty,
                  let uuid = obj["id"] as? String, !uuid.isEmpty else {
                return nil
            }
            let port: Int = (obj["port"] as? Int) ?? Int("\(obj["port"] ?? "443")") ?? 443
            let aid: Int = (obj["aid"] as? Int) ?? Int("\(obj["aid"] ?? "0")") ?? 0
            let rawName = (obj["ps"] as? String) ?? "\(server):\(port)"
            let name = uniqueName(rawName)
            let tls = ((obj["tls"] as? String)?.lowercased() == "tls")
            let net = (obj["net"] as? String)?.lowercased() ?? "tcp"
            let host = (obj["host"] as? String) ?? ""
            let path = (obj["path"] as? String) ?? "/"
            let sni = (obj["sni"] as? String) ?? host
            var fields = [
                "name: \(yamlQuote(name))",
                "type: vmess",
                "server: \(yamlQuote(server))",
                "port: \(port)",
                "uuid: \(yamlQuote(uuid))",
                "alterId: \(aid)",
                "cipher: auto",
                "udp: true",
            ]
            if tls {
                fields.append("tls: true")
                if !sni.isEmpty { fields.append("servername: \(yamlQuote(sni))") }
            }
            if net == "ws" {
                fields.append("network: ws")
                var ws = "path: \(yamlQuote(path.isEmpty ? "/" : path))"
                if !host.isEmpty { ws += ", headers: {Host: \(yamlQuote(host))}" }
                fields.append("ws-opts: {\(ws)}")
            }
            return (name, "  - {\(fields.joined(separator: ", "))}")
        }

        if lower.hasPrefix("ss://") {
            let withoutScheme = String(uri.dropFirst("ss://".count))
            let fragParts = withoutScheme.split(separator: "#", maxSplits: 1).map(String.init)
            let body = fragParts[0]
            let remark = fragParts.count > 1 ? (fragParts[1].removingPercentEncoding ?? fragParts[1]) : ""

            var method = ""
            var password = ""
            var hostPort = ""

            if let atRange = body.range(of: "@", options: .backwards) {
                let userPart = String(body[..<atRange.lowerBound])
                hostPort = String(body[atRange.upperBound...]).split(separator: "?").first.map(String.init) ?? ""
                let decodedUser = decodeFlexibleBase64(userPart) ?? (userPart.removingPercentEncoding ?? userPart)
                let mp = decodedUser.split(separator: ":", maxSplits: 1).map(String.init)
                if mp.count == 2 {
                    method = mp[0]
                    password = mp[1]
                }
            } else if let decodedAll = decodeFlexibleBase64(body.split(separator: "?").first.map(String.init) ?? body),
                      let atRange = decodedAll.range(of: "@", options: .backwards) {
                let userPart = String(decodedAll[..<atRange.lowerBound])
                hostPort = String(decodedAll[atRange.upperBound...])
                let mp = userPart.split(separator: ":", maxSplits: 1).map(String.init)
                if mp.count == 2 {
                    method = mp[0]
                    password = mp[1]
                }
            }
            let hp = splitHostPort(hostPort)
            guard !method.isEmpty, !hp.host.isEmpty, hp.port > 0 else { return nil }
            let name = uniqueName(remark.isEmpty ? "\(hp.host):\(hp.port)" : remark)
            let fields = [
                "name: \(yamlQuote(name))",
                "type: ss",
                "server: \(yamlQuote(hp.host))",
                "port: \(hp.port)",
                "cipher: \(yamlQuote(method))",
                "password: \(yamlQuote(password))",
                "udp: true",
            ]
            return (name, "  - {\(fields.joined(separator: ", "))}")
        }

        if lower.hasPrefix("trojan://") || lower.hasPrefix("vless://") || lower.hasPrefix("hysteria2://") || lower.hasPrefix("hy2://") {
            guard let comps = URLComponents(string: uri),
                  let host = comps.host, !host.isEmpty,
                  let user = comps.user, !user.isEmpty else {
                return nil
            }
            let port = comps.port ?? 443
            let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
            let name = uniqueName(remark)
            let q = Dictionary(
                (comps.queryItems ?? []).map { ($0.name.lowercased(), $0.value ?? "") },
                uniquingKeysWith: { first, _ in first }
            )
            let sni = q["sni"] ?? q["peer"] ?? ""
            let skipVerify = q["allowinsecure"] == "1" || q["insecure"] == "1" || q["skip-cert-verify"] == "true"

            if lower.hasPrefix("trojan://") {
                var fields = [
                    "name: \(yamlQuote(name))",
                    "type: trojan",
                    "server: \(yamlQuote(host))",
                    "port: \(port)",
                    "password: \(yamlQuote(user))",
                    "udp: true",
                ]
                if !sni.isEmpty { fields.append("sni: \(yamlQuote(sni))") }
                if skipVerify { fields.append("skip-cert-verify: true") }
                return (name, "  - {\(fields.joined(separator: ", "))}")
            }

            if lower.hasPrefix("hysteria2://") || lower.hasPrefix("hy2://") {
                var fields = [
                    "name: \(yamlQuote(name))",
                    "type: hysteria2",
                    "server: \(yamlQuote(host))",
                    "port: \(port)",
                    "password: \(yamlQuote(user))",
                    "udp: true",
                ]
                if !sni.isEmpty { fields.append("sni: \(yamlQuote(sni))") }
                if skipVerify { fields.append("skip-cert-verify: true") }
                return (name, "  - {\(fields.joined(separator: ", "))}")
            }

            // VLESS
            var fields = [
                "name: \(yamlQuote(name))",
                "type: vless",
                "server: \(yamlQuote(host))",
                "port: \(port)",
                "uuid: \(yamlQuote(user))",
                "udp: true",
            ]
            let security = (q["security"] ?? "").lowercased()
            if security == "tls" || security == "reality" {
                fields.append("tls: true")
            }
            if !sni.isEmpty { fields.append("servername: \(yamlQuote(sni))") }
            if let flow = q["flow"], !flow.isEmpty { fields.append("flow: \(yamlQuote(flow))") }
            if let fp = q["fp"], !fp.isEmpty { fields.append("client-fingerprint: \(yamlQuote(fp))") }
            if security == "reality", let pbk = q["pbk"], !pbk.isEmpty {
                var ro = "public-key: \(yamlQuote(pbk))"
                if let sid = q["sid"], !sid.isEmpty { ro += ", short-id: \(yamlQuote(sid))" }
                fields.append("reality-opts: {\(ro)}")
            }
            if (q["type"] ?? "").lowercased() == "ws" {
                fields.append("network: ws")
                var ws = "path: \(yamlQuote(q["path"] ?? "/"))"
                if let wsHost = q["host"], !wsHost.isEmpty { ws += ", headers: {Host: \(yamlQuote(wsHost))}" }
                fields.append("ws-opts: {\(ws)}")
            }
            return (name, "  - {\(fields.joined(separator: ", "))}")
        }

        return nil
    }

    private static func splitHostPort(_ hostPort: String) -> (host: String, port: Int) {
        let trimmed = hostPort.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        if trimmed.hasPrefix("["), let close = trimmed.firstIndex(of: "]") {
            let host = String(trimmed[trimmed.index(after: trimmed.startIndex)..<close])
            let rest = String(trimmed[trimmed.index(after: close)...])
            let port = rest.hasPrefix(":") ? (Int(rest.dropFirst()) ?? 0) : 0
            return (host, port)
        }
        guard let colon = trimmed.lastIndex(of: ":") else { return ("", 0) }
        let host = String(trimmed[..<colon])
        let port = Int(trimmed[trimmed.index(after: colon)...]) ?? 0
        return (host, port)
    }

    private static func yamlQuote(_ s: String) -> String {
        let escaped = s
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: " ")
        return "\"\(escaped)\""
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

    /// Copies bundled GeoIP / GeoSite / ASN databases from the app bundle (or repo `assets/data/`)
    /// into `baseDirectory` (`mihomo` homeDir), and repairs any truncated/corrupt files left by
    /// failed downloads (such as lowercase `geoip.metadb` on case-insensitive macOS APFS) so
    /// Mihomo never stalls on a 90s GitHub download during `setupConfig`.
    @discardableResult
    func installBundledGeoFilesIfNeeded(extraSearchDirs: [URL] = []) -> [String] {
        let fm = FileManager.default
        try? fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)

        struct GeoSpec {
            let bundleName: String
            let aliases: [String]
            let isMMDB: Bool
            let minBytes: Int64
        }

        let specs: [GeoSpec] = [
            GeoSpec(
                bundleName: "GEOIP.metadb",
                aliases: ["GEOIP.metadb", "geoip.metadb", "Country.mmdb", "geoip.db"],
                isMMDB: true,
                minBytes: 1_000_000
            ),
            GeoSpec(
                bundleName: "GEOIP.dat",
                aliases: ["GEOIP.dat", "GeoIP.dat", "geoip.dat"],
                isMMDB: false,
                minBytes: 1_000_000
            ),
            GeoSpec(
                bundleName: "GEOSITE.dat",
                aliases: ["GEOSITE.dat", "GeoSite.dat", "geosite.dat"],
                isMMDB: false,
                minBytes: 1_000_000
            ),
            GeoSpec(
                bundleName: "ASN.mmdb",
                aliases: ["ASN.mmdb", "asn.mmdb"],
                isMMDB: true,
                minBytes: 1_000_000
            ),
        ]

        var searchDirs: [URL] = extraSearchDirs
        if let resURL = Bundle.main.resourceURL {
            searchDirs.append(resURL.appendingPathComponent("geo", isDirectory: true))
            searchDirs.append(resURL)
        }
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
        searchDirs.append(cwd.appendingPathComponent("assets/data", isDirectory: true))
        searchDirs.append(cwd.appendingPathComponent("../assets/data", isDirectory: true))

        var missing: [String] = []
        for spec in specs {
            let dest = baseDirectory.appendingPathComponent(spec.bundleName)
            let src = searchDirs
                .map { $0.appendingPathComponent(spec.bundleName).standardizedFileURL }
                .first { fm.fileExists(atPath: $0.path) }

            let existingValid = Self.isValidGeoFile(at: dest, isMMDB: spec.isMMDB, minBytes: spec.minBytes)
            if existingValid {
                // Also remove conflicting corrupt aliases if any (e.g. a broken Country.mmdb taking precedence in Path.MMDB()).
                for alias in spec.aliases where alias.lowercased() != spec.bundleName.lowercased() {
                    let aliasURL = baseDirectory.appendingPathComponent(alias)
                    if fm.fileExists(atPath: aliasURL.path),
                       !Self.isValidGeoFile(at: aliasURL, isMMDB: spec.isMMDB, minBytes: spec.minBytes) {
                        try? fm.removeItem(at: aliasURL)
                    }
                }
                continue
            }

            guard let src else {
                missing.append(spec.bundleName)
                continue
            }

            // Remove all case/alias variants before installing a clean bundled copy.
            for alias in spec.aliases {
                let aliasURL = baseDirectory.appendingPathComponent(alias)
                if fm.fileExists(atPath: aliasURL.path) {
                    try? fm.removeItem(at: aliasURL)
                }
            }
            do {
                try fm.copyItem(at: src, to: dest)
            } catch {
                missing.append(spec.bundleName)
            }
        }
        return missing
    }

    static func isValidGeoFile(at url: URL, isMMDB: Bool, minBytes: Int64) -> Bool {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path),
              let attrs = try? fm.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber,
              size.int64Value >= minBytes else {
            return false
        }
        guard isMMDB else { return true }
        // MaxMind DB files end with a metadata section prefixed by 0xAB 0xCD 0xEF "MaxMind.com" within the last 128 KB.
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        let fileSize = UInt64(size.int64Value)
        let tailLen: UInt64 = min(fileSize, 131_072)
        do {
            try handle.seek(toOffset: fileSize - tailLen)
            let tail = handle.readData(ofLength: Int(tailLen))
            let marker = Data([0xAB, 0xCD, 0xEF]) + Data("MaxMind.com".utf8)
            return tail.range(of: marker) != nil
        } catch {
            return false
        }
    }
}
