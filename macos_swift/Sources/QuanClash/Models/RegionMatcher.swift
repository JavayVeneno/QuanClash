import Foundation

struct ProxyRegionDescriptor: Hashable {
    let id: String
    let label: String
    let flag: String
    let aliases: [String]
}

/// Ported directly from `lib/views/proxies/grouping.dart` so macOS Swift matches
/// Windows QuanClash region sections, flags, and provider-info classification.
enum ProxyRegionMatcher {
    static let builtinPolicies: Set<String> = [
        "DIRECT", "REJECT", "REJECT-DROP", "PASS", "COMPATIBLE", "GLOBAL"
    ]

    static let regions: [ProxyRegionDescriptor] = [
        ProxyRegionDescriptor(id: "hk", label: "香港", flag: "🇭🇰", aliases: ["香港", "港区", "hong kong", "hongkong", "hk", "hkg"]),
        ProxyRegionDescriptor(id: "tw", label: "台湾", flag: "🇹🇼", aliases: ["台湾", "臺灣", "台北", "taiwan", "tw", "tpe"]),
        ProxyRegionDescriptor(id: "mo", label: "澳门", flag: "🇲🇴", aliases: ["澳门", "澳門", "macao", "macau", "mo", "mfm"]),
        ProxyRegionDescriptor(id: "sg", label: "新加坡", flag: "🇸🇬", aliases: ["新加坡", "狮城", "singapore", "sg", "sin"]),
        ProxyRegionDescriptor(id: "jp", label: "日本", flag: "🇯🇵", aliases: ["日本", "东京", "東京", "大阪", "japan", "jp", "tokyo", "osaka", "nrt"]),
        ProxyRegionDescriptor(id: "kr", label: "韩国", flag: "🇰🇷", aliases: ["韩国", "韓國", "首尔", "korea", "kr", "seoul", "icn"]),
        ProxyRegionDescriptor(id: "us", label: "美国", flag: "🇺🇸", aliases: ["美国", "美國", "洛杉矶", "圣何塞", "西雅图", "纽约", "达拉斯", "芝加哥", "硅谷", "united states", "usa", "america", "us", "lax", "sjc", "sea", "nyc"]),
        ProxyRegionDescriptor(id: "gb", label: "英国", flag: "🇬🇧", aliases: ["英国", "英國", "伦敦", "united kingdom", "britain", "england", "uk", "gb", "london", "lon"]),
        ProxyRegionDescriptor(id: "de", label: "德国", flag: "🇩🇪", aliases: ["德国", "德國", "法兰克福", "germany", "de", "frankfurt", "fra"]),
        ProxyRegionDescriptor(id: "fr", label: "法国", flag: "🇫🇷", aliases: ["法国", "法國", "巴黎", "france", "fr", "paris", "cdg"]),
        ProxyRegionDescriptor(id: "nl", label: "荷兰", flag: "🇳🇱", aliases: ["荷兰", "荷蘭", "阿姆斯特丹", "netherlands", "nl", "amsterdam", "ams"]),
        ProxyRegionDescriptor(id: "ru", label: "俄罗斯", flag: "🇷🇺", aliases: ["俄罗斯", "俄羅斯", "莫斯科", "russia", "ru", "moscow"]),
        ProxyRegionDescriptor(id: "ca", label: "加拿大", flag: "🇨🇦", aliases: ["加拿大", "多伦多", "温哥华", "canada", "ca", "toronto", "yvr"]),
        ProxyRegionDescriptor(id: "au", label: "澳大利亚", flag: "🇦🇺", aliases: ["澳大利亚", "澳洲", "悉尼", "australia", "au", "sydney", "syd"]),
        ProxyRegionDescriptor(id: "id", label: "印尼", flag: "🇮🇩", aliases: ["印度尼西亚", "印尼", "indonesia", "id", "jakarta"]),
        ProxyRegionDescriptor(id: "in", label: "印度", flag: "🇮🇳", aliases: ["印度", "india", "in", "mumbai"]),
        ProxyRegionDescriptor(id: "my", label: "马来西亚", flag: "🇲🇾", aliases: ["马来西亚", "馬來西亞", "马来", "malaysia", "my", "kuala lumpur"]),
        ProxyRegionDescriptor(id: "th", label: "泰国", flag: "🇹🇭", aliases: ["泰国", "泰國", "曼谷", "thailand", "th", "bangkok"]),
        ProxyRegionDescriptor(id: "vn", label: "越南", flag: "🇻🇳", aliases: ["越南", "vietnam", "vn", "hanoi"]),
        ProxyRegionDescriptor(id: "ph", label: "菲律宾", flag: "🇵🇭", aliases: ["菲律宾", "菲律賓", "philippines", "ph", "manila"]),
        ProxyRegionDescriptor(id: "tr", label: "土耳其", flag: "🇹🇷", aliases: ["土耳其", "turkey", "tr", "istanbul"]),
        ProxyRegionDescriptor(id: "ae", label: "阿联酋", flag: "🇦🇪", aliases: ["阿联酋", "迪拜", "emirates", "uae", "dubai", "ae"]),
        ProxyRegionDescriptor(id: "br", label: "巴西", flag: "🇧🇷", aliases: ["巴西", "brazil", "br", "sao paulo"]),
        ProxyRegionDescriptor(id: "ar", label: "阿根廷", flag: "🇦🇷", aliases: ["阿根廷", "argentina", "ar", "buenos aires"]),
        ProxyRegionDescriptor(id: "ch", label: "瑞士", flag: "🇨🇭", aliases: ["瑞士", "switzerland", "ch", "zurich"]),
        ProxyRegionDescriptor(id: "se", label: "瑞典", flag: "🇸🇪", aliases: ["瑞典", "sweden", "se", "stockholm"]),
        ProxyRegionDescriptor(id: "fi", label: "芬兰", flag: "🇫🇮", aliases: ["芬兰", "芬蘭", "finland", "fi", "helsinki"]),
        ProxyRegionDescriptor(id: "pl", label: "波兰", flag: "🇵🇱", aliases: ["波兰", "波蘭", "poland", "pl", "warsaw"]),
        ProxyRegionDescriptor(id: "ua", label: "乌克兰", flag: "🇺🇦", aliases: ["乌克兰", "烏克蘭", "ukraine", "ua", "kyiv"]),
        ProxyRegionDescriptor(id: "cn", label: "中国", flag: "🇨🇳", aliases: ["中国", "中國", "回国", "回國", "china", "cn", "beijing", "shanghai"])
    ]

