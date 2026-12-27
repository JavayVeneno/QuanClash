import Foundation

enum ProxyChainYAMLGenerator {
    static let defaultTestURL = "https://www.gstatic.com/generate_204"

    static func validate(
        chain: ProxyChainModel,
        knownNodes: [String: ProxyNodeItem],
        strictDNS: Bool
    ) -> [ChainValidationIssue] {
        var issues: [ChainValidationIssue] = []

        if chain.groupName.isEmpty {
            issues.append(ChainValidationIssue(
                severity: .error,
                side: .chain,
                nodeName: nil,
                message: "链式代理名称不能为空"
            ))
        }
        if chain.entryNodes.isEmpty {
            issues.append(ChainValidationIssue(
                severity: .error,
                side: .entry,
                nodeName: nil,
                message: "入口跳点为空，请从下方节点池拖入或添加至少 1 个中转节点"
            ))
        }
        if chain.exitNodes.isEmpty {
            issues.append(ChainValidationIssue(
                severity: .error,
                side: .exit,
                nodeName: nil,
                message: "落地跳点为空，请从下方节点池拖入或添加至少 1 个落地节点"
            ))
        }

        let entrySet = Set(chain.entryNodes)
        let exitSet = Set(chain.exitNodes)
        for dup in entrySet.intersection(exitSet).sorted() {
            issues.append(ChainValidationIssue(
                severity: .error,
                side: .exit,
                nodeName: dup,
                message: "节点「\(dup)」不能同时出现在入口与落地两侧"
            ))
        }

        for name in chain.entryNodes {
            if ProxyRegionMatcher.isBuiltinPolicy(name) {
                issues.append(ChainValidationIssue(
                    severity: .error,
                    side: .entry,
                    nodeName: name,
                    message: "入口不能使用内置策略「\(name)」"
                ))
                continue
            }
            if let node = knownNodes[name] {
                if node.isProvider {
                    issues.append(ChainValidationIssue(
                        severity: .error,
                        side: .entry,
                        nodeName: name,
                        message: "入口节点「\(name)」来自外部 Provider，暂不支持直接作为静态入口"
                    ))
                }
            } else if !knownNodes.isEmpty {
                issues.append(ChainValidationIssue(
                    severity: .error,
                    side: .entry,
                    nodeName: name,
                    message: "入口节点「\(name)」在当前配置中不存在"
                ))
            }
        }

        for name in chain.exitNodes {
            if ProxyRegionMatcher.isBuiltinPolicy(name) {
                issues.append(ChainValidationIssue(
                    severity: .error,
                    side: .exit,
                    nodeName: name,
                    message: "落地不能使用内置策略「\(name)」"
                ))
                continue
            }
            if let node = knownNodes[name] {
                if let dialer = node.existingDialer, !dialer.isEmpty {
                    issues.append(ChainValidationIssue(
                        severity: .error,
                        side: .exit,
                        nodeName: name,
                        message: "落地节点「\(name)」已配置 dialer-proxy「\(dialer)」，无法二次嵌套"
                    ))
                }
                if node.isQuic, chain.entryNodes.contains(where: { knownNodes[$0]?.isQuic == true }) {
                    issues.append(ChainValidationIssue(
                        severity: .warning,
                        side: .exit,
                        nodeName: name,
                        message: "检测到 QUIC-over-QUIC（\(node.protocolName)），可能增加握手延迟或丢包"
                    ))
                }
                if node.isQuic, chain.entryNodes.contains(where: { knownNodes[$0]?.supportsUdp == false }) {
                    issues.append(ChainValidationIssue(
                        severity: .warning,
                        side: .entry,
                        nodeName: name,
                        message: "落地节点「\(name)」基于 QUIC，但存在未开启 UDP 的入口节点"
                    ))
                }
            } else if !knownNodes.isEmpty {
                issues.append(ChainValidationIssue(
                    severity: .error,
                    side: .exit,
                    nodeName: name,
                    message: "落地节点「\(name)」在当前配置中不存在"
                ))
            }
        }

        if chain.failurePolicy == .directFallback && strictDNS {
            issues.append(ChainValidationIssue(
                severity: .warning,
                side: .chain,
                nodeName: nil,
                message: "已选择「直连回退」且当前处于严格防泄漏 DNS 模式，链路中断时可能暴露真实 IP"
            ))
        }

        return issues
    }

