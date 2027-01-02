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

        var generatedNames: Set<String> = [chain.groupName]
        if chain.entryNodes.count > 1 {
            generatedNames.insert(chain.entryGroupName)
        }
        for member in chain.exitNodes {
            generatedNames.insert(chain.exitCopyName(for: member))
            if chain.failurePolicy == .directFallback,
               let dialer = knownNodes[member]?.existingDialer,
               !dialer.isEmpty {
                generatedNames.insert(chain.exitDirectCopyName(for: member))
            }
        }

        for name in chain.entryNodes {
            var visited = Set<String>()
            var cursor: String? = name
            while let current = cursor, !current.isEmpty {
                if generatedNames.contains(current) || !visited.insert(current).inserted {
                    issues.append(ChainValidationIssue(
                        severity: .error,
                        side: .entry,
                        nodeName: name,
                        message: "入口节点「\(name)」存在 dialer-proxy 循环引用"
                    ))
                    break
                }
                let next = knownNodes[current]?.existingDialer?.trimmingCharacters(in: .whitespacesAndNewlines)
                cursor = (next?.isEmpty == false) ? next : nil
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
                        severity: .warning,
                        side: .exit,
                        nodeName: name,
                        message: "落地节点「\(name)」原配置了 dialer-proxy「\(dialer)」，应用后将克隆副本并改用当前链入口覆盖（原节点不受影响）"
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

        let errors = issues.filter(\.isError)
        let warnings = issues.filter { !$0.isError }
        return errors + warnings
    }

    /// Generates a human-readable YAML preview snippet for a single chain (matches `lib/common/proxy_chain.dart`).
    static func render(
        chain: ProxyChainModel,
        knownNodes: [String: ProxyNodeItem] = [:]
    ) -> String {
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
                let existingDialer = knownNodes[member]?.existingDialer?.trimmingCharacters(in: .whitespacesAndNewlines)
                lines.append("  - name: \"\(copyName)\"")
                if let prev = existingDialer, !prev.isEmpty {
                    lines.append("    # cloned from \(member) (overrides dialer-proxy: \(prev))")
                } else {
                    lines.append("    # cloned from \(member)")
                }
                lines.append("    dialer-proxy: \"\(dialerEsc)\"")
                if chain.failurePolicy == .directFallback, let prev = existingDialer, !prev.isEmpty {
                    let directName = escape(chain.exitDirectCopyName(for: member))
                    lines.append("  - name: \"\(directName)\"")
                    lines.append("    # cloned from \(member) (direct fallback, dialer-proxy stripped)")
                }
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
                exitRefs.append(contentsOf: chain.exitNodes.map { member in
                    let hasDialer = (knownNodes[member]?.existingDialer?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                    let fallbackName = hasDialer ? chain.exitDirectCopyName(for: member) : member
                    return "\"\(escape(fallbackName))\""
                })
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
        let cleaned = merged
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let rawLines = cleaned.components(separatedBy: "\n")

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

        let normalizedBase = baseYAML
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var lines = normalizedBase.components(separatedBy: "\n")

        // 1. Index raw proxy definitions inside the top-level `proxies:` section
        let proxiesRange = findTopLevelSectionRange(in: lines, key: "proxies")
        let groupsRangeInitial = findTopLevelSectionRange(in: lines, key: "proxy-groups")
        let proxyItemIndent = proxiesRange.flatMap { detectListItemIndent(lines: lines, range: $0) } ?? 2
        let groupItemIndent = groupsRangeInitial.flatMap { detectListItemIndent(lines: lines, range: $0) } ?? 2
        let groupDash = "\(String(repeating: " ", count: groupItemIndent))- "
        let groupField = String(repeating: " ", count: groupItemIndent + 2)
        let rawProxyEntries = proxiesRange.map { extractRawProxyBlocks(lines: lines, range: $0) } ?? [:]
        var rawProxyDialers: [String: String] = [:]
        for (proxyName, rawBlock) in rawProxyEntries {
            if let dialer = extractFieldFromRawBlock(rawBlock, key: "dialer-proxy"), !dialer.isEmpty {
                rawProxyDialers[proxyName] = dialer
            }
        }

        var appendedProxyLines: [String] = []
        var appendedGroupLines: [String] = []
        var activeChainGroupNames: [String] = []
        var excludedSelectGroupsByChain: [String: Set<String>] = [:]

        for chain in validChains {
            // Ensure every exit node exists in the base YAML before injecting this chain
            guard chain.exitNodes.allSatisfy({ rawProxyEntries[$0] != nil }) else { continue }

            let isSingleEntry = chain.entryNodes.count == 1
            let isSingleExitBlock = chain.exitNodes.count == 1 && chain.failurePolicy == .block
            let dialerTarget = isSingleEntry ? chain.entryNodes[0] : chain.entryGroupName

            // Collect upstream dialer groups referenced by this chain's entry path so we never
            // inject this chain back into its own entry dialer `select` group (preventing cycles).
            var upstreamEntryTargets = Set<String>()
            for entryName in chain.entryNodes {
                var visited = Set<String>([entryName])
                var cursor = rawProxyDialers[entryName]
                while let next = cursor, !next.isEmpty {
                    upstreamEntryTargets.insert(next)
                    guard visited.insert(next).inserted else { break }
                    cursor = rawProxyDialers[next]
                }
            }
            if !upstreamEntryTargets.isEmpty {
                excludedSelectGroupsByChain[chain.groupName] = upstreamEntryTargets
            }

            if !isSingleEntry {
                let entryType = chain.entryStrategy == .urlTest ? "url-test" : "fallback"
                let entryMembers = chain.entryNodes.map { "\"\(escape($0))\"" }.joined(separator: ", ")
                appendedGroupLines.append("\(groupDash)name: \"\(escape(chain.entryGroupName))\"")
                appendedGroupLines.append("\(groupField)type: \(entryType)")
                appendedGroupLines.append("\(groupField)hidden: true")
                appendedGroupLines.append("\(groupField)url: \"\(defaultTestURL)\"")
                appendedGroupLines.append("\(groupField)interval: \(max(30, chain.intervalSeconds))")
                if chain.entryStrategy == .urlTest {
                    appendedGroupLines.append("\(groupField)tolerance: \(max(0, chain.toleranceMs))")
                }
                appendedGroupLines.append("\(groupField)proxies: [\(entryMembers)]")
            }

            var exitCopyNames: [String] = []
            var directFallbackNames: [String] = []
            for member in chain.exitNodes {
                guard let rawBlock = rawProxyEntries[member] else { continue }
                let copyName = chain.exitCopyName(for: member)
                let cloned = cloneProxyBlock(
                    rawBlock,
                    newName: copyName,
                    dialerProxy: dialerTarget,
                    targetIndent: proxyItemIndent
                )
                appendedProxyLines.append(contentsOf: cloned)
                exitCopyNames.append(copyName)

                if chain.failurePolicy == .directFallback {
                    if let existing = rawProxyDialers[member], !existing.isEmpty {
                        // Strip the original dialer-proxy on a dedicated direct-fallback clone so
                        // direct fallback truly dials directly and cannot cycle through `existing`.
                        let directName = chain.exitDirectCopyName(for: member)
                        let directCloned = cloneProxyBlock(
                            rawBlock,
                            newName: directName,
                            dialerProxy: nil,
                            targetIndent: proxyItemIndent
                        )
                        appendedProxyLines.append(contentsOf: directCloned)
                        directFallbackNames.append(directName)
                    } else {
                        directFallbackNames.append(member)
                    }
                }
            }

            if !isSingleExitBlock {
                var exitMembers = exitCopyNames.map { "\"\(escape($0))\"" }
                if chain.failurePolicy == .directFallback {
                    exitMembers.append(contentsOf: directFallbackNames.map { "\"\(escape($0))\"" })
                }
                let exitType = chain.exitStrategy == .select ? "select" : "fallback"
                appendedGroupLines.append("\(groupDash)name: \"\(escape(chain.groupName))\"")
                appendedGroupLines.append("\(groupField)type: \(exitType)")
                if chain.exitStrategy != .select {
                    appendedGroupLines.append("\(groupField)url: \"\(defaultTestURL)\"")
                    appendedGroupLines.append("\(groupField)interval: \(max(30, chain.intervalSeconds))")
                }
                appendedGroupLines.append("\(groupField)proxies: [\(exitMembers.joined(separator: ", "))]")
            }

            activeChainGroupNames.append(chain.groupName)
        }

        guard !activeChainGroupNames.isEmpty else { return baseYAML }

        // Aggregate `链式代理` selector group
        let aggMembers = activeChainGroupNames.map { "\"\(escape($0))\"" }.joined(separator: ", ")
        appendedGroupLines.append("\(groupDash)name: \"\(escape(chainAggregateGroupName))\"")
        appendedGroupLines.append("\(groupField)type: select")
        appendedGroupLines.append("\(groupField)proxies: [\(aggMembers)]")

        let aggExcludedGroups = excludedSelectGroupsByChain.values.reduce(into: Set<String>()) { $0.formUnion($1) }
        if !aggExcludedGroups.isEmpty {
            excludedSelectGroupsByChain[chainAggregateGroupName] = aggExcludedGroups
        }

        // Never inject generated chains into `select` groups that are used as `dialer-proxy`
        // relays by base proxies (e.g. `前置-机场`), unless that group is also the `MATCH` target.
        // Selecting a chain inside a dialer group turns landing nodes into broken 3-hop chains
        // and hijacks front-end domain rules.
        let matchRuleTarget = findMatchRuleTarget(in: lines)
        let dialerOnlyGroups = Set(rawProxyDialers.values).filter { $0 != matchRuleTarget }
        if !dialerOnlyGroups.isEmpty {
            for targetName in activeChainGroupNames + [chainAggregateGroupName] {
                excludedSelectGroupsByChain[targetName, default: []].formUnion(dialerOnlyGroups)
            }
        }

        // 2. Inject chain names into existing `select` proxy-groups so Mihomo accepts selecting them
        if let groupsRange = findTopLevelSectionRange(in: lines, key: "proxy-groups") {
            let toInject = activeChainGroupNames + [chainAggregateGroupName]
            lines = injectChainsIntoSelectGroups(
                lines: lines,
                sectionRange: groupsRange,
                chainNames: toInject,
                excludedGroupsByChain: excludedSelectGroupsByChain
            )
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
                let headerIdx = r.lowerBound - 1
                if lines[headerIdx].trimmingCharacters(in: .whitespaces).hasSuffix("[]") {
                    lines[headerIdx] = "proxies:"
                }
                insertions.append(Insertion(index: r.upperBound, lines: appendedProxyLines))
            } else {
                insertions.append(Insertion(index: lines.count, lines: ["", "proxies:"] + appendedProxyLines))
            }
        }

        if !appendedGroupLines.isEmpty {
            if let r = updatedGroupsRange {
                let headerIdx = r.lowerBound - 1
                if lines[headerIdx].trimmingCharacters(in: .whitespaces).hasSuffix("[]") {
                    lines[headerIdx] = "proxy-groups:"
                }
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

    private static func findMatchRuleTarget(in lines: [String]) -> String? {
        guard let rulesRange = findTopLevelSectionRange(in: lines, key: "rules") else {
            return nil
        }
        for idx in rulesRange.reversed() {
            let t = stripInlineComment(lines[idx]).trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("- ") else { continue }
            let ruleStr = unquote(String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces))
            let parts = ruleStr.split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count >= 2 && parts[0].uppercased() == "MATCH" && !parts[1].isEmpty {
                return parts[1]
            }
        }
        return nil
    }

    private static func detectListItemIndent(lines: [String], range: Range<Int>) -> Int? {
        for idx in range {
            let t = stripInlineComment(lines[idx]).trimmingCharacters(in: .whitespaces)
            if t.isEmpty || t.hasPrefix("#") { continue }
            if t == "-" || t.hasPrefix("- ") {
                return leadingSpaces(lines[idx])
            }
        }
        return nil
    }

    private static func extractRawProxyBlocks(lines: [String], range: Range<Int>) -> [String: RawProxyBlock] {
        var result: [String: RawProxyBlock] = [:]
        var idx = range.lowerBound

        while idx < range.upperBound {
            let raw = lines[idx]
            let uncommented = stripInlineComment(raw)
            let trimmed = uncommented.trimmingCharacters(in: .whitespaces)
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
                    if let name = extractFieldFromInlineMapping(rest, key: "name") {
                        result[name] = RawProxyBlock(isInline: true, lines: [uncommented])
                    }
                    idx += 1
                    continue
                }

                // Multi-line block proxy item (supports both `- name: ...` and bare `-\n    name: ...`)
                var blockLines = [raw]
                var cursor = idx + 1
                while cursor < range.upperBound {
                    let nextRaw = lines[cursor]
                    let nextTrimmed = stripInlineComment(nextRaw).trimmingCharacters(in: .whitespaces)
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
                if let name = extractFieldFromBlockLines(blockLines, key: "name") {
                    result[name] = RawProxyBlock(isInline: false, lines: blockLines)
                }
                idx = cursor
            } else {
                idx += 1
            }
        }
        return result
    }

    private static func cloneProxyBlock(
        _ block: RawProxyBlock,
        newName: String,
        dialerProxy: String?,
        targetIndent: Int? = nil
    ) -> [String] {
        let escapedName = escape(newName)
        let escapedDialer = dialerProxy.map(escape)

        if block.isInline, let first = block.lines.first {
            let inlineIndent = targetIndent ?? leadingSpaces(first)
            let inlinePrefix = "\(String(repeating: " ", count: inlineIndent))- "
            let trimmed = stripInlineComment(first).trimmingCharacters(in: .whitespaces)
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
                        if !replacedName {
                            rebuilt.append("name: \"\(escapedName)\"")
                            replacedName = true
                        }
                        continue
                    } else if k == "dialer-proxy" {
                        if let escapedDialer, !replacedDialer {
                            rebuilt.append("dialer-proxy: \"\(escapedDialer)\"")
                            replacedDialer = true
                        }
                        continue
                    }
                }
                rebuilt.append(p)
            }
            if !replacedName {
                rebuilt.insert("name: \"\(escapedName)\"", at: 0)
            }
            if let escapedDialer, !replacedDialer {
                rebuilt.append("dialer-proxy: \"\(escapedDialer)\"")
            }
            return ["\(inlinePrefix){ \(rebuilt.joined(separator: ", ")) }"]
        }

        // Block-style proxy item (handles both `- name: ...` and bare `-\n    name: ...`)
        var out: [String] = []
        var replacedName = false
        var replacedDialer = false
        var needsDashPrefix = false
        let baseIndent = block.lines.first.map(leadingSpaces) ?? 2
        let basePrefix = "\(String(repeating: " ", count: baseIndent))- "
        let detectedFieldIndent: Int = {
            let deeperIndents = block.lines.dropFirst().compactMap { line -> Int? in
                let t = stripInlineComment(line).trimmingCharacters(in: .whitespaces)
                guard !t.isEmpty, !t.hasPrefix("#") else { return nil }
                let ind = leadingSpaces(line)
                return ind > baseIndent ? ind : nil
            }
            return deeperIndents.min() ?? (baseIndent + 2)
        }()
        let fieldIndent = String(repeating: " ", count: detectedFieldIndent)

        for (i, line) in block.lines.enumerated() {
            let uncommented = stripInlineComment(line)
            let trimmed = uncommented.trimmingCharacters(in: .whitespaces)
            if i == 0 && trimmed == "-" {
                out.append(line)
                continue
            }
            let isFirstInlineField = (i == 0 && trimmed.hasPrefix("- "))
            let stripped = isFirstInlineField
                ? String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                : trimmed
            let lineIndent = isFirstInlineField ? detectedFieldIndent : leadingSpaces(line)

            if lineIndent <= detectedFieldIndent, let colon = stripped.firstIndex(of: ":") {
                let key = unquote(String(stripped[..<colon]).trimmingCharacters(in: .whitespaces))
                if key == "name" {
                    if !replacedName {
                        let prefix = (isFirstInlineField || needsDashPrefix) ? basePrefix : fieldIndent
                        out.append("\(prefix)name: \"\(escapedName)\"")
                        replacedName = true
                        needsDashPrefix = false
                    } else if isFirstInlineField {
                        needsDashPrefix = true
                    }
                    continue
                } else if key == "dialer-proxy" {
                    if let escapedDialer, !replacedDialer {
                        let prefix = (isFirstInlineField || needsDashPrefix) ? basePrefix : fieldIndent
                        out.append("\(prefix)dialer-proxy: \"\(escapedDialer)\"")
                        replacedDialer = true
                        needsDashPrefix = false
                    } else if isFirstInlineField {
                        needsDashPrefix = true
                    }
                    continue
                }
            }
            if needsDashPrefix {
                let rawTrimmed = line.trimmingCharacters(in: .whitespaces)
                out.append("\(basePrefix)\(rawTrimmed)")
                needsDashPrefix = false
            } else {
                out.append(line)
            }
        }
        if !replacedName {
            if needsDashPrefix {
                out.insert("\(basePrefix)name: \"\(escapedName)\"", at: 0)
                needsDashPrefix = false
            } else {
                out.insert("\(fieldIndent)name: \"\(escapedName)\"", at: min(1, out.count))
            }
        }
        if let escapedDialer, !replacedDialer {
            if needsDashPrefix {
                out.append("\(basePrefix)dialer-proxy: \"\(escapedDialer)\"")
            } else {
                out.append("\(fieldIndent)dialer-proxy: \"\(escapedDialer)\"")
            }
        }
        return out
    }

    private static func injectChainsIntoSelectGroups(
        lines: [String],
        sectionRange: Range<Int>,
        chainNames: [String],
        excludedGroupsByChain: [String: Set<String>] = [:]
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
                let toAppend = uniqueChains.filter { chainName in
                    !existingMembers.contains(chainName)
                        && !(excludedGroupsByChain[chainName]?.contains(groupName) ?? false)
                }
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
            var proxiesKeyIndent = 0
            var inProxiesList = false
            var lastProxyMemberLineIdx: Int? = nil
            var isInlineProxiesList = false
            var existingMembers: [String] = []

            for i in range {
                let raw = result[i]
                let t = stripInlineComment(raw).trimmingCharacters(in: .whitespaces)
                if t.isEmpty || t.hasPrefix("#") { continue }
                if i == range.lowerBound && t == "-" { continue }
                let lineIndent = leadingSpaces(raw)
                let isItemDash = (i > range.lowerBound) && t.hasPrefix("- ")
                if inProxiesList {
                    if isItemDash && lineIndent >= proxiesKeyIndent {
                        existingMembers.append(unquote(String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces)))
                        lastProxyMemberLineIdx = i
                        continue
                    } else if lineIndent <= proxiesKeyIndent {
                        inProxiesList = false
                    }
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
                        proxiesKeyIndent = lineIndent
                        if v.hasPrefix("[") && v.hasSuffix("]") {
                            isInlineProxiesList = true
                            inProxiesList = false
                            let listInner = String(v.dropFirst().dropLast())
                            existingMembers = splitTopLevelInline(listInner).map { unquote($0.trimmingCharacters(in: .whitespaces)) }
                        } else {
                            inProxiesList = true
                        }
                    } else {
                        inProxiesList = false
                    }
                }
            }

            guard isSelect, groupName != chainAggregateGroupName, !uniqueChains.contains(groupName),
                  let pLineIdx = proxiesLineIdx else { continue }
            let toAppend = uniqueChains.filter { chainName in
                !existingMembers.contains(chainName)
                    && !(excludedGroupsByChain[chainName]?.contains(groupName) ?? false)
            }
            guard !toAppend.isEmpty else { continue }

            if isInlineProxiesList {
                let indent = String(repeating: " ", count: leadingSpaces(result[pLineIdx]))
                let merged = (existingMembers + toAppend).map { "\"\(escape($0))\"" }.joined(separator: ", ")
                result[pLineIdx] = "\(indent)proxies: [\(merged)]"
            } else {
                let itemIndent: String
                if let lastIdx = lastProxyMemberLineIdx {
                    itemIndent = String(repeating: " ", count: leadingSpaces(result[lastIdx]))
                } else if pLineIdx + 1 < range.upperBound,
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

    private static func extractFieldFromRawBlock(_ block: RawProxyBlock, key: String) -> String? {
        if block.isInline, let first = block.lines.first {
            let trimmed = stripInlineComment(first).trimmingCharacters(in: .whitespaces)
            guard let braceStart = trimmed.firstIndex(of: "{"),
                  let braceEnd = trimmed.lastIndex(of: "}"),
                  braceStart < braceEnd else {
                return nil
            }
            return extractFieldFromInlineMapping(String(trimmed[braceStart...braceEnd]), key: key)
        }
        return extractFieldFromBlockLines(block.lines, key: key)
    }

    private static func extractFieldFromInlineMapping(_ braced: String, key targetKey: String) -> String? {
        let inner = String(braced.dropFirst().dropLast())
        for piece in splitTopLevelInline(inner) {
            let t = piece.trimmingCharacters(in: .whitespaces)
            guard let colon = t.firstIndex(of: ":") else { continue }
            let k = unquote(String(t[..<colon]).trimmingCharacters(in: .whitespaces))
            if k == targetKey {
                let v = unquote(String(t[t.index(after: colon)...]).trimmingCharacters(in: .whitespaces))
                return v.isEmpty ? nil : v
            }
        }
        return nil
    }

    private static func extractFieldFromBlockLines(_ lines: [String], key targetKey: String) -> String? {
        let baseIndent = lines.first.map(leadingSpaces) ?? 2
        let detectedFieldIndent: Int = {
            let deeperIndents = lines.dropFirst().compactMap { line -> Int? in
                let t = stripInlineComment(line).trimmingCharacters(in: .whitespaces)
                guard !t.isEmpty, !t.hasPrefix("#") else { return nil }
                let ind = leadingSpaces(line)
                return ind > baseIndent ? ind : nil
            }
            return deeperIndents.min() ?? (baseIndent + 2)
        }()

        for (i, line) in lines.enumerated() {
            let t = stripInlineComment(line).trimmingCharacters(in: .whitespaces)
            if i == 0 && t == "-" { continue }
            let isFirstInlineField = (i == 0 && t.hasPrefix("- "))
            let stripped = isFirstInlineField
                ? String(t.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                : t
            let lineIndent = isFirstInlineField ? detectedFieldIndent : leadingSpaces(line)
            guard lineIndent <= detectedFieldIndent, let colon = stripped.firstIndex(of: ":") else { continue }
            let k = unquote(String(stripped[..<colon]).trimmingCharacters(in: .whitespaces))
            if k == targetKey {
                let v = unquote(String(stripped[stripped.index(after: colon)...]).trimmingCharacters(in: .whitespaces))
                return v.isEmpty ? nil : v
            }
        }
        return nil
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
