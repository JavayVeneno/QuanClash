import Foundation

let followSubscriptionRoutingPackId = "follow-subscription"

enum RoutingPackSource: String, Codable, Hashable {
    case official
    case community
    case autoDiscovered
    case githubUrl
    case custom
}

enum RoutingRole: String, Codable, Hashable, CaseIterable, Identifiable {
    case autoCleanExit
    case autoFastEntry
    case autoPrimary
    case direct
    case reject

    var id: String { rawValue }

    var label: String {
        switch self {
        case .autoCleanExit: return "纯净落地"
        case .autoFastEntry: return "高速前置"
        case .autoPrimary: return "主代理"
        case .direct: return "直连"
        case .reject: return "拦截"
        }
    }

    static func parse(_ raw: String?) -> RoutingRole {
        switch raw {
        case "autoCleanExit", "exit_clean", "@exit_clean": return .autoCleanExit
        case "autoFastEntry", "entry_fast", "@entry_fast": return .autoFastEntry
        case "autoPrimary", "proxy", "@proxy": return .autoPrimary
        case "direct", "DIRECT", "@direct": return .direct
        case "reject", "REJECT", "@reject": return .reject
        default: return .autoPrimary
        }
    }
}

struct RuleSetSpec: Codable, Hashable {
    var name: String
    var behavior: String
    var format: String
    var url: String
    var interval: Int

    var fileExtension: String { format == "mrs" ? "mrs" : "yaml" }
}

struct SmartRouteGroup: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var enabled: Bool
    var defaultRole: RoutingRole
    var customTarget: String?
    var ruleSets: [RuleSetSpec]
    var inlineRules: [String]
    var geoFallbackRules: [String]

    init(
        id: String,
        name: String,
        enabled: Bool = true,
        defaultRole: RoutingRole = .autoPrimary,
        customTarget: String? = nil,
        ruleSets: [RuleSetSpec] = [],
        inlineRules: [String] = [],
        geoFallbackRules: [String] = []
    ) {
        self.id = id
        self.name = name
        self.enabled = enabled
        self.defaultRole = defaultRole
        self.customTarget = customTarget
        self.ruleSets = ruleSets
        self.inlineRules = inlineRules
        self.geoFallbackRules = geoFallbackRules
    }
}

struct RoutingPack: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var description: String
    var source: RoutingPackSource
    var tier: String
    var repo: String?
    var stars: String?
    var upstreamUrl: String?
    var parentPackId: String?
    var sourceProfileId: UUID?
    var bypassLocalLoopback: Bool
    var fallbackRole: RoutingRole
    var groups: [SmartRouteGroup]
    var rawRules: [String]
    var hasDualExitWarning: Bool
    var dualExitCount: Int

    var isEditable: Bool { source == .custom || source == .githubUrl }

    init(
        id: String,
        name: String,
        description: String = "",
        source: RoutingPackSource,
        tier: String = "custom",
        repo: String? = nil,
        stars: String? = nil,
        upstreamUrl: String? = nil,
        parentPackId: String? = nil,
        sourceProfileId: UUID? = nil,
        bypassLocalLoopback: Bool = true,
        fallbackRole: RoutingRole = .autoCleanExit,
        groups: [SmartRouteGroup] = [],
        rawRules: [String] = [],
        hasDualExitWarning: Bool = false,
        dualExitCount: Int = 0
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.source = source
        self.tier = tier
        self.repo = repo
        self.stars = stars
        self.upstreamUrl = upstreamUrl
        self.parentPackId = parentPackId
        self.sourceProfileId = sourceProfileId
        self.bypassLocalLoopback = bypassLocalLoopback
        self.fallbackRole = fallbackRole
        self.groups = groups
        self.rawRules = rawRules
        self.hasDualExitWarning = hasDualExitWarning
        self.dualExitCount = dualExitCount
    }

    enum CodingKeys: String, CodingKey {
        case id, name, description, source, tier, repo, stars, upstreamUrl, parentPackId
        case sourceProfileId, bypassLocalLoopback, fallbackRole, groups, rawRules
        case hasDualExitWarning, dualExitCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        source = try c.decodeIfPresent(RoutingPackSource.self, forKey: .source) ?? .custom
        tier = try c.decodeIfPresent(String.self, forKey: .tier) ?? "custom"
        repo = try c.decodeIfPresent(String.self, forKey: .repo)
        stars = try c.decodeIfPresent(String.self, forKey: .stars)
        upstreamUrl = try c.decodeIfPresent(String.self, forKey: .upstreamUrl)
        parentPackId = try c.decodeIfPresent(String.self, forKey: .parentPackId)
        sourceProfileId = try c.decodeIfPresent(UUID.self, forKey: .sourceProfileId)
        bypassLocalLoopback = try c.decodeIfPresent(Bool.self, forKey: .bypassLocalLoopback) ?? true
        fallbackRole = RoutingRole.parse(try c.decodeIfPresent(String.self, forKey: .fallbackRole))
        groups = try c.decodeIfPresent([SmartRouteGroup].self, forKey: .groups) ?? []
        rawRules = try c.decodeIfPresent([String].self, forKey: .rawRules) ?? []
        hasDualExitWarning = try c.decodeIfPresent(Bool.self, forKey: .hasDualExitWarning) ?? false
        dualExitCount = try c.decodeIfPresent(Int.self, forKey: .dualExitCount) ?? 0
    }
}