    /// Generates a human-readable YAML preview snippet for a single chain (matches `lib/common/proxy_chain.dart`).
    static func render(chain: ProxyChainModel) -> String {
        let isSingleEntry = chain.entryNodes.count == 1
        let isSingleExitBlock = chain.exitNodes.count == 1 && chain.failurePolicy == .block
        let dialerTarget = isSingleEntry ? (chain.entryNodes.first ?? chain.entryGroupName) : chain.entryGroupName
        let dialerEsc = escape(dialerTarget)

        var lines: [String] = [
            "# QuanClash ProxyChain · \(chain.groupName)",
            "proxies:"
        ]

        if chain.exitNodes.isEmpty {
            lines.append("  # 请至少添加 1 个落地节点")
        } else {
            for member in chain.exitNodes {
                let copyName = escape(chain.exitCopyName(for: member))
                lines.append("  - name: \"\(copyName)\"")
                lines.append("    # cloned from \(member)")
                lines.append("    dialer-proxy: \"\(dialerEsc)\"")
            }
        }

        if !isSingleEntry || !isSingleExitBlock {
            lines.append("")
            lines.append("proxy-groups:")
        }

        if !isSingleEntry && !chain.entryNodes.isEmpty {
            let entryGroup = escape(chain.entryGroupName)
            let entryList = chain.entryNodes.map { "\"\(escape($0))\"" }.joined(separator: ", ")
            let entryType = chain.entryStrategy == .urlTest ? "url-test" : "fallback"
            lines.append("  - name: \"\(entryGroup)\"")
            lines.append("    type: \(entryType)")
            lines.append("    hidden: true")
            lines.append("    url: \"\(defaultTestURL)\"")
            lines.append("    interval: \(chain.intervalSeconds)")
            if chain.entryStrategy == .urlTest {
                lines.append("    tolerance: \(chain.toleranceMs)")
            }
            lines.append("    proxies: [\(entryList)]")
        }

        if !isSingleExitBlock && !chain.exitNodes.isEmpty {
            let exitGroup = escape(chain.groupName)
            var exitRefs = chain.exitNodes.map { "\"\(escape(chain.exitCopyName(for: $0)))\"" }
            if chain.failurePolicy == .directFallback {
                exitRefs.append(contentsOf: chain.exitNodes.map { "\"\(escape($0))\"" })
            }
            let exitType = chain.exitStrategy == .select ? "select" : "fallback"
            lines.append("  - name: \"\(exitGroup)\"")
            lines.append("    type: \(exitType)")
            if chain.exitStrategy != .select {
                lines.append("    url: \"\(defaultTestURL)\"")
                lines.append("    interval: \(chain.intervalSeconds)")
            }
            lines.append("    proxies: [\(exitRefs.joined(separator: ", "))]")
        }

        return lines.joined(separator: "\n")
    }

    /// Merges active ProxyChains and sanitizes top-level runtime settings (`mixed-port`,
    /// zeroing conflicting legacy `port`/`socks-port`/`redir-port`/`tproxy-port`, `mode`,
    /// `find-process-mode`, and injecting a working anti-leak `dns:` section when absent)
    /// so `QuanClashCore` parses, routes egress cleanly, and prevents DNS leaks on macOS.
    static func prepareRuntimeYAML(
        baseYAML: String,
        chains: [ProxyChainModel],
        mixedPort: Int = 7890,
        outboundMode: OutboundMode = .rule,
        enableDefaultDNS: Bool = true,
        dnsSecurityMode: DNSSecurityMode = .proxyOnly
    ) -> String {
        let merged = mergeIntoBaseYAML(baseYAML: baseYAML, chains: chains)
        let cleaned = merged.replacingOccurrences(of: "\u{FEFF}", with: "")
        let rawLines = cleaned.components(separatedBy: .newlines)

        let overrideKeys: Set<String> = [
            "port",
            "socks-port",
            "redir-port",
            "tproxy-port",
            "mixed-port",
            "allow-lan",
            "mode",
            "log-level",
            "unified-delay",
            "find-process-mode",
            "external-controller",
            "external-ui",
            "external-ui-url",
        ]

        var filteredLines: [String] = []
        var hasTopLevelDNS = false
        var hasTopLevelProfile = false
        var hasTopLevelSniffer = false
        var skipIndentedBlock = false

        for line in rawLines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let indent = leadingSpaces(line)

            if skipIndentedBlock {
                if trimmed.isEmpty || trimmed.hasPrefix("#") || indent > 0 {
                    continue
                }
                skipIndentedBlock = false
            }

            if indent == 0 && !trimmed.isEmpty && !trimmed.hasPrefix("#") && !trimmed.hasPrefix("-") {
                if let colon = trimmed.firstIndex(of: ":") {
                    let key = unquote(String(trimmed[..<colon]).trimmingCharacters(in: .whitespaces)).lowercased()
                    if key == "dns" {
                        if enableDefaultDNS {
                            let rest = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                            if rest.isEmpty {
                                skipIndentedBlock = true
                            }
                            continue
                        }
                        hasTopLevelDNS = true
                    } else if key == "profile" {
                        hasTopLevelProfile = true
                    } else if key == "sniffer" {
                        hasTopLevelSniffer = true
                    }
                    if overrideKeys.contains(key) {
                        let rest = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                        if rest.isEmpty {
                            skipIndentedBlock = true
                        }
                        continue
                    }
                }
            }
            filteredLines.append(line)
        }

