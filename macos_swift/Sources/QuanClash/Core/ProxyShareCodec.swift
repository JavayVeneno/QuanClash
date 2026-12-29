import AppKit
import CoreImage
import Foundation

// MARK: - Full Proxy Config Entry

struct ProxyConfigEntry: Identifiable {
    var id: String { name }
    let name: String
    let type: String
    let fields: [String: Any]
    let rawYAML: String

    var server: String? {
        if let s = fields["server"] as? String, !s.isEmpty { return s }
        return nil
    }

    var port: Int? {
        if let i = fields["port"] as? Int { return i }
        if let n = fields["port"] as? NSNumber { return n.intValue }
        if let s = fields["port"] as? String { return Int(s) }
        return nil
    }

    var serverEndpoint: String? {
        guard let server else { return nil }
        if let port, port > 0 {
            if server.contains(":") && !server.hasPrefix("[") {
                return "[\(server)]:\(port)"
            }
            return "\(server):\(port)"
        }
        return server
    }

    var shareURI: String? {
        ProxyShareCodec.encodeShareURI(entry: self)
    }

    var formattedYAML: String {
        ProxyShareCodec.encodeYAML(entry: self)
    }
}

// MARK: - Proxy Share Codec (URI <-> ProxyConfigEntry <-> Clash YAML)

enum ProxyShareCodec {
    static let builtinPolicies: Set<String> = [
        "DIRECT", "REJECT", "REJECT-DROP", "PASS", "COMPATIBLE"
    ]

    static func isBuiltinPolicy(_ name: String) -> Bool {
        builtinPolicies.contains(name.trimmingCharacters(in: .whitespacesAndNewlines).uppercased())
    }

    // MARK: - Full YAML Parsing (nested maps & lists preserved)

    static func parseFullProxies(from yaml: String) -> [ProxyConfigEntry] {
        let cleaned = yaml.replacingOccurrences(of: "\u{FEFF}", with: "")
        let lines = cleaned.components(separatedBy: .newlines)

        var inProxies = false
        var blockLines: [String] = []
        var entries: [ProxyConfigEntry] = []

        func flushCurrentBlock() {
            let trimmed = blockLines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            defer { blockLines = [] }
            guard !trimmed.isEmpty else { return }
            if let entry = parseSingleProxyBlock(lines: blockLines) {
                entries.append(entry)
            }
        }

        var itemIndent: Int? = nil

        for rawLine in lines {
            let stripped = stripInlineComment(rawLine)
            let trimmed = stripped.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                if inProxies && !blockLines.isEmpty {
                    // keep blank lines out of raw block tail
                }
                continue
            }

            let indent = leadingSpaces(stripped)

            if indent == 0 && !trimmed.hasPrefix("-") {
                if inProxies {
                    flushCurrentBlock()
                }
                if trimmed == "proxies:" || trimmed.hasPrefix("proxies: ") {
                    let rest = String(trimmed.dropFirst("proxies:".count)).trimmingCharacters(in: .whitespaces)
                    if rest.hasPrefix("[") && rest.hasSuffix("]") {
                        // inline proxies: [ { ... }, { ... } ]
                        let inner = String(rest.dropFirst().dropLast())
                        for item in splitTopLevel(inner) {
                            let t = item.trimmingCharacters(in: .whitespaces)
                            if t.hasPrefix("{") && t.hasSuffix("}"),
                               let map = parseFlowValue(t) as? [String: Any],
                               let entry = makeEntry(from: map, rawYAML: nil) {
                                entries.append(entry)
                            }
                        }
                        inProxies = false
                    } else {
                        inProxies = true
                        itemIndent = nil
                    }
                } else {
                    inProxies = false
                    itemIndent = nil
                }
                continue
            }

            guard inProxies else { continue }

            let isDashItem = trimmed == "-" || trimmed.hasPrefix("- ")
            if isDashItem && (itemIndent == nil || indent <= itemIndent!) {
                flushCurrentBlock()
                itemIndent = indent
                blockLines.append(rawLine)
            } else if !blockLines.isEmpty {
                blockLines.append(rawLine)
            }
        }

        if inProxies {
            flushCurrentBlock()
        }

