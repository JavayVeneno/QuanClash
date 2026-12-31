import Foundation
@testable import QuanClash

#if canImport(Testing)
import Testing

@Suite("Proxies Toolbar Sorting & Batch Purity Logic")
struct ProxiesToolbarLogicTests {
    @Test("resolveBatchPurityTargets excludes groups, builtins, info rows, duplicates, and fresh nodes")
    func resolveTargetsFiltersPending() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let members = [
            "DIRECT",
            "REJECT",
            "自动选择",
            "剩余流量：120 GB",
            "HK-1",
            "HK-1",
            "JP-1",
            "US-1"
        ]
        let groups: Set<String> = ["自动选择"]
        let scores: [String: Int] = [
            "HK-1": 12,
            "JP-1": 35
        ]
        let sampledAt: [String: Date] = [
            "HK-1": now,
            "JP-1": now.addingTimeInterval(-1200)
        ]

        let pending = AppState.resolveBatchPurityTargets(
            memberNames: members,
            groupNames: groups,
            existingScores: scores,
            existingSampledAt: sampledAt,
            now: now
        )
        #expect(pending == ["JP-1", "US-1"])
    }

    @Test("resolveBatchPurityTargets refreshes all testable nodes when all are fresh")
    func resolveTargetsRefreshesAllWhenFresh() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let pending = AppState.resolveBatchPurityTargets(
            memberNames: ["DIRECT", "HK-1", "JP-1"],
            groupNames: [],
            existingScores: ["HK-1": 10, "JP-1": 20],
            existingSampledAt: ["HK-1": now, "JP-1": now],
            now: now
        )
        #expect(pending == ["HK-1", "JP-1"])
    }

    @Test("sortNodes keeps untested/failed delays last even in descending order")
    func sortNodesByDelayDescending() {
        let nodes = [
            ProxyNodeItem(name: "failed", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil),
            ProxyNodeItem(name: "fast", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil),
            ProxyNodeItem(name: "untested", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil),
            ProxyNodeItem(name: "slow", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil)
        ]
        let sorted = AppState.sortNodes(
            nodes,
            sortType: .delay,
            ascending: false,
            delays: ["failed": -1, "fast": 45, "untested": 0, "slow": 220],
            riskScores: [:]
        )
        #expect(sorted.map(\.name) == ["slow", "fast", "untested", "failed"])
    }

    @Test("sortNodes by purity puts unscored last in both ASC and DESC")
    func sortNodesByPurity() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let nodes = [
            ProxyNodeItem(name: "none1", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil),
            ProxyNodeItem(name: "dirty", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil),
            ProxyNodeItem(name: "clean", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil),
            ProxyNodeItem(name: "stale", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil),
            ProxyNodeItem(name: "mid", protocolName: "ss", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "other", regionLabel: "其他地区", regionFlag: nil)
        ]
        let scores = ["dirty": 78, "clean": 8, "stale": 1, "mid": 36]
        let sampled = ["dirty": now, "clean": now, "stale": now.addingTimeInterval(-900), "mid": now]

        let asc = AppState.sortNodes(
            nodes,
            sortType: .purity,
            ascending: true,
            delays: [:],
            riskScores: scores,
            riskSampledAt: sampled,
            now: now
        )
        #expect(asc.map(\.name) == ["clean", "mid", "dirty", "none1", "stale"])

        let desc = AppState.sortNodes(
            nodes,
            sortType: .purity,
            ascending: false,
            delays: [:],
            riskScores: scores,
            riskSampledAt: sampled,
            now: now
        )
        #expect(desc.map(\.name) == ["dirty", "mid", "clean", "none1", "stale"])
    }
}
#endif