        let header: [String] = [
            "mixed-port: \(mixedPort)",
            "port: 0",
            "socks-port: 0",
            "redir-port: 0",
            "tproxy-port: 0",
            "allow-lan: false",
            "mode: \(outboundMode.rawValue)",
            "log-level: warning",
            "unified-delay: true",
            "find-process-mode: always",
            "external-controller: \"\"",
            "external-ui: \"\"",
        ]

        var outputLines = header + filteredLines

        if !hasTopLevelProfile {
            outputLines.append(contentsOf: [
                "",
                "profile:",
                "  store-selected: false",
                "  store-fake-ip: false",
            ])
        }

        if !hasTopLevelSniffer {
            outputLines.append(contentsOf: [
                "",
                "sniffer:",
                "  enable: true",
                "  parse-pure-ip: true",
                "  override-destination: true",
                "  sniff:",
                "    HTTP:",
                "      ports: [80, 8080-8880]",
                "      override-destination: true",
                "    TLS:",
                "      ports: [443, 8443]",
                "    QUIC:",
                "      ports: [443, 8443]",
            ])
        }

        if enableDefaultDNS && !hasTopLevelDNS {
            let fakeIPFilter: [String] = [
                "  fake-ip-filter:",
                "    - \"*.lan\"",
                "    - \"*.local\"",
                "    - \"localhost.ptlogin2.qq.com\"",
                "    - \"time.*.com\"",
                "    - \"ntp.*.com\"",
                "    - \"captive.apple.com\"",
                "    - \"+.stun.*.*\"",
                "    - \"+.stun.*.*.*\"",
            ]
            if dnsSecurityMode == .proxyOnly {
                outputLines.append(contentsOf: [
                    "",
                    "dns:",
                    "  enable: true",
                    "  ipv6: false",
                    "  enhanced-mode: fake-ip",
                    "  fake-ip-range: 198.18.0.1/16",
                    "  respect-rules: true",
                ] + fakeIPFilter + [
                    "  default-nameserver:",
                    "    - 223.5.5.5",
                    "    - 119.29.29.29",
                    "  proxy-server-nameserver:",
                    "    - https://223.5.5.5/dns-query",
                    "    - https://1.12.12.12/dns-query",
                    "    - 223.5.5.5",
                    "  direct-nameserver:",
                    "    - https://223.5.5.5/dns-query",
                    "    - https://1.12.12.12/dns-query",
                    "    - 223.5.5.5",
                    "  nameserver-policy:",
                    "    \"geosite:cn,private\":",
                    "      - https://223.5.5.5/dns-query",
                    "      - https://1.12.12.12/dns-query",
                    "  nameserver:",
                    "    - https://1.1.1.1/dns-query",
                    "    - https://8.8.8.8/dns-query",
                ])
            } else {
                outputLines.append(contentsOf: [
                    "",
                    "dns:",
                    "  enable: true",
                    "  ipv6: false",
                    "  enhanced-mode: fake-ip",
                    "  fake-ip-range: 198.18.0.1/16",
                ] + fakeIPFilter + [
                    "  default-nameserver:",
                    "    - 223.5.5.5",
                    "    - 119.29.29.29",
                    "  proxy-server-nameserver:",
                    "    - https://223.5.5.5/dns-query",
                    "    - https://1.12.12.12/dns-query",
                    "    - 223.5.5.5",
                    "  nameserver:",
                    "    - https://223.5.5.5/dns-query",
                    "    - https://1.12.12.12/dns-query",
                ])
            }
        }

