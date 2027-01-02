import Foundation

struct DiscoveredSubscriptionChain: Identifiable, Hashable {
    let id: String
    let name: String
    let entryGroupName: String
    let exitGroupName: String
    let entryMemberCount: Int
    let exitMemberCount: Int
    let dialedExitCount: Int
    let exitRequiresDialer: Bool
    let dualExitRuleCount: Int
    let matchTarget: String?

    var hasDualExitSplit: Bool { dualExitRuleCount > 0 }
}

struct SubscriptionTopologyAnalysis {
    let chains: [DiscoveredSubscriptionChain]
    let entryGroupNames: Set<String>
    let exitGroupNames: Set<String>
    let primaryGroupName: String?
    let ruleCount: Int
    let ruleTargetCounts: [String: Int]
    let dualExitRuleCount: Int
    let matchTarget: String?

    var isChainedSubscription: Bool { !chains.isEmpty }
    var hasDualExitSplit: Bool { dualExitRuleCount > 0 }
    var primaryChain: DiscoveredSubscriptionChain? { chains.first }
}

enum SubscriptionTopologyAnalyzer {
    static func extractRuleTarget(from rawRule: String) -> String? {
        let parts = rawRule
            .split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard parts.count >= 2 else { return nil }
        if parts[0].uppercased() == "MATCH" {
            return parts[1].isEmpty ? nil : parts[1]
        }
        guard parts.count >= 3 else { return nil }
        let last = parts.last?.lowercased() ?? ""
        if last == "no-resolve" || last == "src" {
            guard parts.count >= 4 else { return nil }
            return parts[parts.count - 2]
        }
        return parts.last
    }

    static func analyze(parsed: ParsedClashConfig) -> SubscriptionTopologyAnalysis {
        var nodesByName: [String: ProxyNodeItem] = [:]
        for node in parsed.nodes {
            nodesByName[node.name] = node
        }

        var groupsByName: [String: ProxyGroupItem] = [:]
        var groupOrder: [String] = []
        for group in parsed.groups {
            groupsByName[group.name] = group
            groupOrder.append(group.name)
        }

        var matchTarget = parsed.matchRuleTarget
        var ruleTargetCounts: [String: Int] = [:]
        for rawRule in parsed.rawRules {
            let trimmed = rawRule.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            let parts = trimmed.split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            if parts.count >= 2 && parts[0].uppercased() == "MATCH" && !parts[1].isEmpty {
                matchTarget = parts[1]
            }
            if let target = extractRuleTarget(from: trimmed), !target.isEmpty {
                ruleTargetCounts[target, default: 0] += 1
            }
        }

        var entryGroupNames = Set<String>()
        var exitGroupNames = Set<String>()
        var chains: [DiscoveredSubscriptionChain] = []

        for groupName in groupOrder {
            guard let group = groupsByName[groupName], !group.memberNames.isEmpty else { continue }
            var dialerCounts: [String: Int] = [:]
            var concreteCount = 0
            var dialedCount = 0

            for member in group.memberNames {
                if ProxyRegionMatcher.isBuiltinPolicy(member) || groupsByName[member] != nil {
                    continue
                }
                guard let node = nodesByName[member] else { continue }
                concreteCount += 1
                if let dialer = node.existingDialer?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !dialer.isEmpty {
                    dialedCount += 1
                    dialerCounts[dialer, default: 0] += 1
                }
            }

            guard concreteCount > 0, dialedCount > 0, dialedCount * 2 >= concreteCount else { continue }
            guard let entryTarget = dialerCounts.max(by: { $0.value < $1.value })?.key else { continue }
            guard groupsByName[entryTarget] != nil || nodesByName[entryTarget] != nil else { continue }

            let entryMemberCount = groupsByName[entryTarget]?.memberNames.count ?? 1
            exitGroupNames.insert(groupName)
            if groupsByName[entryTarget] != nil {
                entryGroupNames.insert(entryTarget)
            }

            let splitCount = (matchTarget == groupName && entryTarget != groupName)
                ? (ruleTargetCounts[entryTarget] ?? 0)
                : 0

            chains.append(DiscoveredSubscriptionChain(
                id: "auto-chain:\(entryTarget)->\(groupName)",
                name: "\(entryTarget) → \(groupName)",
                entryGroupName: entryTarget,
                exitGroupName: groupName,
                entryMemberCount: entryMemberCount,
                exitMemberCount: group.memberNames.count,
                dialedExitCount: dialedCount,
                exitRequiresDialer: dialedCount * 2 >= concreteCount,
                dualExitRuleCount: splitCount,
                matchTarget: matchTarget
            ))
        }

        var primaryGroupName: String? = nil
        if let mt = matchTarget, groupsByName[mt] != nil {
            primaryGroupName = mt
        } else {
            primaryGroupName = groupOrder.first(where: { name in
                name.uppercased() != "GLOBAL"
                    && !entryGroupNames.contains(name)
                    && groupsByName[name]?.type == .selector
            }) ?? groupOrder.first
        }

        let maxDualExit = chains.map(\.dualExitRuleCount).max() ?? 0
        return SubscriptionTopologyAnalysis(
            chains: chains,
            entryGroupNames: entryGroupNames,
            exitGroupNames: exitGroupNames,
            primaryGroupName: primaryGroupName,
            ruleCount: parsed.rawRules.count,
            ruleTargetCounts: ruleTargetCounts,
            dualExitRuleCount: maxDualExit,
            matchTarget: matchTarget
        )
    }
}