struct RoutingManifest: Codable {
    var schemaVersion: Int
    var updatedAt: String
    var manifestUrls: [String]
    var officialPacks: [RoutingPack]
    var communityPacks: [RoutingPack]
}

struct PersistedSmartRoutingState: Codable {
    var activePackId: String = followSubscriptionRoutingPackId
    var customPacks: [RoutingPack] = []
    var lastSyncedAt: Date? = nil
}

struct SmartRoutingApplyOutput {
    let yaml: String
    let appliedPackId: String
    let addedGroupNames: [String]
    let resolvedTargetsByGroup: [String: String]
    let usedRemoteRuleSets: Int
    let usedOfflineGeoFallback: Int
}

enum SmartRoutingEngine {
    static let localLoopbackBypassRules: [String] = [
        "IP-CIDR,127.0.0.0/8,DIRECT,no-resolve",
        "IP-CIDR6,::1/128,DIRECT,no-resolve",
        "DOMAIN,localhost,DIRECT"
    ]

    static func loadBundledManifest() -> RoutingManifest? {
        if let url = Bundle.module.url(forResource: "routing_manifest", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let manifest = try? JSONDecoder().decode(RoutingManifest.self, from: data) {
            return manifest
        }
        return nil
    }

    static func discoverPack(profileId: UUID, label: String, parsed: ParsedClashConfig) -> RoutingPack? {
        guard !parsed.rawRules.isEmpty else { return nil }
        let topo = SubscriptionTopologyAnalyzer.analyze(parsed: parsed)
        var parts = ["auto/sub-\(profileId.uuidString.prefix(8))", "\(parsed.rawRules.count) 条规则"]
        if let primary = topo.primaryChain {
            parts.append("链式拓扑（\(primary.name)）")
        }
        if topo.hasDualExitSplit {
            parts.append("⚠️ \(topo.dualExitRuleCount) 条规则绕过落地走前置")
        }
        return RoutingPack(
            id: "auto-sub-\(profileId.uuidString)",
            name: label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "订阅" : label,
            description: parts.joined(separator: " · "),
            source: .autoDiscovered,
            tier: "auto",
            sourceProfileId: profileId,
            bypassLocalLoopback: true,
            fallbackRole: .autoCleanExit,
            groups: [],
            rawRules: parsed.rawRules,
            hasDualExitWarning: topo.hasDualExitSplit,
            dualExitCount: topo.dualExitRuleCount
        )
    }

    static func fork(_ source: RoutingPack, newId: String = UUID().uuidString, customName: String? = nil) -> RoutingPack {
        var copy = source
        copy.id = newId
        copy.name = customName ?? "\(source.name)（副本）"
        copy.source = .custom
        copy.tier = "custom"
        copy.parentPackId = source.id
        copy.stars = nil
        return copy
    }

    static func extractRulesFromText(_ rawText: String) -> [String] {
        let lines = rawText.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var rules: [String] = []
        var sawSection = false
        var inSection = false
        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            if trimmed == "rules:" || trimmed == "payload:" {
                sawSection = true
                inSection = true
                continue
            }
            if sawSection && !rawLine.hasPrefix(" ") && !rawLine.hasPrefix("\t") && !trimmed.hasPrefix("-") && trimmed.hasSuffix(":") {
                inSection = false
                continue
            }
            if sawSection && !inSection { continue }
            var item = trimmed
            if item.hasPrefix("- ") {
                item = String(item.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if (item.hasPrefix("'") && item.hasSuffix("'")) || (item.hasPrefix("\"") && item.hasSuffix("\"")) {
                item = String(item.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if item.contains(",") {
                rules.append(item)
            }
        }
        return rules
    }

    static func resolveRole(_ role: RoutingRole, topology: SubscriptionTopologyAnalysis) -> String {
        let cleanExit = topology.primaryChain?.exitGroupName ?? topology.primaryGroupName ?? "DIRECT"
        let fastEntry = topology.primaryChain?.entryGroupName ?? topology.primaryGroupName ?? cleanExit
        let primary = topology.primaryGroupName ?? cleanExit
        switch role {
        case .autoCleanExit: return cleanExit
        case .autoFastEntry: return fastEntry
        case .autoPrimary: return primary
        case .direct: return "DIRECT"
        case .reject: return "REJECT"
        }
    }

    static func resolveRuleLine(_ raw: String, defaultTarget: String, topology: SubscriptionTopologyAnalysis) -> String {
        var line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return "" }
        line = line
            .replacingOccurrences(of: "@exit_clean", with: resolveRole(.autoCleanExit, topology: topology))
            .replacingOccurrences(of: "@entry_fast", with: resolveRole(.autoFastEntry, topology: topology))
            .replacingOccurrences(of: "@proxy", with: resolveRole(.autoPrimary, topology: topology))
            .replacingOccurrences(of: "@direct", with: "DIRECT")
            .replacingOccurrences(of: "@reject", with: "REJECT")
        let parts = line.split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        if parts.count == 2 {
            if parts[0].uppercased() == "MATCH" { return line }
            return "\(parts[0]),\(parts[1]),\(defaultTarget)"
        }
        if parts.count == 3 {
            let opt = parts[2].lowercased()
            if opt == "no-resolve" || opt == "src" {
                return "\(parts[0]),\(parts[1]),\(defaultTarget),\(parts[2])"
            }
        }
        return line
    }

    /// Rewrites top-level `rules:`, appends synthesized smart route groups into `proxy-groups:`,
    /// and optionally emits `rule-providers:` when local cached rule-set files exist.
    static func apply(
        baseYAML: String,
        pack: RoutingPack?,
        cachedRuleSetPaths: [String: String] = [:]
    ) -> SmartRoutingApplyOutput {
        let normalizedBase = baseYAML
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        guard let pack, pack.id != followSubscriptionRoutingPackId else {
            return SmartRoutingApplyOutput(
                yaml: normalizedBase,
                appliedPackId: followSubscriptionRoutingPackId,
                addedGroupNames: [],
                resolvedTargetsByGroup: [:],
                usedRemoteRuleSets: 0,
                usedOfflineGeoFallback: 0
            )
        }

        let baseLines = normalizedBase.components(separatedBy: "\n")
        let groupItemIndent = detectProxyGroupsItemIndent(in: baseLines)
        let ruleProvidersIndent = detectRuleProvidersChildIndent(in: baseLines)
        let groupDash = String(repeating: " ", count: groupItemIndent) + "- "
        let groupField = String(repeating: " ", count: groupItemIndent + 2)
        let groupMember = String(repeating: " ", count: groupItemIndent + 4) + "- "
        let rpKeyIndent = String(repeating: " ", count: ruleProvidersIndent)
        let rpFieldIndent = String(repeating: " ", count: ruleProvidersIndent + 2)

        let parsed = ClashConfigParser.parse(yaml: normalizedBase)
        let topology = SubscriptionTopologyAnalyzer.analyze(parsed: parsed)
        let fallbackTarget = resolveRole(pack.fallbackRole, topology: topology)
        let existingGroupNames = Set(parsed.groups.map(\.name))
        let existingNames = existingGroupNames.union(parsed.nodes.map(\.name))

        var newGroupsYAML: [String] = []
        var addedGroupNameList: [String] = []
        var newRuleProvidersYAML: [String] = []
        var newRules: [String] = pack.bypassLocalLoopback ? localLoopbackBypassRules : []
        var resolvedTargets: [String: String] = [:]
        var usedRemote = 0
        var usedGeo = 0

        if pack.groups.isEmpty && !pack.rawRules.isEmpty {
            var hasMatch = false
            for raw in pack.rawRules {
                let resolved = resolveRuleLine(raw, defaultTarget: fallbackTarget, topology: topology)
                guard !resolved.isEmpty else { continue }
                var parts = resolved.split(separator: ",", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                if parts.count >= 2 && parts[0].uppercased() == "MATCH" {
                    hasMatch = true
                    let target = parts[1]
                    if !ProxyRegionMatcher.isBuiltinPolicy(target) && !existingNames.contains(target) {
                        newRules.append("MATCH,\(fallbackTarget)")
                    } else {
                        newRules.append(resolved)
                    }
                    continue
                }
                let lastLower = parts.last?.lowercased() ?? ""
                let isOpt = parts.count >= 4 && (lastLower == "no-resolve" || lastLower == "src")
                let targetIdx = isOpt ? parts.count - 2 : parts.count - 1
                if targetIdx >= 2 {
                    let target = parts[targetIdx]
                    if !ProxyRegionMatcher.isBuiltinPolicy(target) && !existingNames.contains(target) {
                        parts[targetIdx] = fallbackTarget
                        newRules.append(parts.joined(separator: ","))
                        continue
                    }
                }
                newRules.append(resolved)
            }
            if !hasMatch {
                newRules.append("MATCH,\(fallbackTarget)")
            }
        } else {
            var candidateTargets: [String] = []
            if let primaryChain = topology.primaryChain {
                candidateTargets.append(primaryChain.exitGroupName)
                candidateTargets.append(primaryChain.entryGroupName)
            }
            if let primary = topology.primaryGroupName {
                candidateTargets.append(primary)
            }
            for g in parsed.groups where g.name.uppercased() != "GLOBAL" {
                candidateTargets.append(g.name)
            }
            var seenTargets = Set<String>()
            let uniqueTargets = candidateTargets.filter { seenTargets.insert($0).inserted }

            var addedGroupNames = existingGroupNames
            for group in pack.groups where group.enabled {
                let defaultTarget: String
                if let custom = group.customTarget?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
                    defaultTarget = custom
                } else {
                    defaultTarget = resolveRole(group.defaultRole, topology: topology)
                }

                let ruleTarget: String
                let hasCustom = !(group.customTarget?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
                if group.defaultRole == .direct && !hasCustom {
                    ruleTarget = "DIRECT"
                } else if group.defaultRole == .reject && !hasCustom {
                    ruleTarget = "REJECT"
                } else {
                    let gName = group.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !addedGroupNames.contains(gName) {
                        var members: [String] = [defaultTarget]
                        for t in uniqueTargets where t != defaultTarget && t != gName {
                            members.append(t)
                        }
                        if defaultTarget != "DIRECT" { members.append("DIRECT") }
                        if defaultTarget != "REJECT" { members.append("REJECT") }
                        var groupLines: [String] = [
                            "\(groupDash)name: \(yamlQuote(gName))",
                            "\(groupField)type: select",
                            "\(groupField)proxies:",
                        ]
                        for member in members {
                            groupLines.append("\(groupMember)\(yamlQuote(member))")
                        }
                        newGroupsYAML.append(contentsOf: groupLines)
                        addedGroupNames.insert(gName)
                        addedGroupNameList.append(gName)
                    }
                    ruleTarget = gName
                }
                resolvedTargets[group.id] = defaultTarget

                let allCached = !group.ruleSets.isEmpty && group.ruleSets.allSatisfy { cachedRuleSetPaths[$0.name] != nil }
                if allCached {
                    for rs in group.ruleSets {
                        guard let localPath = cachedRuleSetPaths[rs.name] else { continue }
                        newRuleProvidersYAML.append(contentsOf: [
                            "\(rpKeyIndent)\(yamlQuote(rs.name)):",
                            "\(rpFieldIndent)type: http",
                            "\(rpFieldIndent)behavior: \(rs.behavior)",
                            "\(rpFieldIndent)format: \(rs.format)",
                            "\(rpFieldIndent)url: \(yamlQuote(rs.url))",
                            "\(rpFieldIndent)path: \(yamlQuote(localPath))",
                            "\(rpFieldIndent)interval: \(rs.interval)",
                        ])
                        let suffix = rs.behavior == "ipcidr" ? ",no-resolve" : ""
                        newRules.append("RULE-SET,\(rs.name),\(ruleTarget)\(suffix)")
                        usedRemote += 1
                    }
                } else {
                    for geo in group.geoFallbackRules {
                        newRules.append(resolveRuleLine(geo, defaultTarget: ruleTarget, topology: topology))
                        usedGeo += 1
                    }
                }

                for inline in group.inlineRules {
                    let resolved = resolveRuleLine(inline, defaultTarget: ruleTarget, topology: topology)
                    if !resolved.isEmpty {
                        newRules.append(resolved)
                    }
                }
            }

            for raw in pack.rawRules {
                let resolved = resolveRuleLine(raw, defaultTarget: fallbackTarget, topology: topology)
                if !resolved.isEmpty && !resolved.uppercased().hasPrefix("MATCH,") {
                    newRules.append(resolved)
                }
            }
            newRules.append("MATCH,\(fallbackTarget)")
        }

        let updatedYAML = rewriteYAML(
            baseYAML: normalizedBase,
            appendProxyGroups: newGroupsYAML,
            appendRuleProviders: newRuleProvidersYAML,
            replaceRules: newRules
        )
        return SmartRoutingApplyOutput(
            yaml: updatedYAML,
            appliedPackId: pack.id,
            addedGroupNames: addedGroupNameList,
            resolvedTargetsByGroup: resolvedTargets,
            usedRemoteRuleSets: usedRemote,
            usedOfflineGeoFallback: usedGeo
        )
    }

    private static func leadingSpaces(_ line: String) -> Int {
        var count = 0
        for ch in line {
            if ch == " " {
                count += 1
            } else {
                break
            }
        }
        return count
    }

    private static func detectProxyGroupsItemIndent(in lines: [String]) -> Int {
        var inSection = false
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let indent = leadingSpaces(line)
            if indent == 0 && !trimmed.hasPrefix("-") && trimmed.contains(":") {
                if inSection { break }
                if trimmed.hasPrefix("proxy-groups:") {
                    inSection = true
                }
                continue
            }
            if inSection && (trimmed == "-" || trimmed.hasPrefix("- ")) {
                return indent
            }
        }
        return 2
    }

    private static func detectRuleProvidersChildIndent(in lines: [String]) -> Int {
        var inSection = false
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let indent = leadingSpaces(line)
            if indent == 0 && !trimmed.hasPrefix("-") && trimmed.contains(":") {
                if inSection { break }
                if trimmed.hasPrefix("rule-providers:") {
                    inSection = true
                }
                continue
            }
            if inSection && indent > 0 {
                return indent
            }
        }
        return 2
    }

    private static func yamlQuote(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "'", with: "''")
        return "'\(escaped)'"
    }

    private static func rewriteYAML(
        baseYAML: String,
        appendProxyGroups: [String],
        appendRuleProviders: [String],
        replaceRules: [String]
    ) -> String {
        let lines = baseYAML
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        var out: [String] = []
        var section = ""
        var sawGroups = false
        var sawRuleProviders = false
        var sawRules = false

        func flushSection(_ sec: String) {
            if sec == "proxy-groups" && !appendProxyGroups.isEmpty {
                out.append(contentsOf: appendProxyGroups)
            } else if sec == "rule-providers" && !appendRuleProviders.isEmpty {
                out.append(contentsOf: appendRuleProviders)
            }
        }

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let isTopLevel = !line.hasPrefix(" ") && !line.hasPrefix("\t") && !trimmed.isEmpty && !trimmed.hasPrefix("#") && !trimmed.hasPrefix("-") && trimmed.contains(":")
            if isTopLevel {
                flushSection(section)
                if trimmed.hasPrefix("proxy-groups:") {
                    section = "proxy-groups"
                    sawGroups = true
                    if !appendProxyGroups.isEmpty && trimmed.hasSuffix("[]") {
                        out.append("proxy-groups:")
                    } else {
                        out.append(line)
                    }
                    continue
                } else if trimmed.hasPrefix("rule-providers:") {
                    section = "rule-providers"
                    sawRuleProviders = true
                    if !appendRuleProviders.isEmpty && trimmed.hasSuffix("{}") {
                        out.append("rule-providers:")
                    } else {
                        out.append(line)
                    }
                    continue
                } else if trimmed.hasPrefix("rules:") || trimmed.hasPrefix("rule:") {
                    section = "rules"
                    sawRules = true
                    out.append("rules:")
                    for r in replaceRules {
                        out.append("  - \(yamlQuote(r))")
                    }
                    continue
                } else {
                    section = ""
                }
            }
            if section == "rules" {
                continue
            }
            out.append(line)
        }
        flushSection(section)

        if !sawGroups && !appendProxyGroups.isEmpty {
            out.append("")
            out.append("proxy-groups:")
            out.append(contentsOf: appendProxyGroups)
        }
        if !sawRuleProviders && !appendRuleProviders.isEmpty {
            out.append("")
            out.append("rule-providers:")
            out.append(contentsOf: appendRuleProviders)
        }
        if !sawRules {
            out.append("")
            out.append("rules:")
            for r in replaceRules {
                out.append("  - \(yamlQuote(r))")
            }
        }
        return out.joined(separator: "\n") + "\n"
    }
}