        return outputLines.joined(separator: "\n")
    }

    /// Merges active ProxyChains directly into `baseYAML` without creating duplicate top-level
    /// `proxies:` / `proxy-groups:` keys, cloning each exit node's real proxy config with
    /// `dialer-proxy` injected so Mihomo parses and dials the multi-hop tunnel cleanly.
    static func mergeIntoBaseYAML(baseYAML: String, chains: [ProxyChainModel]) -> String {
        let validChains = chains.filter {
            $0.enabled && !$0.groupName.isEmpty && !$0.entryNodes.isEmpty && !$0.exitNodes.isEmpty
        }
        guard !validChains.isEmpty else { return baseYAML }

        var lines = baseYAML.components(separatedBy: .newlines)

        // 1. Index raw proxy definitions inside the top-level `proxies:` section
        let proxiesRange = findTopLevelSectionRange(in: lines, key: "proxies")
        let rawProxyEntries = proxiesRange.map { extractRawProxyBlocks(lines: lines, range: $0) } ?? [:]

        var appendedProxyLines: [String] = []
        var appendedGroupLines: [String] = []
        var activeChainGroupNames: [String] = []

        for chain in validChains {
            // Ensure every exit node exists in the base YAML before injecting this chain
            guard chain.exitNodes.allSatisfy({ rawProxyEntries[$0] != nil }) else { continue }

            let isSingleEntry = chain.entryNodes.count == 1
            let isSingleExitBlock = chain.exitNodes.count == 1 && chain.failurePolicy == .block
            let dialerTarget = isSingleEntry ? chain.entryNodes[0] : chain.entryGroupName

            if !isSingleEntry {
                let entryType = chain.entryStrategy == .urlTest ? "url-test" : "fallback"
                let entryMembers = chain.entryNodes.map { "\"\(escape($0))\"" }.joined(separator: ", ")
                appendedGroupLines.append("  - name: \"\(escape(chain.entryGroupName))\"")
                appendedGroupLines.append("    type: \(entryType)")
                appendedGroupLines.append("    hidden: true")
                appendedGroupLines.append("    url: \"\(defaultTestURL)\"")
                appendedGroupLines.append("    interval: \(max(30, chain.intervalSeconds))")
                if chain.entryStrategy == .urlTest {
                    appendedGroupLines.append("    tolerance: \(max(0, chain.toleranceMs))")
                }
                appendedGroupLines.append("    proxies: [\(entryMembers)]")
            }

            var exitCopyNames: [String] = []
            for member in chain.exitNodes {
                guard let rawBlock = rawProxyEntries[member] else { continue }
                let copyName = chain.exitCopyName(for: member)
                let cloned = cloneProxyBlock(rawBlock, newName: copyName, dialerProxy: dialerTarget)
                appendedProxyLines.append(contentsOf: cloned)
                exitCopyNames.append(copyName)
            }

            if !isSingleExitBlock {
                var exitMembers = exitCopyNames.map { "\"\(escape($0))\"" }
                if chain.failurePolicy == .directFallback {
                    exitMembers.append(contentsOf: chain.exitNodes.map { "\"\(escape($0))\"" })
                }
                let exitType = chain.exitStrategy == .select ? "select" : "fallback"
                appendedGroupLines.append("  - name: \"\(escape(chain.groupName))\"")
                appendedGroupLines.append("    type: \(exitType)")
                if chain.exitStrategy != .select {
                    appendedGroupLines.append("    url: \"\(defaultTestURL)\"")
                    appendedGroupLines.append("    interval: \(max(30, chain.intervalSeconds))")
                }
                appendedGroupLines.append("    proxies: [\(exitMembers.joined(separator: ", "))]")
            }

            activeChainGroupNames.append(chain.groupName)
        }

        guard !activeChainGroupNames.isEmpty else { return baseYAML }

        // Aggregate `链式代理` selector group
        let aggMembers = activeChainGroupNames.map { "\"\(escape($0))\"" }.joined(separator: ", ")
        appendedGroupLines.append("  - name: \"\(escape(chainAggregateGroupName))\"")
        appendedGroupLines.append("    type: select")
        appendedGroupLines.append("    proxies: [\(aggMembers)]")

        // 2. Inject chain names into existing `select` proxy-groups so Mihomo accepts selecting them
        if let groupsRange = findTopLevelSectionRange(in: lines, key: "proxy-groups") {
            let toInject = activeChainGroupNames + [chainAggregateGroupName]
            lines = injectChainsIntoSelectGroups(lines: lines, sectionRange: groupsRange, chainNames: toInject)
        }

        // 3. Re-locate `proxies:` and `proxy-groups:` after inline edits and insert from bottom to top
        // so earlier indices stay valid.
        let updatedProxiesRange = findTopLevelSectionRange(in: lines, key: "proxies")
        let updatedGroupsRange = findTopLevelSectionRange(in: lines, key: "proxy-groups")

        struct Insertion {
            let index: Int
            let lines: [String]
        }
        var insertions: [Insertion] = []

        if !appendedProxyLines.isEmpty {
            if let r = updatedProxiesRange {
                insertions.append(Insertion(index: r.upperBound, lines: appendedProxyLines))
            } else {
                insertions.append(Insertion(index: lines.count, lines: ["", "proxies:"] + appendedProxyLines))
            }
        }

        if !appendedGroupLines.isEmpty {
            if let r = updatedGroupsRange {
                insertions.append(Insertion(index: r.upperBound, lines: appendedGroupLines))
            } else {
                insertions.append(Insertion(index: lines.count, lines: ["", "proxy-groups:"] + appendedGroupLines))
            }
        }

        for ins in insertions.sorted(by: { $0.index > $1.index }) {
            lines.insert(contentsOf: ins.lines, at: ins.index)
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - YAML Section & Block Cloning Helpers

    private struct RawProxyBlock {
        let isInline: Bool
        let lines: [String]
    }

    private static func findTopLevelSectionRange(in lines: [String], key: String) -> Range<Int>? {
        let prefix = "\(key):"
        guard let startIdx = lines.firstIndex(where: { line in
            let t = line.trimmingCharacters(in: .whitespaces)
            return leadingSpaces(line) == 0 && (t == prefix || t.hasPrefix("\(prefix) "))
        }) else {
            return nil
        }

        var endIdx = startIdx + 1
        while endIdx < lines.count {
            let line = lines[endIdx]
            let t = line.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty && !t.hasPrefix("#") && leadingSpaces(line) == 0 && !t.hasPrefix("-") {
                break
            }
            endIdx += 1
        }
        // Trim trailing blank/comment lines out of the insertion boundary
        while endIdx > startIdx + 1 {
            let prev = lines[endIdx - 1].trimmingCharacters(in: .whitespaces)
            if prev.isEmpty {
                endIdx -= 1
            } else {
                break
            }
        }
        return (startIdx + 1)..<endIdx
    }

    private static func extractRawProxyBlocks(lines: [String], range: Range<Int>) -> [String: RawProxyBlock] {
        var result: [String: RawProxyBlock] = [:]
        var idx = range.lowerBound

        while idx < range.upperBound {
            let raw = lines[idx]
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                idx += 1
                continue
            }

            let isDashItem = trimmed == "-" || trimmed.hasPrefix("- ")
            if isDashItem {
                let itemIndent = leadingSpaces(raw)
                let rest = trimmed == "-"
                    ? ""
                    : String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if rest.hasPrefix("{") && rest.hasSuffix("}") {
                    if let name = extractNameFromInlineMapping(rest) {
                        result[name] = RawProxyBlock(isInline: true, lines: [raw])
                    }
                    idx += 1
                    continue
                }

                // Multi-line block proxy item (supports both `- name: ...` and bare `-\n    name: ...`)
                var blockLines = [raw]
                var cursor = idx + 1
                while cursor < range.upperBound {
                    let nextRaw = lines[cursor]
                    let nextTrimmed = nextRaw.trimmingCharacters(in: .whitespaces)
                    if nextTrimmed.isEmpty || nextTrimmed.hasPrefix("#") {
                        cursor += 1
                        continue
                    }
                    if leadingSpaces(nextRaw) <= itemIndent && (nextTrimmed == "-" || nextTrimmed.hasPrefix("- ")) {
                        break
                    }
                    blockLines.append(nextRaw)
                    cursor += 1
                }
                if let name = extractNameFromBlockLines(blockLines) {
                    result[name] = RawProxyBlock(isInline: false, lines: blockLines)
                }
                idx = cursor
            } else {
                idx += 1
            }
        }
        return result
    }

    private static func cloneProxyBlock(_ block: RawProxyBlock, newName: String, dialerProxy: String) -> [String] {
        let escapedName = escape(newName)
        let escapedDialer = escape(dialerProxy)

        if block.isInline, let first = block.lines.first {
            let trimmed = first.trimmingCharacters(in: .whitespaces)
            guard let braceStart = trimmed.firstIndex(of: "{"),
                  let braceEnd = trimmed.lastIndex(of: "}"),
                  braceStart < braceEnd else {
                return []
            }
            let inner = String(trimmed[trimmed.index(after: braceStart)..<braceEnd])
            let pairs = splitTopLevelInline(inner)
            var rebuilt: [String] = []
            var replacedName = false
            var replacedDialer = false

            for piece in pairs {
                let p = piece.trimmingCharacters(in: .whitespaces)
                guard !p.isEmpty else { continue }
                if let colon = p.firstIndex(of: ":") {
                    let k = unquote(String(p[..<colon]).trimmingCharacters(in: .whitespaces))
                    if k == "name" {
                        rebuilt.append("name: \"\(escapedName)\"")
                        replacedName = true
                        continue
                    } else if k == "dialer-proxy" {
                        rebuilt.append("dialer-proxy: \"\(escapedDialer)\"")
                        replacedDialer = true
                        continue
                    }
                }
                rebuilt.append(p)
            }
            if !replacedName {
                rebuilt.insert("name: \"\(escapedName)\"", at: 0)
            }
            if !replacedDialer {
                rebuilt.append("dialer-proxy: \"\(escapedDialer)\"")
            }
            return ["  - { \(rebuilt.joined(separator: ", ")) }"]
        }

        // Block-style proxy item (handles both `- name: ...` and bare `-\n    name: ...`)
        var out: [String] = []
        var replacedName = false
        var replacedDialer = false
        let baseIndent = block.lines.first.map(leadingSpaces) ?? 2
        let detectedFieldIndent: Int = {
            if block.lines.count > 1 {
                let secondIndent = leadingSpaces(block.lines[1])
                if secondIndent > baseIndent { return secondIndent }
            }
            return baseIndent + 2
        }()
        let fieldIndent = String(repeating: " ", count: detectedFieldIndent)

        for (i, line) in block.lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if i == 0 && trimmed == "-" {
                out.append(line)
                continue
            }
            let stripped = (i == 0 && trimmed.hasPrefix("- "))
                ? String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                : trimmed
            let lineIndent = (i == 0 && trimmed.hasPrefix("- ")) ? detectedFieldIndent : leadingSpaces(line)

            if lineIndent <= detectedFieldIndent, let colon = stripped.firstIndex(of: ":") {
                let key = unquote(String(stripped[..<colon]).trimmingCharacters(in: .whitespaces))
                if key == "name" {
                    let prefix = (i == 0 && trimmed.hasPrefix("- ")) ? "\(String(repeating: " ", count: baseIndent))- " : fieldIndent
                    out.append("\(prefix)name: \"\(escapedName)\"")
                    replacedName = true
                    continue
                } else if key == "dialer-proxy" {
                    let prefix = (i == 0 && trimmed.hasPrefix("- ")) ? "\(String(repeating: " ", count: baseIndent))- " : fieldIndent
                    out.append("\(prefix)dialer-proxy: \"\(escapedDialer)\"")
                    replacedDialer = true
                    continue
                }
            }
            out.append(line)
        }
        if !replacedName {
            out.insert("\(fieldIndent)name: \"\(escapedName)\"", at: min(1, out.count))
        }
        if !replacedDialer {
            out.append("\(fieldIndent)dialer-proxy: \"\(escapedDialer)\"")
        }
        return out
    }

    private static func injectChainsIntoSelectGroups(
        lines: [String],
        sectionRange: Range<Int>,
        chainNames: [String]
    ) -> [String] {
        var result = lines
        var seenChains = Set<String>()
        let uniqueChains = chainNames.filter { seenChains.insert($0).inserted }
        guard !uniqueChains.isEmpty else { return result }

        // Scan group blocks inside `proxy-groups:` from bottom to top so insertions preserve indices
        var groupRanges: [Range<Int>] = []
        var idx = sectionRange.lowerBound
        var groupItemIndent: Int? = nil
        while idx < sectionRange.upperBound {
            let line = result[idx]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let isDash = trimmed == "-" || trimmed.hasPrefix("- ")
            if isDash && (groupItemIndent == nil || leadingSpaces(line) <= groupItemIndent!) {
                let start = idx
                let indent = leadingSpaces(line)
                if groupItemIndent == nil { groupItemIndent = indent }
                var end = idx + 1
                while end < sectionRange.upperBound {
                    let next = result[end]
                    let nextTrimmed = next.trimmingCharacters(in: .whitespaces)
                    if !nextTrimmed.isEmpty && !nextTrimmed.hasPrefix("#")
                        && leadingSpaces(next) <= indent && (nextTrimmed == "-" || nextTrimmed.hasPrefix("- ")) {
                        break
                    }
                    end += 1
                }
                groupRanges.append(start..<end)
                idx = end
            } else {
                idx += 1
            }
        }

        for range in groupRanges.reversed() {
            let firstTrimmed = result[range.lowerBound].trimmingCharacters(in: .whitespaces)
            let rest = firstTrimmed == "-"
                ? ""
                : String(firstTrimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)

            // Handle single-line inline group `{ name: "...", type: select, proxies: [...] }`
            if range.count == 1 && rest.hasPrefix("{") && rest.hasSuffix("}") {
                let inner = String(rest.dropFirst().dropLast())
                let pieces = splitTopLevelInline(inner)
                var isSelect = false
                var groupName = ""
                var proxiesIdx: Int? = nil
                var existingMembers: [String] = []

                for (pIdx, piece) in pieces.enumerated() {
                    let t = piece.trimmingCharacters(in: .whitespaces)
                    guard let colon = t.firstIndex(of: ":") else { continue }
                    let k = unquote(String(t[..<colon]).trimmingCharacters(in: .whitespaces))
                    let v = String(t[t.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                    if k == "name" { groupName = unquote(v) }
                    if k == "type" && unquote(v).lowercased() == "select" { isSelect = true }
                    if k == "proxies" && v.hasPrefix("[") && v.hasSuffix("]") {
                        proxiesIdx = pIdx
                        let listInner = String(v.dropFirst().dropLast())
                        existingMembers = splitTopLevelInline(listInner).map { unquote($0.trimmingCharacters(in: .whitespaces)) }
                    }
                }
                guard isSelect, groupName != chainAggregateGroupName, !uniqueChains.contains(groupName),
                      let pIdx = proxiesIdx else { continue }
                let toAppend = uniqueChains.filter { !existingMembers.contains($0) }
                guard !toAppend.isEmpty else { continue }
                // Append (never prepend!) so adding a chain never hijacks index-0 default selection of AI/Telegram/Apple groups.
                let merged = (existingMembers + toAppend).map { "\"\(escape($0))\"" }.joined(separator: ", ")
                var updatedPieces = pieces
                updatedPieces[pIdx] = "proxies: [\(merged)]"
                let indent = String(repeating: " ", count: leadingSpaces(result[range.lowerBound]))
                result[range.lowerBound] = "\(indent)- { \(updatedPieces.map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: ", ")) }"
                continue
            }

            // Block-style group
            var isSelect = false
            var groupName = ""
            var proxiesLineIdx: Int? = nil
            var lastProxyMemberLineIdx: Int? = nil
            var isInlineProxiesList = false
            var existingMembers: [String] = []

            for i in range {
                let raw = result[i]
                let t = raw.trimmingCharacters(in: .whitespaces)
                if i == range.lowerBound && t == "-" { continue }
                let isItemDash = (i > range.lowerBound) && t.hasPrefix("- ")
                if let pIdx = proxiesLineIdx, !isInlineProxiesList, i > pIdx, isItemDash {
                    existingMembers.append(unquote(String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces)))
                    lastProxyMemberLineIdx = i
                    continue
                }
                let stripped = (i == range.lowerBound && t.hasPrefix("- "))
                    ? String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                    : t
                if !isItemDash, let colon = stripped.firstIndex(of: ":") {
                    let k = unquote(String(stripped[..<colon]).trimmingCharacters(in: .whitespaces))
                    let v = String(stripped[stripped.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                    if k == "name" { groupName = unquote(v) }
                    if k == "type" && unquote(v).lowercased() == "select" { isSelect = true }
                    if k == "proxies" {
                        proxiesLineIdx = i
                        if v.hasPrefix("[") && v.hasSuffix("]") {
                            isInlineProxiesList = true
                            let listInner = String(v.dropFirst().dropLast())
                            existingMembers = splitTopLevelInline(listInner).map { unquote($0.trimmingCharacters(in: .whitespaces)) }
                        }
                    }
                }
            }

            guard isSelect, groupName != chainAggregateGroupName, !uniqueChains.contains(groupName),
                  let pLineIdx = proxiesLineIdx else { continue }
            let toAppend = uniqueChains.filter { !existingMembers.contains($0) }
            guard !toAppend.isEmpty else { continue }

            if isInlineProxiesList {
                let indent = String(repeating: " ", count: leadingSpaces(result[pLineIdx]))
                let merged = (existingMembers + toAppend).map { "\"\(escape($0))\"" }.joined(separator: ", ")
                result[pLineIdx] = "\(indent)proxies: [\(merged)]"
            } else {
                let itemIndent: String
                if pLineIdx + 1 < range.upperBound,
                   result[pLineIdx + 1].trimmingCharacters(in: .whitespaces).hasPrefix("-") {
                    itemIndent = String(repeating: " ", count: leadingSpaces(result[pLineIdx + 1]))
                } else {
                    itemIndent = String(repeating: " ", count: leadingSpaces(result[pLineIdx]) + 2)
                }
                let newLines = toAppend.map { "\(itemIndent)- \"\(escape($0))\"" }
                let insertAt = (lastProxyMemberLineIdx ?? pLineIdx) + 1
                result.insert(contentsOf: newLines, at: insertAt)
            }
        }

        return result
    }

    private static func extractNameFromInlineMapping(_ braced: String) -> String? {
        let inner = String(braced.dropFirst().dropLast())
        for piece in splitTopLevelInline(inner) {
            let t = piece.trimmingCharacters(in: .whitespaces)
            guard let colon = t.firstIndex(of: ":") else { continue }
            let k = unquote(String(t[..<colon]).trimmingCharacters(in: .whitespaces))
            if k == "name" {
                let v = unquote(String(t[t.index(after: colon)...]).trimmingCharacters(in: .whitespaces))
                return v.isEmpty ? nil : v
            }
        }
        return nil
    }

    private static func extractNameFromBlockLines(_ lines: [String]) -> String? {
        for (i, line) in lines.enumerated() {
            let t = line.trimmingCharacters(in: .whitespaces)
            if i == 0 && t == "-" { continue }
            let stripped = (i == 0 && t.hasPrefix("- "))
                ? String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                : t
            guard let colon = stripped.firstIndex(of: ":") else { continue }
            let k = unquote(String(stripped[..<colon]).trimmingCharacters(in: .whitespaces))
            if k == "name" {
                let v = unquote(String(stripped[stripped.index(after: colon)...]).trimmingCharacters(in: .whitespaces))
                return v.isEmpty ? nil : v
            }
        }
        return nil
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

    private static func unquote(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if t.count >= 2 && ((t.hasPrefix("\"") && t.hasSuffix("\"")) || (t.hasPrefix("'") && t.hasSuffix("'"))) {
            return String(t.dropFirst().dropLast())
                .replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\\\", with: "\\")
        }
        return t
    }

    private static func splitTopLevelInline(_ inner: String) -> [String] {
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
                else if ch == "," && depthBracket == 0 && depthBrace == 0 {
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

    private static func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