        return entries
    }

    /// Parses local file paths from `proxy-providers:` so `AppState` can resolve provider nodes.
    static func parseProviderPaths(from yaml: String) -> [String] {
        let cleaned = yaml.replacingOccurrences(of: "\u{FEFF}", with: "")
        let lines = cleaned.components(separatedBy: .newlines)
        var inProviders = false
        var paths: [String] = []

        for rawLine in lines {
            let stripped = stripInlineComment(rawLine)
            let trimmed = stripped.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let indent = leadingSpaces(stripped)
            if indent == 0 && !trimmed.hasPrefix("-") {
                inProviders = trimmed.hasPrefix("proxy-providers:")
                continue
            }
            guard inProviders else { continue }
            if let (k, v) = splitKeyValue(trimmed), k == "path" {
                let p = unquoteScalar(v)
                if !p.isEmpty {
                    paths.append(p)
                }
            }
        }
        return paths
    }

    private static func parseSingleProxyBlock(lines: [String]) -> ProxyConfigEntry? {
        guard let firstNonEmpty = lines.first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else {
            return nil
        }
        let strippedFirst = stripInlineComment(firstNonEmpty)
        let firstTrimmed = strippedFirst.trimmingCharacters(in: .whitespaces)
        let baseIndent = leadingSpaces(strippedFirst)

        // Single-line inline flow mapping: `- { name: ..., type: ... }` or `{ name: ..., type: ... }`
        let restAfterDash: String = {
            if firstTrimmed.hasPrefix("- ") {
                return String(firstTrimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            }
            if firstTrimmed == "-" {
                return ""
            }
            return firstTrimmed
        }()

        let meaningfulCount = lines.filter {
            let t = stripInlineComment($0).trimmingCharacters(in: .whitespaces)
            return !t.isEmpty && !t.hasPrefix("#")
        }.count

        if meaningfulCount == 1 && restAfterDash.hasPrefix("{") && restAfterDash.hasSuffix("}") {
            if let map = parseFlowValue(restAfterDash) as? [String: Any] {
                let raw = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                return makeEntry(from: map, rawYAML: raw.hasPrefix("-") ? raw : "- \(raw)")
            }
        }

        // Convert block lines into normalized indented YAML lines for recursive parsing
        var normalizedLines: [(indent: Int, text: String)] = []
        for (idx, rawLine) in lines.enumerated() {
            let s = stripInlineComment(rawLine)
            let t = s.trimmingCharacters(in: .whitespaces)
            if t.isEmpty || t.hasPrefix("#") { continue }
            let ind = leadingSpaces(s)
            if idx == 0 && t.hasPrefix("- ") {
                let after = String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if !after.isEmpty {
                    normalizedLines.append((ind + 2, after))
                }
            } else if idx == 0 && t == "-" {
                continue
            } else {
                normalizedLines.append((ind, t))
            }
        }

        guard let minIndent = normalizedLines.map(\.indent).min() else { return nil }
        var index = 0
        let parsed = parseYAMLBlockMap(lines: normalizedLines, index: &index, minIndent: minIndent)
        if let entry = makeEntry(from: parsed, rawYAML: nil) {
            return entry
        }
        // Fallback if baseIndent wasn't matched
        _ = baseIndent
        return nil
    }

    private static func parseYAMLBlockMap(
        lines: [(indent: Int, text: String)],
        index: inout Int,
        minIndent: Int
    ) -> [String: Any] {
        var result: [String: Any] = [:]
        while index < lines.count {
            let current = lines[index]
            if current.indent < minIndent { break }
            if current.text.hasPrefix("- ") || current.text == "-" { break }
            guard let (key, rawVal) = splitKeyValue(current.text) else {
                index += 1
                continue
            }
            index += 1
            let valTrimmed = rawVal.trimmingCharacters(in: .whitespaces)
            if valTrimmed.isEmpty {
                if index < lines.count && lines[index].indent > current.indent {
                    let childIndent = lines[index].indent
                    if lines[index].text.hasPrefix("- ") || lines[index].text == "-" {
                        result[key] = parseYAMLBlockList(lines: lines, index: &index, minIndent: childIndent)
                    } else {
                        result[key] = parseYAMLBlockMap(lines: lines, index: &index, minIndent: childIndent)
                    }
                } else {
                    result[key] = ""
                }
            } else if (valTrimmed.hasPrefix("{") && valTrimmed.hasSuffix("}"))
                        || (valTrimmed.hasPrefix("[") && valTrimmed.hasSuffix("]")) {
                result[key] = parseFlowValue(valTrimmed)
            } else {
                result[key] = parseScalar(valTrimmed)
            }
        }
        return result
    }

    private static func parseYAMLBlockList(
        lines: [(indent: Int, text: String)],
        index: inout Int,
        minIndent: Int
    ) -> [Any] {
        var result: [Any] = []
        while index < lines.count {
            let current = lines[index]
            if current.indent < minIndent { break }
            guard current.text == "-" || current.text.hasPrefix("- ") else { break }
            let rest = current.text == "-"
                ? ""
                : String(current.text.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            index += 1
            if rest.isEmpty {
                if index < lines.count && lines[index].indent > current.indent {
                    let childIndent = lines[index].indent
                    if lines[index].text == "-" || lines[index].text.hasPrefix("- ") {
                        result.append(parseYAMLBlockList(lines: lines, index: &index, minIndent: childIndent))
                    } else {
                        result.append(parseYAMLBlockMap(lines: lines, index: &index, minIndent: childIndent))
                    }
                }
            } else if (rest.hasPrefix("{") && rest.hasSuffix("}"))
                        || (rest.hasPrefix("[") && rest.hasSuffix("]")) {
                result.append(parseFlowValue(rest))
            } else if let (k, v) = splitKeyValue(rest), !rest.hasPrefix("\"") && !rest.hasPrefix("'") && !rest.contains("://") {
                var itemMap: [String: Any] = [:]
                let vTrim = v.trimmingCharacters(in: .whitespaces)
                if vTrim.isEmpty {
                    if index < lines.count && lines[index].indent > current.indent {
                        let childIndent = lines[index].indent
                        itemMap[k] = (lines[index].text.hasPrefix("- ") || lines[index].text == "-")
                            ? parseYAMLBlockList(lines: lines, index: &index, minIndent: childIndent)
                            : parseYAMLBlockMap(lines: lines, index: &index, minIndent: childIndent)
                    } else {
                        itemMap[k] = ""
                    }
                } else {
                    itemMap[k] = parseFlowOrScalar(vTrim)
                }
                if index < lines.count && lines[index].indent > current.indent && !lines[index].text.hasPrefix("- ") {
                    let extra = parseYAMLBlockMap(lines: lines, index: &index, minIndent: lines[index].indent)
                    for (ek, ev) in extra { itemMap[ek] = ev }
                }
                result.append(itemMap)
            } else {
                result.append(parseScalar(rest))
            }
        }
        return result
    }

    private static func makeEntry(from fields: [String: Any], rawYAML: String?) -> ProxyConfigEntry? {
        guard let name = stringValue(fields["name"]), !name.isEmpty,
              let type = stringValue(fields["type"]), !type.isEmpty else {
            return nil
        }
        var normalized = fields
        normalized["name"] = name
        normalized["type"] = type
        let yamlText = rawYAML ?? renderYAMLItem(fields: normalized, indent: 0)
        return ProxyConfigEntry(name: name, type: type, fields: normalized, rawYAML: yamlText)
    }

    // MARK: - Share URI Encoding (12+ Protocols)

    static func encodeShareURI(entry: ProxyConfigEntry) -> String? {
        let f = entry.fields
        let type = entry.type.lowercased()
        let name = entry.name

        guard let server = stringValue(f["server"]), !server.isEmpty else {
            return nil
        }
        let port = intValue(f["port"]) ?? 0
        let host = formatHostForURI(server)

        switch type {
        case "ss":
            guard port > 0,
                  let cipher = stringValue(f["cipher"]), !cipher.isEmpty,
                  let password = stringValue(f["password"]) else {
                return nil
            }
            let userInfo = encodeBase64URLNoPad("\(cipher):\(password)")
            var queryItems: [String] = []
            if let plugin = stringValue(f["plugin"]), !plugin.isEmpty {
                var pluginParts: [String] = [plugin == "obfs" ? "obfs-local" : plugin]
                if let opts = mapValue(f["plugin-opts"]) {
                    if plugin == "obfs" {
                        if let mode = stringValue(opts["mode"]), !mode.isEmpty {
                            pluginParts.append("obfs=\(mode)")
                        }
                        if let h = stringValue(opts["host"]), !h.isEmpty {
                            pluginParts.append("obfs-host=\(h)")
                        }
                    } else {
                        if let mode = stringValue(opts["mode"]), !mode.isEmpty {
                            pluginParts.append("mode=\(mode)")
                        }
                        if let h = stringValue(opts["host"]), !h.isEmpty {
                            pluginParts.append("host=\(h)")
                        }
                        if let path = stringValue(opts["path"]), !path.isEmpty {
                            pluginParts.append("path=\(path)")
                        }
                        if boolValue(opts["tls"]) == true {
                            pluginParts.append("tls")
                        }
                    }
                }
                queryItems.append("plugin=\(percentEncodeQueryValue(pluginParts.joined(separator: ";")))")
            }
            if boolValue(f["udp-over-tcp"]) == true {
                queryItems.append("uot=1")
            }
            let query = queryItems.isEmpty ? "" : "?\(queryItems.joined(separator: "&"))"
            return "ss://\(userInfo)@\(host):\(port)\(query)#\(percentEncodeFragment(name))"

        case "ssr":
            guard port > 0,
                  let cipher = stringValue(f["cipher"]), !cipher.isEmpty,
                  let password = stringValue(f["password"]),
                  let proto = stringValue(f["protocol"]), !proto.isEmpty,
                  let obfs = stringValue(f["obfs"]), !obfs.isEmpty else {
                return nil
            }
            let main = "\(server):\(port):\(proto):\(cipher):\(obfs):\(encodeBase64URLNoPad(password))"
            var params: [String] = ["remarks=\(encodeBase64URLNoPad(name))"]
            if let op = stringValue(f["obfs-param"]), !op.isEmpty {
                params.append("obfsparam=\(encodeBase64URLNoPad(op))")
            }
            if let pp = stringValue(f["protocol-param"]), !pp.isEmpty {
                params.append("protoparam=\(encodeBase64URLNoPad(pp))")
            }
            let full = "\(main)/?\(params.joined(separator: "&"))"
            return "ssr://\(encodeBase64URLNoPad(full))"

        case "vmess":
            guard port > 0,
                  let uuid = stringValue(f["uuid"]), !uuid.isEmpty else {
                return nil
            }
            let aid = intValue(f["alterId"]) ?? 0
            let scy = stringValue(f["cipher"]) ?? "auto"
            let rawNet = (stringValue(f["network"]) ?? "tcp").lowercased()
            let tlsEnabled = boolValue(f["tls"]) == true
            var net = rawNet
            var headerType = "none"
            var wsHost = ""
            var wsPath = ""

            switch rawNet {
            case "http":
                net = "tcp"
                headerType = "http"
                if let opts = mapValue(f["http-opts"]) {
                    if let paths = listOfStrings(opts["path"]), let first = paths.first {
                        wsPath = first
                    }
                    if let headers = mapValue(opts["headers"]),
                       let hosts = listOfStrings(headers["Host"]), let first = hosts.first {
                        wsHost = first
                    }
                }
            case "h2":
                net = "h2"
                if let opts = mapValue(f["h2-opts"]) {
                    wsPath = stringValue(opts["path"]) ?? "/"
                    if let hosts = listOfStrings(opts["host"]), let first = hosts.first {
                        wsHost = first
                    }
                }
            case "ws", "httpupgrade":
                net = rawNet
                if let opts = mapValue(f["ws-opts"]) {
                    wsPath = stringValue(opts["path"]) ?? "/"
                    if let headers = mapValue(opts["headers"]) {
                        wsHost = stringValue(headers["Host"]) ?? stringValue(headers["host"]) ?? ""
                    }
                }
            case "grpc":
                net = "grpc"
                if let opts = mapValue(f["grpc-opts"]) {
                    wsPath = stringValue(opts["grpc-service-name"]) ?? ""
                }
            default:
                break
            }

            let sni = stringValue(f["servername"]) ?? stringValue(f["sni"]) ?? wsHost
            var obj: [String: Any] = [
                "v": "2",
                "ps": name,
                "add": server,
                "port": String(port),
                "id": uuid,
                "aid": String(aid),
                "scy": scy,
                "net": net,
                "type": headerType,
                "host": wsHost,
                "path": wsPath,
                "tls": tlsEnabled ? "tls" : "",
                "sni": sni,
            ]
            if let alpn = listOfStrings(f["alpn"]), !alpn.isEmpty {
                obj["alpn"] = alpn.joined(separator: ",")
            }
            if let fp = stringValue(f["client-fingerprint"]), !fp.isEmpty {
                obj["fp"] = fp
            }
            guard let jsonData = try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]) else {
                return nil
            }
            return "vmess://\(jsonData.base64EncodedString())"

        case "vless":
            guard port > 0,
                  let uuid = stringValue(f["uuid"]), !uuid.isEmpty else {
                return nil
            }
            var q: [(String, String)] = []
            q.append(("encryption", stringValue(f["encryption"]) ?? "none"))
            let realityOpts = mapValue(f["reality-opts"])
            let tlsEnabled = boolValue(f["tls"]) == true
            if let realityOpts, let pbk = stringValue(realityOpts["public-key"]), !pbk.isEmpty {
                q.append(("security", "reality"))
                q.append(("pbk", pbk))
                if let sid = stringValue(realityOpts["short-id"]), !sid.isEmpty {
                    q.append(("sid", sid))
                }
            } else if tlsEnabled {
                q.append(("security", "tls"))
            } else {
                q.append(("security", "none"))
            }
            if let sni = stringValue(f["servername"]) ?? stringValue(f["sni"]), !sni.isEmpty {
                q.append(("sni", sni))
            }
            if let fp = stringValue(f["client-fingerprint"]), !fp.isEmpty {
                q.append(("fp", fp))
            }
            if let alpn = listOfStrings(f["alpn"]), !alpn.isEmpty {
                q.append(("alpn", alpn.joined(separator: ",")))
            }
            if let flow = stringValue(f["flow"]), !flow.isEmpty {
                q.append(("flow", flow))
            }
            if boolValue(f["skip-cert-verify"]) == true {
                q.append(("allowInsecure", "1"))
            }
            appendTransportQuery(from: f, to: &q)
            return "vless://\(percentEncodeUserInfo(uuid))@\(host):\(port)?\(buildQuery(q))#\(percentEncodeFragment(name))"

        case "trojan":
            guard port > 0,
                  let password = stringValue(f["password"]), !password.isEmpty else {
                return nil
            }
            var q: [(String, String)] = []
            if let sni = stringValue(f["sni"]) ?? stringValue(f["servername"]), !sni.isEmpty {
                q.append(("sni", sni))
            }
            if let alpn = listOfStrings(f["alpn"]), !alpn.isEmpty {
                q.append(("alpn", alpn.joined(separator: ",")))
            }
            if let fp = stringValue(f["client-fingerprint"]), !fp.isEmpty {
                q.append(("fp", fp))
            }
            if boolValue(f["skip-cert-verify"]) == true {
                q.append(("allowInsecure", "1"))
            }
            appendTransportQuery(from: f, to: &q)
            let query = q.isEmpty ? "" : "?\(buildQuery(q))"
            return "trojan://\(percentEncodeUserInfo(password))@\(host):\(port)\(query)#\(percentEncodeFragment(name))"

        case "hysteria2", "hy2":
            guard port > 0,
                  let password = stringValue(f["password"]), !password.isEmpty else {
                return nil
            }
            var q: [(String, String)] = []
            if let sni = stringValue(f["sni"]), !sni.isEmpty {
                q.append(("sni", sni))
            }
            if let obfs = stringValue(f["obfs"]), !obfs.isEmpty {
                q.append(("obfs", obfs))
                if let op = stringValue(f["obfs-password"]), !op.isEmpty {
                    q.append(("obfs-password", op))
                }
            }
            if let alpn = listOfStrings(f["alpn"]), !alpn.isEmpty {
                q.append(("alpn", alpn.joined(separator: ",")))
            }
            if boolValue(f["skip-cert-verify"]) == true {
                q.append(("insecure", "1"))
            }
            if let pin = stringValue(f["fingerprint"]), !pin.isEmpty {
                q.append(("pinSHA256", pin))
            }
            if let ports = stringValue(f["ports"]), !ports.isEmpty {
                q.append(("mport", ports))
            }
            let query = q.isEmpty ? "" : "?\(buildQuery(q))"
            return "hysteria2://\(percentEncodeUserInfo(password))@\(host):\(port)/\(query)#\(percentEncodeFragment(name))"

        case "hysteria":
            guard port > 0 else { return nil }
            var q: [(String, String)] = []
            if let proto = stringValue(f["protocol"]), !proto.isEmpty {
                q.append(("protocol", proto))
            }
            if let auth = stringValue(f["auth-str"]) ?? stringValue(f["auth_str"]), !auth.isEmpty {
                q.append(("auth", auth))
            }
            if let sni = stringValue(f["sni"]), !sni.isEmpty {
                q.append(("peer", sni))
            }
            if let obfs = stringValue(f["obfs"]), !obfs.isEmpty {
                q.append(("obfs", obfs))
            }
            if let alpn = listOfStrings(f["alpn"]), !alpn.isEmpty {
                q.append(("alpn", alpn.joined(separator: ",")))
            }
            if let up = stringValue(f["up"]), !up.isEmpty {
                q.append(("upmbps", up))
            }
            if let down = stringValue(f["down"]), !down.isEmpty {
                q.append(("downmbps", down))
            }
            if boolValue(f["skip-cert-verify"]) == true {
                q.append(("insecure", "1"))
            }
            let query = q.isEmpty ? "" : "?\(buildQuery(q))"
            return "hysteria://\(host):\(port)\(query)#\(percentEncodeFragment(name))"

        case "tuic":
            guard port > 0 else { return nil }
            let auth: String
            if let uuid = stringValue(f["uuid"]), !uuid.isEmpty,
               let password = stringValue(f["password"]) {
                auth = "\(percentEncodeUserInfo(uuid)):\(percentEncodeUserInfo(password))"
            } else if let token = stringValue(f["token"]), !token.isEmpty {
                auth = percentEncodeUserInfo(token)
            } else {
                return nil
            }
            var q: [(String, String)] = []
            if let sni = stringValue(f["sni"]), !sni.isEmpty {
                q.append(("sni", sni))
            }
            if let alpn = listOfStrings(f["alpn"]), !alpn.isEmpty {
                q.append(("alpn", alpn.joined(separator: ",")))
            }
            if let cc = stringValue(f["congestion-controller"]), !cc.isEmpty {
                q.append(("congestion_control", cc))
            }
            if let udpMode = stringValue(f["udp-relay-mode"]), !udpMode.isEmpty {
                q.append(("udp_relay_mode", udpMode))
            }
            if boolValue(f["disable-sni"]) == true {
                q.append(("disable_sni", "1"))
            }
            if boolValue(f["skip-cert-verify"]) == true {
                q.append(("allow_insecure", "1"))
            }
            let query = q.isEmpty ? "" : "?\(buildQuery(q))"
            return "tuic://\(auth)@\(host):\(port)\(query)#\(percentEncodeFragment(name))"

        case "anytls":
            guard port > 0,
                  let password = stringValue(f["password"]), !password.isEmpty else {
                return nil
            }
            var q: [(String, String)] = []
            if let sni = stringValue(f["sni"]), !sni.isEmpty {
                q.append(("sni", sni))
            }
            if boolValue(f["skip-cert-verify"]) == true {
                q.append(("insecure", "1"))
            }
            if let fp = stringValue(f["fingerprint"]), !fp.isEmpty {
                q.append(("hpkp", fp))
            }
            let query = q.isEmpty ? "" : "?\(buildQuery(q))"
            return "anytls://\(percentEncodeUserInfo(password))@\(host):\(port)/\(query)#\(percentEncodeFragment(name))"

        case "socks5", "http", "https":
            guard port > 0 else { return nil }
            let scheme = (type == "http" && boolValue(f["tls"]) == true) ? "https" : type
            var auth = ""
            if let user = stringValue(f["username"]), !user.isEmpty {
                let pass = stringValue(f["password"]) ?? ""
                auth = "\(encodeBase64URLNoPad("\(user):\(pass)"))@"
            }
            return "\(scheme)://\(auth)\(host):\(port)#\(percentEncodeFragment(name))"

        case "wireguard":
            guard port > 0,
                  let privateKey = stringValue(f["private-key"]), !privateKey.isEmpty else {
                return nil
            }
            var q: [(String, String)] = []
            if let pubKey = stringValue(f["public-key"]), !pubKey.isEmpty {
                q.append(("publickey", pubKey))
            }
            if let psk = stringValue(f["pre-shared-key"]) ?? stringValue(f["preshared-key"]), !psk.isEmpty {
                q.append(("psk", psk))
            }
            var addrs: [String] = []
            if let ip = stringValue(f["ip"]), !ip.isEmpty { addrs.append(ip) }
            if let ipv6 = stringValue(f["ipv6"]), !ipv6.isEmpty { addrs.append(ipv6) }
            if !addrs.isEmpty {
                q.append(("address", addrs.joined(separator: ",")))
            }
            if let mtu = intValue(f["mtu"]), mtu > 0 {
                q.append(("mtu", String(mtu)))
            }
            if let reserved = f["reserved"] as? [Any] {
                let parts = reserved.compactMap { intValue($0).map(String.init) }
                if !parts.isEmpty {
                    q.append(("reserved", parts.joined(separator: ",")))
                }
            }
            let query = q.isEmpty ? "" : "?\(buildQuery(q))"
            return "wireguard://\(percentEncodeUserInfo(privateKey))@\(host):\(port)\(query)#\(percentEncodeFragment(name))"

        default:
            return nil
        }
    }

    private static func appendTransportQuery(from f: [String: Any], to q: inout [(String, String)]) {
        let net = (stringValue(f["network"]) ?? "tcp").lowercased()
        if net != "tcp" && !net.isEmpty {
            q.append(("type", net))
        }
        switch net {
        case "ws", "httpupgrade":
            if let opts = mapValue(f["ws-opts"]) {
                if let path = stringValue(opts["path"]), !path.isEmpty {
                    q.append(("path", path))
                }
                if let headers = mapValue(opts["headers"]),
                   let host = stringValue(headers["Host"]) ?? stringValue(headers["host"]), !host.isEmpty {
                    q.append(("host", host))
                }
            }
        case "grpc":
            if let opts = mapValue(f["grpc-opts"]),
               let svc = stringValue(opts["grpc-service-name"]), !svc.isEmpty {
                q.append(("serviceName", svc))
            }
        case "h2":
            if let opts = mapValue(f["h2-opts"]) {
                if let path = stringValue(opts["path"]), !path.isEmpty {
                    q.append(("path", path))
                }
                if let hosts = listOfStrings(opts["host"]), let first = hosts.first {
                    q.append(("host", first))
                }
            }
        case "http":
            if let opts = mapValue(f["http-opts"]) {
                if let paths = listOfStrings(opts["path"]), let first = paths.first {
                    q.append(("path", first))
                }
                if let headers = mapValue(opts["headers"]),
                   let hosts = listOfStrings(headers["Host"]), let first = hosts.first {
                    q.append(("host", first))
                }
            }
        case "xhttp":
            if let opts = mapValue(f["xhttp-opts"]) {
                if let path = stringValue(opts["path"]), !path.isEmpty {
                    q.append(("path", path))
                }
                if let host = stringValue(opts["host"]), !host.isEmpty {
                    q.append(("host", host))
                }
                if let mode = stringValue(opts["mode"]), !mode.isEmpty {
                    q.append(("mode", mode))
                }
            }
        default:
            break
        }
    }

    // MARK: - YAML Encoding

    static func encodeYAML(entry: ProxyConfigEntry) -> String {
        renderYAMLItem(fields: entry.fields, indent: 0)
    }

    private static let preferredFieldOrder: [String] = [
        "name", "type", "server", "port", "ports",
        "uuid", "alterId", "cipher", "username", "password", "token",
        "private-key", "public-key", "pre-shared-key", "ip", "ipv6", "mtu", "reserved",
        "protocol", "protocol-param", "obfs", "obfs-param", "obfs-password", "auth-str",
        "flow", "encryption", "udp", "udp-over-tcp",
        "tls", "sni", "servername", "alpn", "skip-cert-verify", "fingerprint", "client-fingerprint",
        "disable-sni", "congestion-controller", "udp-relay-mode",
        "reality-opts", "network", "ws-opts", "grpc-opts", "h2-opts", "http-opts", "xhttp-opts",
        "plugin", "plugin-opts", "up", "down", "dialer-proxy"
    ]

    private static func orderedKeys(for map: [String: Any]) -> [String] {
        var keys: [String] = []
        for k in preferredFieldOrder where map[k] != nil {
            keys.append(k)
        }
        for k in map.keys.sorted() where !keys.contains(k) {
            keys.append(k)
        }
        return keys
    }

    static func renderYAMLItem(fields: [String: Any], indent: Int) -> String {
        let pad = String(repeating: " ", count: indent)
        let keys = orderedKeys(for: fields)
        guard !keys.isEmpty else { return "\(pad)- {}" }
        var lines: [String] = []
        for (i, key) in keys.enumerated() {
            guard let value = fields[key] else { continue }
            let prefix = i == 0 ? "\(pad)- " : "\(pad)  "
            appendYAMLKeyValue(key: key, value: value, prefix: prefix, childIndent: indent + 4, lines: &lines)
        }
        return lines.joined(separator: "\n")
    }

    private static func appendYAMLKeyValue(
        key: String,
        value: Any,
        prefix: String,
        childIndent: Int,
        lines: inout [String]
    ) {
        let childPad = String(repeating: " ", count: childIndent)
        let renderedKey = yamlNeedsKeyQuote(key) ? yamlQuoteString(key) : key
        if let dict = value as? [String: Any] {
            if dict.isEmpty {
                lines.append("\(prefix)\(renderedKey): {}")
            } else {
                lines.append("\(prefix)\(renderedKey):")
                for ck in orderedKeys(for: dict) {
                    if let cv = dict[ck] {
                        appendYAMLKeyValue(key: ck, value: cv, prefix: childPad, childIndent: childIndent + 2, lines: &lines)
                    }
                }
            }
        } else if let arr = value as? [Any] {
            if arr.isEmpty {
                lines.append("\(prefix)\(renderedKey): []")
            } else if arr.allSatisfy({ !($0 is [String: Any]) && !($0 is [Any]) }) {
                let inline = arr.map { renderYAMLScalar($0) }.joined(separator: ", ")
                lines.append("\(prefix)\(renderedKey): [\(inline)]")
            } else {
                lines.append("\(prefix)\(renderedKey):")
                for item in arr {
                    if let itemDict = item as? [String: Any] {
                        let rendered = renderYAMLItem(fields: itemDict, indent: childIndent)
                        lines.append(rendered)
                    } else {
                        lines.append("\(childPad)- \(renderYAMLScalar(item))")
                    }
                }
            }
        } else {
            lines.append("\(prefix)\(renderedKey): \(renderYAMLScalar(value))")
        }
    }

    private static func renderYAMLScalar(_ value: Any) -> String {
        if let b = value as? Bool {
            return b ? "true" : "false"
        }
        if let num = value as? NSNumber {
            if CFGetTypeID(num) == CFBooleanGetTypeID() {
                return num.boolValue ? "true" : "false"
            }
            return num.stringValue
        }
        if let i = value as? Int {
            return String(i)
        }
        if let d = value as? Double {
            if d.rounded() == d { return String(Int(d)) }
            return String(d)
        }
        let str = String(describing: value)
        return yamlQuoteString(str)
    }

    private static func yamlNeedsKeyQuote(_ key: String) -> Bool {
        key.contains(":") || key.contains(" ") || key.contains("#")
    }

    static func yamlQuoteString(_ s: String) -> String {
        let escaped = s
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: " ")
        return "\"\(escaped)\""
    }

    // MARK: - Clipboard Parsing (URI / Base64 URI List / Clash YAML)

    static func parseClipboardNodes(_ text: String) -> [ProxyConfigEntry] {
        let cleaned = text
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return [] }

        // 1. Try direct share URI lines
        let uriNodes = parseURILines(cleaned)
        if !uriNodes.isEmpty {
            return uriNodes
        }

        // 2. Try YAML with `proxies:` section
        let fullYAML = parseFullProxies(from: cleaned)
        if !fullYAML.isEmpty {
            return fullYAML
        }

        // 3. Try YAML snippet without `proxies:` header (single or multiple `- ...`, inline `{...}`, or bare `name: ...`)
        let snippetYAML = parseYAMLProxySnippet(cleaned)
        if !snippetYAML.isEmpty {
            return snippetYAML
        }

        // 4. Try base64-encoded URI list or YAML
        if let decoded = decodeFlexibleBase64(cleaned) {
            let trimmedDecoded = decoded
                .replacingOccurrences(of: "\u{FEFF}", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let b64URIs = parseURILines(trimmedDecoded)
            if !b64URIs.isEmpty { return b64URIs }
            let b64YAML = parseFullProxies(from: trimmedDecoded)
            if !b64YAML.isEmpty { return b64YAML }
            let b64Snippet = parseYAMLProxySnippet(trimmedDecoded)
            if !b64Snippet.isEmpty { return b64Snippet }
        }

        return []
    }

    private static func parseYAMLProxySnippet(_ text: String) -> [ProxyConfigEntry] {
        let lines = text.components(separatedBy: .newlines)
        guard let firstLine = lines.first(where: {
            let t = stripInlineComment($0).trimmingCharacters(in: .whitespaces)
            return !t.isEmpty && !t.hasPrefix("#")
        }) else {
            return []
        }
        let firstTrimmed = firstLine.trimmingCharacters(in: .whitespaces)
        if firstTrimmed.hasPrefix("proxies:") {
            return parseFullProxies(from: text)
        }
        // Check if it looks like a list of proxy items (`- ...`)
        if firstTrimmed.hasPrefix("- ") || firstTrimmed == "-" {
            let wrapped = "proxies:\n" + lines.map { "  \($0)" }.joined(separator: "\n")
            return parseFullProxies(from: wrapped)
        }
        // Single inline mapping `{ name: ..., type: ... }`
        if firstTrimmed.hasPrefix("{") && firstTrimmed.hasSuffix("}") {
            let wrapped = "proxies:\n  - \(firstTrimmed)"
            return parseFullProxies(from: wrapped)
        }
        // Bare block mapping (`name: foo\ntype: vless\n...`)
        if firstTrimmed.contains(":") {
            let wrapped = "proxies:\n" + lines.enumerated().map { idx, line in
                idx == 0 ? "  - \(line.trimmingCharacters(in: .whitespaces))" : "    \(line)"
            }.joined(separator: "\n")
            let parsed = parseFullProxies(from: wrapped)
            if !parsed.isEmpty { return parsed }
        }
        return []
    }

    private static func parseURILines(_ text: String) -> [ProxyConfigEntry] {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        var entries: [ProxyConfigEntry] = []
        for line in lines {
            if let entry = parseShareURI(line) {
                entries.append(entry)
            }
        }
        return entries
    }

    static func parseShareURI(_ uri: String) -> ProxyConfigEntry? {
        let trimmed = uri.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let schemeRange = trimmed.range(of: "://") else { return nil }
        let scheme = trimmed[..<schemeRange.lowerBound].lowercased()
        let body = String(trimmed[schemeRange.upperBound...])

        switch scheme {
        case "ss":
            return parseSSURI(trimmed)
        case "ssr":
            return parseSSRURI(body)
        case "vmess":
            return parseVMessURI(body)
        case "vless":
            return parseVLessURI(trimmed)
        case "trojan":
            return parseTrojanURI(trimmed)
        case "hysteria2", "hy2":
            return parseHysteria2URI(trimmed)
        case "hysteria":
            return parseHysteriaURI(trimmed)
        case "tuic":
            return parseTUICURI(trimmed)
        case "anytls":
            return parseAnyTLSURI(trimmed)
        case "socks", "socks5", "socks5h", "http", "https":
            return parseSocksOrHTTPURI(trimmed, scheme: scheme)
        case "wireguard", "wg":
            return parseWireGuardURI(trimmed)
        default:
            return nil
        }
    }

    private static func parseSSURI(_ uri: String) -> ProxyConfigEntry? {
        let withoutScheme = String(uri.dropFirst("ss://".count))
        let fragParts = withoutScheme.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let beforeFrag = fragParts[0]
        let remark = fragParts.count > 1 ? (fragParts[1].removingPercentEncoding ?? fragParts[1]) : ""

        let qParts = beforeFrag.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let mainPart = qParts[0]
        let queryString = qParts.count > 1 ? qParts[1] : ""

        var cipher = ""
        var password = ""
        var hostPort = ""

        if let atRange = mainPart.range(of: "@", options: .backwards) {
            let userPart = String(mainPart[..<atRange.lowerBound])
            hostPort = String(mainPart[atRange.upperBound...])
            if let decoded = decodeFlexibleBase64(userPart), let colon = decoded.firstIndex(of: ":") {
                cipher = String(decoded[..<colon])
                password = String(decoded[decoded.index(after: colon)...])
            } else if let unesc = userPart.removingPercentEncoding, let colon = unesc.firstIndex(of: ":") {
                cipher = String(unesc[..<colon])
                password = String(unesc[unesc.index(after: colon)...])
            }
        } else if let decodedAll = decodeFlexibleBase64(mainPart),
                  let atRange = decodedAll.range(of: "@", options: .backwards) {
            let userPart = String(decodedAll[..<atRange.lowerBound])
            hostPort = String(decodedAll[atRange.upperBound...])
            if let colon = userPart.firstIndex(of: ":") {
                cipher = String(userPart[..<colon])
                password = String(userPart[userPart.index(after: colon)...])
            }
        }

        let (host, port) = splitHostPort(hostPort)
        guard !cipher.isEmpty, !host.isEmpty, port > 0 else { return nil }
        let name = remark.isEmpty ? "\(host):\(port)" : remark
        var fields: [String: Any] = [
            "name": name,
            "type": "ss",
            "server": host,
            "port": port,
            "cipher": cipher,
            "password": password,
            "udp": true,
        ]
        let q = parseQueryDictionary(queryString)
        if q["uot"] == "1" || q["udp-over-tcp"] == "true" {
            fields["udp-over-tcp"] = true
        }
        if let pluginRaw = q["plugin"], !pluginRaw.isEmpty {
            let parts = pluginRaw.split(separator: ";").map(String.init)
            if let pName = parts.first {
                var opts: [String: Any] = [:]
                for pair in parts.dropFirst() {
                    if pair == "tls" {
                        opts["tls"] = true
                    } else if let eq = pair.firstIndex(of: "=") {
                        let k = String(pair[..<eq])
                        let v = String(pair[pair.index(after: eq)...])
                        if k == "obfs" { opts["mode"] = v }
                        else if k == "obfs-host" { opts["host"] = v }
                        else { opts[k] = v }
                    }
                }
                if pName.contains("obfs") {
                    fields["plugin"] = "obfs"
                } else {
                    fields["plugin"] = pName
                }
                if !opts.isEmpty {
                    fields["plugin-opts"] = opts
                }
            }
        }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseSSRURI(_ body: String) -> ProxyConfigEntry? {
        guard let decoded = decodeFlexibleBase64(body) else { return nil }
        let parts = decoded.components(separatedBy: "/?")
        let mainParts = parts[0].components(separatedBy: ":")
        guard mainParts.count == 6,
              let port = Int(mainParts[1]), port > 0 else {
            return nil
        }
        let server = mainParts[0]
        let proto = mainParts[2]
        let cipher = mainParts[3]
        let obfs = mainParts[4]
        let password = decodeFlexibleBase64(mainParts[5]) ?? ""
        let q = parts.count > 1 ? parseQueryDictionary(parts[1]) : [:]
        let remarks = q["remarks"].flatMap { decodeFlexibleBase64($0) } ?? "\(server):\(port)"
        var fields: [String: Any] = [
            "name": remarks.isEmpty ? "\(server):\(port)" : remarks,
            "type": "ssr",
            "server": server,
            "port": port,
            "cipher": cipher,
            "password": password,
            "protocol": proto,
            "obfs": obfs,
            "udp": true,
        ]
        if let op = q["obfsparam"].flatMap({ decodeFlexibleBase64($0) }), !op.isEmpty {
            fields["obfs-param"] = op
        }
        if let pp = q["protoparam"].flatMap({ decodeFlexibleBase64($0) }), !pp.isEmpty {
            fields["protocol-param"] = pp
        }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseVMessURI(_ body: String) -> ProxyConfigEntry? {
        guard let jsonStr = decodeFlexibleBase64(body),
              let data = jsonStr.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let server = stringValue(obj["add"]), !server.isEmpty,
              let uuid = stringValue(obj["id"]), !uuid.isEmpty else {
            return nil
        }
        let port = intValue(obj["port"]) ?? 443
        let aid = intValue(obj["aid"]) ?? 0
        let scy = stringValue(obj["scy"]) ?? "auto"
        let rawName = stringValue(obj["ps"]) ?? "\(server):\(port)"
        let tls = (stringValue(obj["tls"])?.lowercased() ?? "").hasSuffix("tls")
        let net = (stringValue(obj["net"]) ?? "tcp").lowercased()
        let host = stringValue(obj["host"]) ?? ""
        let path = stringValue(obj["path"]) ?? "/"
        let sni = stringValue(obj["sni"]) ?? host
        let typeField = (stringValue(obj["type"]) ?? "").lowercased()

        var fields: [String: Any] = [
            "name": rawName.isEmpty ? "\(server):\(port)" : rawName,
            "type": "vmess",
            "server": server,
            "port": port,
            "uuid": uuid,
            "alterId": aid,
            "cipher": scy.isEmpty ? "auto" : scy,
            "udp": true,
        ]
        if tls {
            fields["tls"] = true
            if !sni.isEmpty { fields["servername"] = sni }
            if let alpn = stringValue(obj["alpn"]), !alpn.isEmpty {
                fields["alpn"] = alpn.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            }
            if let fp = stringValue(obj["fp"]), !fp.isEmpty {
                fields["client-fingerprint"] = fp
            }
        }
        if net == "tcp" && typeField == "http" {
            fields["network"] = "http"
            var httpOpts: [String: Any] = ["path": [path.isEmpty ? "/" : path]]
            if !host.isEmpty { httpOpts["headers"] = ["Host": [host]] }
            fields["http-opts"] = httpOpts
        } else if net == "ws" || net == "httpupgrade" {
            fields["network"] = net
            var wsOpts: [String: Any] = ["path": path.isEmpty ? "/" : path]
            if !host.isEmpty { wsOpts["headers"] = ["Host": host] }
            fields["ws-opts"] = wsOpts
        } else if net == "grpc" {
            fields["network"] = "grpc"
            fields["grpc-opts"] = ["grpc-service-name": path]
        } else if net == "h2" {
            fields["network"] = "h2"
            var h2Opts: [String: Any] = ["path": path.isEmpty ? "/" : path]
            if !host.isEmpty { h2Opts["host"] = [host] }
            fields["h2-opts"] = h2Opts
        }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseVLessURI(_ uri: String) -> ProxyConfigEntry? {
        guard let comps = URLComponents(string: uri),
              let host = comps.host, !host.isEmpty,
              let user = comps.user, !user.isEmpty else {
            return nil
        }
        let port = comps.port ?? 443
        let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
        let q = queryMap(comps)
        var fields: [String: Any] = [
            "name": remark.isEmpty ? "\(host):\(port)" : remark,
            "type": "vless",
            "server": host,
            "port": port,
            "uuid": user.removingPercentEncoding ?? user,
            "udp": true,
        ]
        if let enc = q["encryption"], !enc.isEmpty && enc != "none" {
            fields["encryption"] = enc
        }
        let security = (q["security"] ?? "").lowercased()
        if security == "tls" || security == "reality" {
            fields["tls"] = true
        }
        if let sni = q["sni"], !sni.isEmpty { fields["servername"] = sni }
        if let fp = q["fp"], !fp.isEmpty { fields["client-fingerprint"] = fp }
        if let alpn = q["alpn"], !alpn.isEmpty {
            fields["alpn"] = alpn.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if let flow = q["flow"], !flow.isEmpty { fields["flow"] = flow }
        if isTruthyFlag(q["allowinsecure"]) || isTruthyFlag(q["insecure"]) {
            fields["skip-cert-verify"] = true
        }
        if security == "reality", let pbk = q["pbk"], !pbk.isEmpty {
            var ro: [String: Any] = ["public-key": pbk]
            if let sid = q["sid"], !sid.isEmpty { ro["short-id"] = sid }
            fields["reality-opts"] = ro
        }
        applyTransportFields(from: q, to: &fields)
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseTrojanURI(_ uri: String) -> ProxyConfigEntry? {
        guard let comps = URLComponents(string: uri),
              let host = comps.host, !host.isEmpty,
              let user = comps.user, !user.isEmpty else {
            return nil
        }
        let port = comps.port ?? 443
        let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
        let q = queryMap(comps)
        var fields: [String: Any] = [
            "name": remark.isEmpty ? "\(host):\(port)" : remark,
            "type": "trojan",
            "server": host,
            "port": port,
            "password": user.removingPercentEncoding ?? user,
            "udp": true,
        ]
        if let sni = q["sni"] ?? q["peer"], !sni.isEmpty { fields["sni"] = sni }
        if let alpn = q["alpn"], !alpn.isEmpty {
            fields["alpn"] = alpn.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if let fp = q["fp"], !fp.isEmpty { fields["client-fingerprint"] = fp }
        if isTruthyFlag(q["allowinsecure"]) || isTruthyFlag(q["insecure"]) {
            fields["skip-cert-verify"] = true
        }
        applyTransportFields(from: q, to: &fields)
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseHysteria2URI(_ uri: String) -> ProxyConfigEntry? {
        guard let comps = URLComponents(string: uri),
              let host = comps.host, !host.isEmpty,
              let user = comps.user, !user.isEmpty else {
            return nil
        }
        let port = comps.port ?? 443
        let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
        let q = queryMap(comps)
        var fields: [String: Any] = [
            "name": remark.isEmpty ? "\(host):\(port)" : remark,
            "type": "hysteria2",
            "server": host,
            "port": port,
            "password": user.removingPercentEncoding ?? user,
            "udp": true,
        ]
        if let sni = q["sni"], !sni.isEmpty { fields["sni"] = sni }
        if let obfs = q["obfs"], !obfs.isEmpty { fields["obfs"] = obfs }
        if let op = q["obfs-password"], !op.isEmpty { fields["obfs-password"] = op }
        if let alpn = q["alpn"], !alpn.isEmpty {
            fields["alpn"] = alpn.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if isTruthyFlag(q["insecure"]) || isTruthyFlag(q["skip-cert-verify"]) {
            fields["skip-cert-verify"] = true
        }
        if let pin = q["pinsha256"], !pin.isEmpty { fields["fingerprint"] = pin }
        if let mport = q["mport"], !mport.isEmpty { fields["ports"] = mport }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseHysteriaURI(_ uri: String) -> ProxyConfigEntry? {
        guard let comps = URLComponents(string: uri),
              let host = comps.host, !host.isEmpty else {
            return nil
        }
        let port = comps.port ?? 443
        let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
        let q = queryMap(comps)
        var fields: [String: Any] = [
            "name": remark.isEmpty ? "\(host):\(port)" : remark,
            "type": "hysteria",
            "server": host,
            "port": port,
        ]
        if let proto = q["protocol"], !proto.isEmpty { fields["protocol"] = proto }
        if let auth = q["auth"], !auth.isEmpty { fields["auth-str"] = auth }
        if let sni = q["peer"] ?? q["sni"], !sni.isEmpty { fields["sni"] = sni }
        if let obfs = q["obfs"], !obfs.isEmpty { fields["obfs"] = obfs }
        if let alpn = q["alpn"], !alpn.isEmpty {
            fields["alpn"] = alpn.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if let up = q["upmbps"] ?? q["up"], !up.isEmpty { fields["up"] = up }
        if let down = q["downmbps"] ?? q["down"], !down.isEmpty { fields["down"] = down }
        if isTruthyFlag(q["insecure"]) { fields["skip-cert-verify"] = true }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseTUICURI(_ uri: String) -> ProxyConfigEntry? {
        guard let comps = URLComponents(string: uri),
              let host = comps.host, !host.isEmpty,
              let user = comps.user, !user.isEmpty else {
            return nil
        }
        let port = comps.port ?? 443
        let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
        let q = queryMap(comps)
        var fields: [String: Any] = [
            "name": remark.isEmpty ? "\(host):\(port)" : remark,
            "type": "tuic",
            "server": host,
            "port": port,
            "udp": true,
        ]
        if let password = comps.password {
            fields["uuid"] = user.removingPercentEncoding ?? user
            fields["password"] = password.removingPercentEncoding ?? password
        } else {
            fields["token"] = user.removingPercentEncoding ?? user
        }
        if let sni = q["sni"], !sni.isEmpty { fields["sni"] = sni }
        if let alpn = q["alpn"], !alpn.isEmpty {
            fields["alpn"] = alpn.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        if let cc = q["congestion_control"], !cc.isEmpty { fields["congestion-controller"] = cc }
        if let udpMode = q["udp_relay_mode"], !udpMode.isEmpty { fields["udp-relay-mode"] = udpMode }
        if isTruthyFlag(q["disable_sni"]) { fields["disable-sni"] = true }
        if isTruthyFlag(q["allow_insecure"]) || isTruthyFlag(q["insecure"]) {
            fields["skip-cert-verify"] = true
        }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseAnyTLSURI(_ uri: String) -> ProxyConfigEntry? {
        guard let comps = URLComponents(string: uri),
              let host = comps.host, !host.isEmpty,
              let user = comps.user, !user.isEmpty else {
            return nil
        }
        let port = comps.port ?? 443
        let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
        let q = queryMap(comps)
        var fields: [String: Any] = [
            "name": remark.isEmpty ? "\(host):\(port)" : remark,
            "type": "anytls",
            "server": host,
            "port": port,
            "password": user.removingPercentEncoding ?? user,
            "udp": true,
        ]
        if let sni = q["sni"], !sni.isEmpty { fields["sni"] = sni }
        if let fp = q["hpkp"], !fp.isEmpty { fields["fingerprint"] = fp }
        if isTruthyFlag(q["insecure"]) { fields["skip-cert-verify"] = true }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseSocksOrHTTPURI(_ uri: String, scheme: String) -> ProxyConfigEntry? {
        guard let comps = URLComponents(string: uri),
              let host = comps.host, !host.isEmpty,
              let port = comps.port, port > 0 else {
            return nil
        }
        let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
        let type = (scheme == "http" || scheme == "https") ? "http" : "socks5"
        var fields: [String: Any] = [
            "name": remark.isEmpty ? "\(host):\(port)" : remark,
            "type": type,
            "server": host,
            "port": port,
        ]
        if scheme == "https" {
            fields["tls"] = true
        }
        if let user = comps.user, !user.isEmpty {
            if let password = comps.password {
                fields["username"] = user.removingPercentEncoding ?? user
                fields["password"] = password.removingPercentEncoding ?? password
            } else if let decoded = decodeFlexibleBase64(user), let colon = decoded.firstIndex(of: ":") {
                fields["username"] = String(decoded[..<colon])
                fields["password"] = String(decoded[decoded.index(after: colon)...])
            } else {
                fields["username"] = user.removingPercentEncoding ?? user
            }
        }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func parseWireGuardURI(_ uri: String) -> ProxyConfigEntry? {
        guard let comps = URLComponents(string: uri),
              let host = comps.host, !host.isEmpty,
              let user = comps.user, !user.isEmpty else {
            return nil
        }
        let port = comps.port ?? 51820
        let remark = comps.fragment?.removingPercentEncoding ?? comps.fragment ?? "\(host):\(port)"
        let q = queryMap(comps)
        var fields: [String: Any] = [
            "name": remark.isEmpty ? "\(host):\(port)" : remark,
            "type": "wireguard",
            "server": host,
            "port": port,
            "private-key": user.removingPercentEncoding ?? user,
            "udp": true,
        ]
        if let pubKey = q["publickey"], !pubKey.isEmpty {
            fields["public-key"] = pubKey
        }
        if let psk = q["psk"], !psk.isEmpty {
            fields["pre-shared-key"] = psk
        }
        if let addr = q["address"], !addr.isEmpty {
            for part in addr.split(separator: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
                if part.contains(":") { fields["ipv6"] = part }
                else { fields["ip"] = part }
            }
        }
        if let mtu = q["mtu"].flatMap(Int.init), mtu > 0 {
            fields["mtu"] = mtu
        }
        if let reserved = q["reserved"], !reserved.isEmpty {
            let bytes = reserved.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            if !bytes.isEmpty { fields["reserved"] = bytes }
        }
        return makeEntry(from: fields, rawYAML: nil)
    }

    private static func applyTransportFields(from q: [String: String], to fields: inout [String: Any]) {
        let net = (q["type"] ?? "tcp").lowercased()
        switch net {
        case "ws", "httpupgrade":
            fields["network"] = net
            var wsOpts: [String: Any] = ["path": q["path"] ?? "/"]
            if let h = q["host"], !h.isEmpty { wsOpts["headers"] = ["Host": h] }
            fields["ws-opts"] = wsOpts
        case "grpc":
            fields["network"] = "grpc"
            if let svc = q["servicename"], !svc.isEmpty {
                fields["grpc-opts"] = ["grpc-service-name": svc]
            }
        case "h2":
            fields["network"] = "h2"
            var h2Opts: [String: Any] = ["path": q["path"] ?? "/"]
            if let h = q["host"], !h.isEmpty { h2Opts["host"] = [h] }
            fields["h2-opts"] = h2Opts
        case "http":
            fields["network"] = "http"
            var httpOpts: [String: Any] = ["path": [q["path"] ?? "/"]]
            if let h = q["host"], !h.isEmpty { httpOpts["headers"] = ["Host": [h]] }
            fields["http-opts"] = httpOpts
        case "xhttp":
            fields["network"] = "xhttp"
            var xhttpOpts: [String: Any] = [:]
            if let p = q["path"], !p.isEmpty { xhttpOpts["path"] = p }
            if let h = q["host"], !h.isEmpty { xhttpOpts["host"] = h }
            if let m = q["mode"], !m.isEmpty { xhttpOpts["mode"] = m }
            if !xhttpOpts.isEmpty { fields["xhttp-opts"] = xhttpOpts }
        default:
            break
        }
    }

    // MARK: - Surgical YAML Insertion with Deduplication & Group Updates

    static func insertNodes(
        _ nodes: [ProxyConfigEntry],
        intoYAML baseYAML: String,
        targetGroupName: String? = nil
    ) -> (yaml: String, insertedNames: [String]) {
        guard !nodes.isEmpty else { return (baseYAML, []) }

        let existingNames = Set(ClashConfigParser.parse(yaml: baseYAML).nodes.map(\.name))
        var usedNames = existingNames
        var insertedNames: [String] = []
        var renderedEntries: [String] = []

        for node in nodes {
            let finalName = uniqueName(base: node.name, used: &usedNames)
            var updatedFields = node.fields
            updatedFields["name"] = finalName
            insertedNames.append(finalName)
            renderedEntries.append(renderYAMLItem(fields: updatedFields, indent: 2))
        }

        let newline = baseYAML.contains("\r\n") ? "\r\n" : "\n"
        var lines = baseYAML.components(separatedBy: newline)

        // 1. Insert into `proxies:`
        var proxiesHeaderIdx: Int? = nil
        var proxiesEndIdx: Int? = nil
        var proxiesWasEmptyInline = false
        var inlineExistingProxies: [String] = []

        for i in lines.indices {
            let stripped = stripInlineComment(lines[i])
            let trimmed = stripped.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let indent = leadingSpaces(stripped)
            if indent == 0 && !trimmed.hasPrefix("-") {
                if proxiesHeaderIdx != nil {
                    proxiesEndIdx = i
                    break
                }
                if trimmed == "proxies:" || trimmed.hasPrefix("proxies: ") {
                    proxiesHeaderIdx = i
                    let rest = String(trimmed.dropFirst("proxies:".count)).trimmingCharacters(in: .whitespaces)
                    if rest == "[]" {
                        proxiesWasEmptyInline = true
                    } else if rest.hasPrefix("[") && rest.hasSuffix("]") {
                        let inner = String(rest.dropFirst().dropLast())
                        for piece in splitTopLevel(inner) {
                            let t = piece.trimmingCharacters(in: .whitespaces)
                            if t.hasPrefix("{") && t.hasSuffix("}"),
                               let map = parseFlowValue(t) as? [String: Any] {
                                inlineExistingProxies.append(renderYAMLItem(fields: map, indent: 2))
                            }
                        }
                        proxiesWasEmptyInline = true
                    }
                }
            }
        }

        let newBlockLines = renderedEntries.joined(separator: "\n").components(separatedBy: "\n")

        if let headerIdx = proxiesHeaderIdx {
            if proxiesWasEmptyInline {
                lines[headerIdx] = "proxies:"
                var insertBlock: [String] = []
                if !inlineExistingProxies.isEmpty {
                    insertBlock.append(contentsOf: inlineExistingProxies.joined(separator: "\n").components(separatedBy: "\n"))
                }
                insertBlock.append(contentsOf: newBlockLines)
                lines.insert(contentsOf: insertBlock, at: headerIdx + 1)
            } else {
                var insertAt = proxiesEndIdx ?? lines.count
                // Insert before trailing blank lines so formatting stays clean
                while insertAt > headerIdx + 1 && lines[insertAt - 1].trimmingCharacters(in: .whitespaces).isEmpty {
                    insertAt -= 1
                }
                lines.insert(contentsOf: newBlockLines, at: insertAt)
            }
        } else {
            // No `proxies:` section at all — append one cleanly
            if let last = lines.last, !last.trimmingCharacters(in: .whitespaces).isEmpty {
                lines.append("")
            }
            lines.append("proxies:")
            lines.append(contentsOf: newBlockLines)
        }

        // 2. Insert new names into targetGroupName (if static), else fallback to first static `select` group
        if !insertNames(insertedNames, intoGroupNamed: targetGroupName, lines: &lines) {
            _ = insertNamesIntoFirstStaticSelectGroup(insertedNames, lines: &lines)
        }

        return (lines.joined(separator: newline), insertedNames)
    }

    private static func uniqueName(base: String, used: inout Set<String>) -> String {
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidateBase = trimmed.isEmpty ? "Node" : trimmed
        if !used.contains(candidateBase) {
            used.insert(candidateBase)
            return candidateBase
        }
        var idx = 2
        while used.contains("\(candidateBase) (\(idx))") {
            idx += 1
        }
        let unique = "\(candidateBase) (\(idx))"
        used.insert(unique)
        return unique
    }

    private struct GroupLineSpan {
        let name: String
        let type: String
        let startIdx: Int
        let endIdx: Int
        let includeAll: Bool
        let proxiesKeyIdx: Int?
        let proxiesInline: Bool
        let proxiesListEndIdx: Int?
    }

    private static func scanProxyGroups(in lines: [String]) -> [GroupLineSpan] {
        var inGroups = false
        var groupStart: Int? = nil
        var groupIndent: Int? = nil
        var spans: [GroupLineSpan] = []

        func finalize(endIdx: Int) {
            guard let start = groupStart else { return }
            groupStart = nil
            var gName = ""
            var gType = "select"
            var includeAll = false
            var pKeyIdx: Int? = nil
            var pInline = false
            var pEndIdx: Int? = nil
            var pIndent = 0
            var inPList = false

            for i in start..<endIdx {
                let s = stripInlineComment(lines[i])
                let t = s.trimmingCharacters(in: .whitespaces)
                if t.isEmpty || t.hasPrefix("#") { continue }
                let ind = leadingSpaces(s)
                let content = (i == start && t.hasPrefix("- "))
                    ? String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                    : t

                if i == start && content.hasPrefix("{") && content.hasSuffix("}") {
                    if let map = parseFlowValue(content) as? [String: Any] {
                        gName = stringValue(map["name"]) ?? ""
                        gType = (stringValue(map["type"]) ?? "select").lowercased()
                        includeAll = (boolValue(map["include-all"]) == true) || (boolValue(map["include-all-proxies"]) == true)
                        if map["proxies"] != nil {
                            pKeyIdx = i
                            pInline = true
                            pEndIdx = i
                        }
                    }
                    break
                }

                if inPList {
                    if content == "-" || content.hasPrefix("- ") {
                        pEndIdx = i + 1
                        continue
                    } else if ind <= pIndent {
                        inPList = false
                    }
                }

                if let (k, v) = splitKeyValue(content) {
                    let uv = unquoteScalar(v)
                    if k == "name" { gName = uv }
                    else if k == "type" { gType = uv.lowercased() }
                    else if (k == "include-all" || k == "include-all-proxies") && uv.lowercased() == "true" {
                        includeAll = true
                    } else if k == "proxies" {
                        pKeyIdx = i
                        pIndent = ind
                        let vt = v.trimmingCharacters(in: .whitespaces)
                        if vt.hasPrefix("[") && vt.hasSuffix("]") {
                            pInline = true
                            pEndIdx = i
                            inPList = false
                        } else {
                            pInline = false
                            inPList = true
                            pEndIdx = i + 1
                        }
                    }
                }
            }

            if !gName.isEmpty {
                spans.append(GroupLineSpan(
                    name: gName,
                    type: gType,
                    startIdx: start,
                    endIdx: endIdx,
                    includeAll: includeAll,
                    proxiesKeyIdx: pKeyIdx,
                    proxiesInline: pInline,
                    proxiesListEndIdx: pEndIdx
                ))
            }
        }

        for i in lines.indices {
            let s = stripInlineComment(lines[i])
            let t = s.trimmingCharacters(in: .whitespaces)
            if t.isEmpty || t.hasPrefix("#") { continue }
            let ind = leadingSpaces(s)
            if ind == 0 && !t.hasPrefix("-") {
                if inGroups {
                    finalize(endIdx: i)
                    inGroups = false
                }
                if t.hasPrefix("proxy-groups:") {
                    inGroups = true
                    groupIndent = nil
                }
                continue
            }
            guard inGroups else { continue }
            let isDash = t == "-" || t.hasPrefix("- ")
            if isDash && (groupIndent == nil || ind <= groupIndent!) {
                finalize(endIdx: i)
                groupIndent = ind
                groupStart = i
            }
        }
        if inGroups {
            finalize(endIdx: lines.count)
        }
        return spans
    }

    private static func insertNames(_ names: [String], intoGroupNamed targetName: String?, lines: inout [String]) -> Bool {
        guard let targetName, !targetName.isEmpty else { return false }
        let spans = scanProxyGroups(in: lines)
        guard let span = spans.first(where: { $0.name == targetName }) else { return false }
        if span.includeAll { return false }
        return applyNamesToGroupSpan(names, span: span, lines: &lines)
    }

    private static func insertNamesIntoFirstStaticSelectGroup(_ names: [String], lines: inout [String]) -> Bool {
        let spans = scanProxyGroups(in: lines)
        guard let span = spans.first(where: { $0.type == "select" && !$0.includeAll }) else {
            return false
        }
        return applyNamesToGroupSpan(names, span: span, lines: &lines)
    }

    private static func applyNamesToGroupSpan(_ names: [String], span: GroupLineSpan, lines: inout [String]) -> Bool {
        guard let pKeyIdx = span.proxiesKeyIdx else { return false }

        if span.proxiesInline {
            let line = lines[pKeyIdx]
            guard let closeBracket = line.lastIndex(of: "]"),
                  let openBracket = line[..<closeBracket].lastIndex(of: "[") else {
                return false
            }
            let existingInner = String(line[line.index(after: openBracket)..<closeBracket])
                .trimmingCharacters(in: .whitespaces)
            let additions = names.map { yamlQuoteString($0) }.joined(separator: ", ")
            let newInner = existingInner.isEmpty ? additions : "\(existingInner), \(additions)"
            lines[pKeyIdx] = String(line[...openBracket]) + newInner + String(line[closeBracket...])
            return true
        }

        // Determine indentation of existing list items under `proxies:`
        let keyIndent = leadingSpaces(lines[pKeyIdx])
        var itemIndent = keyIndent + 2
        if let end = span.proxiesListEndIdx, end > pKeyIdx + 1 {
            for j in (pKeyIdx + 1)..<end {
                let t = lines[j].trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("- ") {
                    itemIndent = leadingSpaces(lines[j])
                    break
                }
            }
        }
        let pad = String(repeating: " ", count: itemIndent)
        let newLines = names.map { "\(pad)- \(yamlQuoteString($0))" }
        let insertAt = span.proxiesListEndIdx ?? (pKeyIdx + 1)
        lines.insert(contentsOf: newLines, at: insertAt)
        return true
    }

    // MARK: - Helpers

    private static func formatHostForURI(_ server: String) -> String {
        if server.contains(":") && !server.hasPrefix("[") {
            return "[\(server)]"
        }
        return server
    }

    private static func splitHostPort(_ hostPort: String) -> (String, Int) {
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

    private static func encodeBase64URLNoPad(_ string: String) -> String {
        Data(string.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func decodeFlexibleBase64(_ input: String) -> String? {
        var compact = input
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        guard compact.count >= 4 else { return nil }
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

    private static func percentEncodeFragment(_ s: String) -> String {
        var allowed = CharacterSet.urlFragmentAllowed
        allowed.remove(charactersIn: "#")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    private static func percentEncodeUserInfo(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    private static func percentEncodeQueryValue(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    private static func buildQuery(_ items: [(String, String)]) -> String {
        items.map { "\($0.0)=\(percentEncodeQueryValue($0.1))" }.joined(separator: "&")
    }

    private static func queryMap(_ comps: URLComponents) -> [String: String] {
        var map: [String: String] = [:]
        for item in comps.queryItems ?? [] {
            map[item.name.lowercased()] = item.value ?? ""
        }
        return map
    }

    private static func parseQueryDictionary(_ query: String) -> [String: String] {
        var map: [String: String] = [:]
        for part in query.split(separator: "&") {
            let kv = part.split(separator: "=", maxSplits: 1)
            guard !kv.isEmpty else { continue }
            let key = String(kv[0]).lowercased()
            let rawVal = kv.count > 1 ? String(kv[1]) : ""
            let val = rawVal.removingPercentEncoding ?? rawVal
            map[key] = val
        }
        return map
    }

    private static func isTruthyFlag(_ v: String?) -> Bool {
        guard let v = v?.lowercased() else { return false }
        return v == "1" || v == "true" || v == "yes"
    }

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

    private static func splitKeyValue(_ text: String) -> (String, String)? {
        var inSingle = false
        var inDouble = false
        var prev: Character = " "
        var idx = text.startIndex
        while idx < text.endIndex {
            let ch = text[idx]
            if ch == "'" && !inDouble { inSingle.toggle() }
            else if ch == "\"" && !inSingle && prev != "\\" { inDouble.toggle() }
            else if ch == ":" && !inSingle && !inDouble {
                let nextIdx = text.index(after: idx)
                if nextIdx == text.endIndex || text[nextIdx] == " " || text[nextIdx] == "\t" {
                    let key = unquoteScalar(String(text[..<idx]).trimmingCharacters(in: .whitespaces))
                    let val = String(text[nextIdx...]).trimmingCharacters(in: .whitespaces)
                    return key.isEmpty ? nil : (key, val)
                }
            }
            prev = ch
            idx = text.index(after: idx)
        }
        return nil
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

    private static func parseFlowValue(_ raw: String) -> Any {
        let t = raw.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("{") && t.hasSuffix("}") {
            let inner = String(t.dropFirst().dropLast())
            var map: [String: Any] = [:]
            for piece in splitTopLevel(inner) {
                if let (k, v) = splitKeyValue(piece.trimmingCharacters(in: .whitespaces)) {
                    map[k] = parseFlowOrScalar(v)
                }
            }
            return map
        }
        if t.hasPrefix("[") && t.hasSuffix("]") {
            let inner = String(t.dropFirst().dropLast())
            return splitTopLevel(inner).map { parseFlowOrScalar($0.trimmingCharacters(in: .whitespaces)) }
        }
        return parseScalar(t)
    }

    private static func parseFlowOrScalar(_ raw: String) -> Any {
        let t = raw.trimmingCharacters(in: .whitespaces)
        if (t.hasPrefix("{") && t.hasSuffix("}")) || (t.hasPrefix("[") && t.hasSuffix("]")) {
            return parseFlowValue(t)
        }
        return parseScalar(t)
    }

    private static func parseScalar(_ raw: String) -> Any {
        let t = raw.trimmingCharacters(in: .whitespaces)
        if (t.hasPrefix("\"") && t.hasSuffix("\"")) || (t.hasPrefix("'") && t.hasSuffix("'")) {
            return unquoteScalar(t)
        }
        let lower = t.lowercased()
        if lower == "true" { return true }
        if lower == "false" { return false }
        if lower == "null" || lower == "~" { return "" }
        if let i = Int(t) { return i }
        return t
    }

    private static func unquoteScalar(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.count >= 2 && t.hasPrefix("\"") && t.hasSuffix("\"") {
            return String(t.dropFirst().dropLast())
                .replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\\\", with: "\\")
        }
        if t.count >= 2 && t.hasPrefix("'") && t.hasSuffix("'") {
            return String(t.dropFirst().dropLast())
                .replacingOccurrences(of: "''", with: "'")
        }
        return t
    }

    private static func stringValue(_ v: Any?) -> String? {
        guard let v else { return nil }
        if let s = v as? String { return s }
        if let b = v as? Bool { return b ? "true" : "false" }
        if let num = v as? NSNumber {
            if CFGetTypeID(num) == CFBooleanGetTypeID() { return num.boolValue ? "true" : "false" }
            return num.stringValue
        }
        if let i = v as? Int { return String(i) }
        return nil
    }

    private static func intValue(_ v: Any?) -> Int? {
        guard let v else { return nil }
        if let i = v as? Int { return i }
        if let num = v as? NSNumber {
            if CFGetTypeID(num) == CFBooleanGetTypeID() { return nil }
            return num.intValue
        }
        if let s = v as? String { return Int(s.trimmingCharacters(in: .whitespaces)) }
        return nil
    }

    private static func boolValue(_ v: Any?) -> Bool? {
        guard let v else { return nil }
        if let b = v as? Bool { return b }
        if let num = v as? NSNumber {
            if CFGetTypeID(num) == CFBooleanGetTypeID() { return num.boolValue }
        }
        if let s = v as? String {
            let l = s.lowercased()
            if l == "true" || l == "1" || l == "yes" { return true }
            if l == "false" || l == "0" || l == "no" { return false }
        }
        return nil
    }

    private static func mapValue(_ v: Any?) -> [String: Any]? {
        v as? [String: Any]
    }

    private static func listOfStrings(_ v: Any?) -> [String]? {
        if let list = v as? [Any] {
            return list.compactMap { stringValue($0) }
        }
        if let list = v as? [String] {
            return list
        }
        return nil
    }
}

// MARK: - QR Code Renderer (CoreImage + Pure-Swift ISO/IEC 18004 CPU Fallback)

enum ProxyQRCodeRenderer {
    private static let ciContext = CIContext()

    static func renderNSImage(text: String, dimension: CGFloat = 240) -> NSImage? {
        guard let data = text.data(using: .utf8), !data.isEmpty else { return nil }
        if let ciImage = renderWithCoreImage(data: data, dimension: dimension) {
            return ciImage
        }
        return renderWithPureSwift(bytes: Array(data), dimension: dimension)
    }

    private static func renderWithCoreImage(data: Data, dimension: CGFloat) -> NSImage? {
        for level in ["M", "L"] {
            guard let filter = CIFilter(name: "CIQRCodeGenerator") else { continue }
            filter.setValue(data, forKey: "inputMessage")
            filter.setValue(level, forKey: "inputCorrectionLevel")
            guard let output = filter.outputImage else { continue }
            let extent = output.extent
            guard extent.width > 0 && extent.height > 0 else { continue }

            let quietZoneModules = 4
            let modules = Int(extent.width.rounded())
            let totalModules = modules + quietZoneModules * 2
            let scale = max(1, Int(floor(dimension / CGFloat(totalModules))))
            let finalPx = totalModules * scale

            let scaledCI = output.transformed(by: CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale)))
            guard let cgQR = ciContext.createCGImage(scaledCI, from: scaledCI.extent) else { continue }

            let colorSpace = CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(
                data: nil,
                width: finalPx,
                height: finalPx,
                bitsPerComponent: 8,
                bytesPerRow: finalPx * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { continue }

            ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: finalPx, height: finalPx))
            ctx.interpolationQuality = .none
            let qrRect = CGRect(
                x: quietZoneModules * scale,
                y: quietZoneModules * scale,
                width: modules * scale,
                height: modules * scale
            )
            ctx.draw(cgQR, in: qrRect)
            guard let finalCG = ctx.makeImage() else { continue }
            return NSImage(cgImage: finalCG, size: NSSize(width: finalPx, height: finalPx))
        }
        return nil
    }

    // Pure-Swift ISO/IEC 18004 Byte-mode QR encoder (v1..v40, ECC M/L) rendered on CPU CGContext.
    // Ensures scannable QR codes even in headless/sandbox environments where Metal/CoreImage GPU is unavailable.
    static func encodeMatrix(bytes: [UInt8]) -> (size: Int, modules: [Bool])? {
        guard !bytes.isEmpty else { return nil }
        for isLow in [false, true] {
            guard let version = selectVersion(byteCount: bytes.count, isLow: isLow) else { continue }
            return buildMatrix(payload: bytes, version: version, isLow: isLow)
        }
        return nil
    }

    private static func renderWithPureSwift(bytes: [UInt8], dimension: CGFloat) -> NSImage? {
        guard let matrix = encodeMatrix(bytes: bytes) else { return nil }
        let quietZone = 4
        let totalModules = matrix.size + quietZone * 2
        let scale = max(1, Int(floor(dimension / CGFloat(totalModules))))
        let finalPx = totalModules * scale

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: finalPx,
            height: finalPx,
            bitsPerComponent: 8,
            bytesPerRow: finalPx * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: finalPx, height: finalPx))
        ctx.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        for row in 0..<matrix.size {
            for col in 0..<matrix.size where matrix.modules[row * matrix.size + col] {
                let x = (col + quietZone) * scale
                // CoreGraphics origin is bottom-left; flip y so row 0 is at the top.
                let y = (totalModules - 1 - (row + quietZone)) * scale
                ctx.fill(CGRect(x: x, y: y, width: scale, height: scale))
            }
        }
        guard let cgImage = ctx.makeImage() else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: finalPx, height: finalPx))
    }

    private static let ecCodewordsPerBlockL: [Int] = [
        7, 10, 15, 20, 26, 18, 20, 24, 30, 18,
        20, 24, 26, 30, 22, 24, 28, 30, 28, 28,
        28, 28, 30, 30, 26, 28, 30, 30, 30, 30,
        30, 30, 30, 30, 30, 30, 30, 30, 30, 30,
    ]
    private static let ecCodewordsPerBlockM: [Int] = [
        10, 16, 26, 18, 24, 16, 18, 22, 22, 26,
        30, 22, 22, 24, 24, 28, 28, 26, 26, 26,
        26, 28, 28, 28, 28, 28, 28, 28, 28, 28,
        28, 28, 28, 28, 28, 28, 28, 28, 28, 28,
    ]
    private static let numEcBlocksL: [Int] = [
        1, 1, 1, 1, 1, 2, 2, 2, 2, 4,
        4, 4, 4, 4, 6, 6, 6, 6, 7, 8,
        8, 9, 9, 10, 12, 12, 12, 13, 14, 15,
        16, 17, 18, 19, 19, 20, 21, 22, 24, 25,
    ]
    private static let numEcBlocksM: [Int] = [
        1, 1, 1, 2, 2, 4, 4, 4, 5, 5,
        5, 8, 9, 9, 10, 10, 11, 13, 14, 16,
        17, 17, 18, 20, 21, 23, 25, 26, 28, 29,
        31, 33, 35, 37, 38, 40, 43, 45, 47, 49,
    ]

    private static func numRawDataModules(_ version: Int) -> Int {
        var result = (16 * version + 128) * version + 64
        if version >= 2 {
            let numAlign = version / 7 + 2
            result -= (25 * numAlign - 10) * numAlign - 55
            if version >= 7 { result -= 36 }
        }
        return result
    }

    private static func numDataCodewords(_ version: Int, isLow: Bool) -> Int {
        let total = numRawDataModules(version) / 8
        let ec = isLow ? ecCodewordsPerBlockL[version - 1] : ecCodewordsPerBlockM[version - 1]
        let blocks = isLow ? numEcBlocksL[version - 1] : numEcBlocksM[version - 1]
        return total - ec * blocks
    }

    private static func selectVersion(byteCount: Int, isLow: Bool) -> Int? {
        for v in 1...40 {
            let capBits = numDataCodewords(v, isLow: isLow) * 8
            let countBits = v <= 9 ? 8 : 16
            if 4 + countBits + byteCount * 8 <= capBits {
                return v
            }
        }
        return nil
    }

    private static func rsMultiply(_ x: Int, _ y: Int) -> Int {
        var z = 0
        for i in stride(from: 7, through: 0, by: -1) {
            z = (z << 1) ^ ((z >> 7) * 0x11D)
            z ^= ((y >> i) & 1) * x
        }
        return z
    }

    private static func rsDivisor(_ degree: Int) -> [Int] {
        var result = Array(repeating: 0, count: degree)
        result[degree - 1] = 1
        var root = 1
        for _ in 0..<degree {
            for j in 0..<degree {
                result[j] = rsMultiply(result[j], root)
                if j + 1 < degree { result[j] ^= result[j + 1] }
            }
            root = rsMultiply(root, 0x02)
        }
        return result
    }

    private static func rsRemainder(_ data: [UInt8], divisor: [Int]) -> [UInt8] {
        var result = Array(repeating: 0, count: divisor.count)
        for byte in data {
            let factor = Int(byte) ^ result[0]
            result.removeFirst()
            result.append(0)
            for i in 0..<divisor.count {
                result[i] ^= rsMultiply(divisor[i], factor)
            }
        }
        return result.map { UInt8($0 & 0xFF) }
    }

    private static func alignmentPositions(_ version: Int) -> [Int] {
        if version == 1 { return [] }
        let numAlign = version / 7 + 2
        let step = version == 32 ? 26 : ((version * 4 + numAlign * 2 + 1) / (numAlign * 2 - 2)) * 2
        var result = Array(repeating: 0, count: numAlign)
        result[0] = 6
        var pos = version * 4 + 10
        for i in stride(from: numAlign - 1, through: 1, by: -1) {
            result[i] = pos
            pos -= step
        }
        return result
    }

    private static func buildMatrix(payload: [UInt8], version: Int, isLow: Bool) -> (size: Int, modules: [Bool]) {
        let size = version * 4 + 17
        let dataCapCodewords = numDataCodewords(version, isLow: isLow)
        let dataCapBits = dataCapCodewords * 8

        var bits: [Int] = []
        bits.reserveCapacity(dataCapBits)
        func appendBits(_ val: Int, _ len: Int) {
            for i in stride(from: len - 1, through: 0, by: -1) {
                bits.append((val >> i) & 1)
            }
        }
        appendBits(0x4, 4)
        appendBits(payload.count, version <= 9 ? 8 : 16)
        for b in payload { appendBits(Int(b), 8) }
        let term = min(4, max(0, dataCapBits - bits.count))
        appendBits(0, term)
        while bits.count % 8 != 0 { bits.append(0) }
        var toggle = false
        while bits.count < dataCapBits {
            appendBits(toggle ? 0x11 : 0xEC, 8)
            toggle.toggle()
        }
        var dataCW: [UInt8] = []
        dataCW.reserveCapacity(dataCapCodewords)
        for i in 0..<dataCapCodewords {
            var v = 0
            for b in 0..<8 { v = (v << 1) | bits[i * 8 + b] }
            dataCW.append(UInt8(v))
        }

        let numBlocks = isLow ? numEcBlocksL[version - 1] : numEcBlocksM[version - 1]
        let blockEccLen = isLow ? ecCodewordsPerBlockL[version - 1] : ecCodewordsPerBlockM[version - 1]
        let rawCW = numRawDataModules(version) / 8
        let numShortBlocks = numBlocks - rawCW % numBlocks
        let shortBlockLen = rawCW / numBlocks
        let div = rsDivisor(blockEccLen)

        var blocks: [[UInt8]] = []
        var offset = 0
        for i in 0..<numBlocks {
            let datLen = shortBlockLen - blockEccLen + (i < numShortBlocks ? 0 : 1)
            let dat = Array(dataCW[offset..<(offset + datLen)])
            offset += datLen
            let ecc = rsRemainder(dat, divisor: div)
            blocks.append(dat + ecc)
        }

        var allCW: [UInt8] = []
        allCW.reserveCapacity(rawCW)
        let maxDataLen = shortBlockLen - blockEccLen + 1
        for i in 0..<maxDataLen {
            for j in 0..<numBlocks {
                let datLen = shortBlockLen - blockEccLen + (j < numShortBlocks ? 0 : 1)
                if i < datLen { allCW.append(blocks[j][i]) }
            }
        }
        for i in 0..<blockEccLen {
            for j in 0..<numBlocks {
                let datLen = shortBlockLen - blockEccLen + (j < numShortBlocks ? 0 : 1)
                allCW.append(blocks[j][datLen + i])
            }
        }

        var modules = Array(repeating: false, count: size * size)
        var isFunc = Array(repeating: false, count: size * size)
        func setFunc(_ x: Int, _ y: Int, _ dark: Bool) {
            let idx = y * size + x
            modules[idx] = dark
            isFunc[idx] = true
        }
        for i in 0..<size {
            setFunc(6, i, i % 2 == 0)
            setFunc(i, 6, i % 2 == 0)
        }
        func drawFinder(_ cx: Int, _ cy: Int) {
            for dy in -4...4 {
                for dx in -4...4 {
                    let xx = cx + dx
                    let yy = cy + dy
                    guard xx >= 0 && xx < size && yy >= 0 && yy < size else { continue }
                    let dist = max(abs(dx), abs(dy))
                    setFunc(xx, yy, dist != 2 && dist != 4)
                }
            }
        }
        drawFinder(3, 3)
        drawFinder(size - 4, 3)
        drawFinder(3, size - 4)

        let align = alignmentPositions(version)
        for i in 0..<align.count {
            for j in 0..<align.count {
                if (i == 0 && j == 0) || (i == 0 && j == align.count - 1) || (i == align.count - 1 && j == 0) {
                    continue
                }
                for dy in -2...2 {
                    for dx in -2...2 {
                        setFunc(align[i] + dx, align[j] + dy, max(abs(dx), abs(dy)) != 1)
                    }
                }
            }
        }
        for i in 0...5 { setFunc(8, i, false) }
        setFunc(8, 7, false)
        setFunc(8, 8, false)
        setFunc(7, 8, false)
        for i in 9..<15 { setFunc(14 - i, 8, false) }
        for i in 0..<8 { setFunc(size - 1 - i, 8, false) }
        for i in 8..<15 { setFunc(8, size - 15 + i, false) }
        setFunc(8, size - 8, true)

        if version >= 7 {
            var rem = version
            for _ in 0..<12 { rem = (rem << 1) ^ ((rem >> 11) * 0x1F25) }
            let vBits = (version << 12) | rem
            for i in 0..<18 {
                let dark = ((vBits >> i) & 1) != 0
                let a = size - 11 + (i % 3)
                let b = i / 3
                setFunc(a, b, dark)
                setFunc(b, a, dark)
            }
        }

        var bitIdx = 0
        let totalBits = allCW.count * 8
        var right = size - 1
        while right >= 1 {
            if right == 6 { right = 5 }
            for vert in 0..<size {
                for j in 0..<2 {
                    let x = right - j
                    let upward = ((right + 1) & 2) == 0
                    let y = upward ? size - 1 - vert : vert
                    let idx = y * size + x
                    if !isFunc[idx] && bitIdx < totalBits {
                        let byteVal = Int(allCW[bitIdx >> 3])
                        modules[idx] = ((byteVal >> (7 - (bitIdx & 7))) & 1) != 0
                        bitIdx += 1
                    }
                }
            }
            right -= 2
        }

        func applyMask(_ mods: inout [Bool], _ mask: Int) {
            for y in 0..<size {
                for x in 0..<size {
                    let idx = y * size + x
                    if isFunc[idx] { continue }
                    let inv: Bool
                    switch mask {
                    case 0: inv = (x + y) % 2 == 0
                    case 1: inv = y % 2 == 0
                    case 2: inv = x % 3 == 0
                    case 3: inv = (x + y) % 3 == 0
                    case 4: inv = (x / 3 + y / 2) % 2 == 0
                    case 5: inv = (x * y) % 2 + (x * y) % 3 == 0
                    case 6: inv = ((x * y) % 2 + (x * y) % 3) % 2 == 0
                    case 7: inv = ((x + y) % 2 + (x * y) % 3) % 2 == 0
                    default: inv = false
                    }
                    if inv { mods[idx].toggle() }
                }
            }
        }

        func drawFormat(_ mods: inout [Bool], _ mask: Int) {
            let levelBits = isLow ? 1 : 0
            let data = (levelBits << 3) | mask
            var rem = data
            for _ in 0..<10 { rem = (rem << 1) ^ ((rem >> 9) * 0x537) }
            let fBits = ((data << 10) | rem) ^ 0x5412
            func setM(_ x: Int, _ y: Int, _ d: Bool) { mods[y * size + x] = d }
            for i in 0...5 { setM(8, i, ((fBits >> i) & 1) != 0) }
            setM(8, 7, ((fBits >> 6) & 1) != 0)
            setM(8, 8, ((fBits >> 7) & 1) != 0)
            setM(7, 8, ((fBits >> 8) & 1) != 0)
            for i in 9..<15 { setM(14 - i, 8, ((fBits >> i) & 1) != 0) }
            for i in 0..<8 { setM(size - 1 - i, 8, ((fBits >> i) & 1) != 0) }
            for i in 8..<15 { setM(8, size - 15 + i, ((fBits >> i) & 1) != 0) }
            setM(8, size - 8, true)
        }

        func penaltyScore(_ mods: [Bool]) -> Int {
            var score = 0
            for y in 0..<size {
                var runColor = mods[y * size]
                var runLen = 1
                for x in 1..<size {
                    let c = mods[y * size + x]
                    if c == runColor {
                        runLen += 1
                        if runLen == 5 { score += 3 } else if runLen > 5 { score += 1 }
                    } else { runColor = c; runLen = 1 }
                }
            }
            for x in 0..<size {
                var runColor = mods[x]
                var runLen = 1
                for y in 1..<size {
                    let c = mods[y * size + x]
                    if c == runColor {
                        runLen += 1
                        if runLen == 5 { score += 3 } else if runLen > 5 { score += 1 }
                    } else { runColor = c; runLen = 1 }
                }
            }
            for y in 0..<(size - 1) {
                for x in 0..<(size - 1) {
                    let c = mods[y * size + x]
                    if c == mods[y * size + x + 1] && c == mods[(y + 1) * size + x] && c == mods[(y + 1) * size + x + 1] {
                        score += 3
                    }
                }
            }
            var dark = 0
            for m in mods where m { dark += 1 }
            let total = size * size
            let k = (abs(dark * 20 - total * 10) + total - 1) / total - 1
            if k > 0 { score += k * 10 }
            return score
        }

        var bestMask = 0
        var bestPenalty = Int.max
        for m in 0..<8 {
            var cand = modules
            applyMask(&cand, m)
            drawFormat(&cand, m)
            let p = penaltyScore(cand)
            if p < bestPenalty {
                bestPenalty = p
                bestMask = m
            }
        }
        applyMask(&modules, bestMask)
        drawFormat(&modules, bestMask)
        return (size, modules)
    }
}