    private static let providerInfoKeywords: [String] = [
        "官网", "官網", "网址", "網址", "地址", "邮箱", "郵箱", "邮件", "郵件",
        "剩余流量", "剩餘流量", "套餐到期", "过期时间", "過期時間", "到期",
        "重置", "续费", "續費", "客服", "公告", "群组", "群組", "tg群", "telegram"
    ]

    static func isBuiltinPolicy(_ name: String) -> Bool {
        builtinPolicies.contains(name.trimmingCharacters(in: .whitespacesAndNewlines).uppercased())
    }

    static func isProviderInfoNode(_ name: String) -> Bool {
        let lower = name.lowercased()
        return providerInfoKeywords.contains { lower.contains($0) }
    }

    static func match(name: String) -> ProxyRegionDescriptor? {
        let lower = name.lowercased()
        for region in regions {
            if name.contains(region.flag) {
                return region
            }
            for alias in region.aliases {
                if alias.allSatisfy(\.isASCII) && alias.count <= 3 {
                    if matchesASCIIBoundary(lower, token: alias) {
                        return region
                    }
                } else if lower.contains(alias) {
                    return region
                }
            }
        }
        return nil
    }

    private static func matchesASCIIBoundary(_ haystack: String, token: String) -> Bool {
        var searchStart = haystack.startIndex
        while let range = haystack.range(of: token, range: searchStart..<haystack.endIndex) {
            let beforeOK: Bool = {
                if range.lowerBound == haystack.startIndex { return true }
                let ch = haystack[haystack.index(before: range.lowerBound)]
                return !(ch.isASCII && ch.isLetter)
            }()
            let afterOK: Bool = {
                if range.upperBound == haystack.endIndex { return true }
                let ch = haystack[range.upperBound]
                return !(ch.isASCII && ch.isLetter)
            }()
            if beforeOK && afterOK { return true }
            searchStart = range.upperBound
        }
        return false
    }

    /// Groups nodes into Windows-matching sections (`按地区` vs `全部`), including:
    /// - `最近使用` (recent non-info selections present in the current group)
    /// - `链式代理` (exclusive bucket for all `isChain` nodes — never duplicated in region/other sections)
    /// - Region sections (no duplicate nodes, no redundant aggregate `链式代理` meta-group inside normal groups)
    static func buildSections(
        nodes: [ProxyNodeItem],
        mode: ProxiesGroupMode,
        query: String,
        recentNodeNames: [String] = []
    ) -> [ProxySectionModel] {
        // Deduplicate by node name while preserving order, and suppress the redundant
        // `链式代理` meta-group card when individual chains already appear in the group.
        let hasIndividualChains = nodes.contains { $0.isChain && $0.name != chainAggregateGroupName }
        var seenNames = Set<String>()
        var uniqueNodes: [ProxyNodeItem] = []
        for node in nodes {
            if hasIndividualChains && node.name == chainAggregateGroupName {
                continue
            }
            if seenNames.insert(node.name).inserted {
                uniqueNodes.append(node)
            }
        }

        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = q.isEmpty ? uniqueNodes : uniqueNodes.filter {
            $0.name.lowercased().contains(q)
                || $0.protocolName.lowercased().contains(q)
                || $0.regionLabel.lowercased().contains(q)
        }
        guard !filtered.isEmpty else { return [] }

        if mode == .all || !q.isEmpty {
            return [ProxySectionModel(id: "all", title: nil, flag: nil, members: filtered, collapsible: false, expandedByDefault: true)]
        }

        var providerInfo: [ProxyNodeItem] = []
        var chainNodes: [ProxyNodeItem] = []
        var byRegion: [String: [ProxyNodeItem]] = [:]
        var regionOrder: [String] = []
        var others: [ProxyNodeItem] = []
        var eligibleByName: [String: ProxyNodeItem] = [:]

        for node in filtered {
            if !node.isChain && isProviderInfoNode(node.name) {
                providerInfo.append(node)
                continue
            }
            eligibleByName[node.name] = node

            // Chain nodes belong EXCLUSIVELY to the `链式代理` section — never overlap with countries or `其他地区`.
            if node.isChain || node.regionId == "chain" {
                chainNodes.append(node)
            } else if node.regionId != "other" {
                if byRegion[node.regionId] == nil {
                    regionOrder.append(node.regionId)
                }
                byRegion[node.regionId, default: []].append(node)
            } else {
                others.append(node)
            }
        }

        var sections: [ProxySectionModel] = []

        // 1. Recent Used section (up to 4 recently selected nodes present in this group)
        if !recentNodeNames.isEmpty {
            var recentMembers: [ProxyNodeItem] = []
            var seenRecent = Set<String>()
            for name in recentNodeNames {
                guard seenRecent.insert(name).inserted,
                      let item = eligibleByName[name] else { continue }
                recentMembers.append(item)
                if recentMembers.count >= 4 { break }
            }
            if !recentMembers.isEmpty {
                sections.append(ProxySectionModel(
                    id: "recent",
                    title: "最近使用",
                    flag: nil,
                    members: recentMembers,
                    collapsible: true,
                    expandedByDefault: true
                ))
            }
        }

        // 2. Exclusive Proxy Chains section
        if !chainNodes.isEmpty {
            sections.append(ProxySectionModel(
                id: "region-chain",
                title: "链式代理",
                flag: nil,
                members: chainNodes,
                collapsible: true,
                expandedByDefault: true
            ))
        }

        // 3. Country / Region sections (strictly non-chain nodes, no overlap)
        for rid in regionOrder {
            guard let items = byRegion[rid], !items.isEmpty else { continue }
            let first = items[0]
            sections.append(ProxySectionModel(
                id: "region-\(rid)",
                title: first.regionLabel,
                flag: nil,
                members: items,
                collapsible: true,
                expandedByDefault: true
            ))
        }

        if !others.isEmpty {
            sections.append(ProxySectionModel(
                id: "region-other",
                title: "其他地区",
                flag: nil,
                members: others,
                collapsible: true,
                expandedByDefault: true
            ))
        }
        if !providerInfo.isEmpty {
            sections.append(ProxySectionModel(
                id: "provider-info",
                title: "供应商信息",
                flag: nil,
                members: providerInfo,
                collapsible: true,
                expandedByDefault: false
            ))
        }
        return sections
    }
}
