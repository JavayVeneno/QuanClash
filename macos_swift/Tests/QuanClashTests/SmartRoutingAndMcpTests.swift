import Foundation
@testable import QuanClash

#if canImport(Testing)
import Testing

@Suite("Smart Routing, Subscription Topology & Local MCP Server")
struct SmartRoutingAndMcpTests {
    private let chainedYAML = """
    mixed-port: 7890
    proxies:
      - { name: Relay-01, type: vless, server: 1.1.1.1, port: 443 }
      - { name: Relay-02, type: vless, server: 1.1.1.2, port: 443 }
      - { name: US-Exit-01, type: http, server: 2.2.2.1, port: 8080, dialer-proxy: 前置-机场 }
      - { name: US-Exit-02, type: http, server: 2.2.2.2, port: 8080, dialer-proxy: 前置-机场 }
    proxy-groups:
      - name: 前置-机场
        type: select
        proxies:
          - Relay-01
          - Relay-02
      - name: 落地-US-ISP
        type: select
        proxies:
          - US-Exit-01
          - US-Exit-02
    rules:
      - DOMAIN-SUFFIX,google.com,前置-机场
      - DOMAIN-SUFFIX,youtube.com,前置-机场
      - GEOSITE,cn,DIRECT
      - MATCH,落地-US-ISP
    """

    @Test("RegionMatcher expands countries and classifies guidance nodes")
    func regionMatcherExpandsRegionsAndGuidanceKeywords() {
        #expect(ProxyRegionMatcher.match(name: "SK-静态02🇸🇰「布拉迪斯拉发」 1.2.3.4")?.id == "sk")
        #expect(ProxyRegionMatcher.match(name: "US-静态01🇺🇸「紐約」 1.2.3.4")?.id == "us")
        #expect(!ProxyRegionMatcher.isProviderInfoNode("US-静态01🇺🇸「紐約」 1.2.3.4"))
        #expect(ProxyRegionMatcher.isProviderInfoNode("👉第一步·先选前置（挑绿的节点）"))
    }

    @Test("SubscriptionTopology discovers native chain without cloning")
    func subscriptionTopologyDiscoversNativeChainWithoutCloning() {
        let parsed = ClashConfigParser.parse(yaml: chainedYAML)
        #expect(parsed.rawRules.count == 4)

        let topo = SubscriptionTopologyAnalyzer.analyze(parsed: parsed)
        #expect(topo.isChainedSubscription)
        #expect(topo.chains.count == 1)
        let chain = topo.chains[0]
        #expect(chain.entryGroupName == "前置-机场")
        #expect(chain.exitGroupName == "落地-US-ISP")
        #expect(chain.dualExitRuleCount == 2)
        #expect(chain.exitRequiresDialer)
    }

    @Test("Bundled routing manifest and SmartRoutingEngine compile pure-exit & smart packs")
    func bundledManifestAndSmartRoutingCompiler() throws {
        let manifest = try #require(SmartRoutingEngine.loadBundledManifest())
        #expect(manifest.officialPacks.map(\.id) == ["quanclash-smart", "quanclash-pure-exit"])
        #expect(manifest.communityPacks.map(\.id) == ["metacubex-mrs", "blackmatrix7-ios", "loyalsoldier-clash-rules"])

        // Pure exit removes the 2-domain split and locks MATCH to exit group.
        let pure = try #require(manifest.officialPacks.first { $0.id == "quanclash-pure-exit" })
        let pureOut = SmartRoutingEngine.apply(baseYAML: chainedYAML, pack: pure)
        let pureParsed = ClashConfigParser.parse(yaml: pureOut.yaml)
        #expect(pureParsed.rawRules.contains("IP-CIDR,127.0.0.0/8,DIRECT,no-resolve"))
        #expect(!pureParsed.rawRules.contains { $0.contains("前置-机场") })
        #expect(pureParsed.rawRules.last == "MATCH,落地-US-ISP")

        // Smart pack binds AI/ops/google to exit and media/telegram to entry.
        let smart = try #require(manifest.officialPacks.first { $0.id == "quanclash-smart" })
        let smartOut = SmartRoutingEngine.apply(baseYAML: chainedYAML, pack: smart)
        #expect(smartOut.resolvedTargetsByGroup["ai"] == "落地-US-ISP")
        #expect(smartOut.resolvedTargetsByGroup["ops"] == "落地-US-ISP")
        #expect(smartOut.resolvedTargetsByGroup["google"] == "落地-US-ISP")
        #expect(smartOut.resolvedTargetsByGroup["media"] == "前置-机场")
        #expect(smartOut.resolvedTargetsByGroup["telegram"] == "前置-机场")
        #expect(smartOut.usedOfflineGeoFallback > 0)
    }

    @Test("Local loopback MCP server enforces Bearer auth, serves 12 tools, and guards writes")
    func mcpServerLoopbackAuthToolsAndWriteGuard() async throws {
        let server = QuanClashMcpServer()
        var wroteMode: String? = nil
        server.toolHandler = { name, args in
            if name == "quanclash_get_status" {
                return .success(["engine": "seraph", "mode": "rule"])
            }
            if name == "quanclash_switch_mode" {
                wroteMode = args["mode"] as? String
                return .success(["ok": true, "mode": wroteMode ?? ""])
            }
            return .failure(.init(message: "unexpected", status: "error"))
        }

        let token = "swift-mcp-secret-token"
        try server.start(port: 0, token: token, allowWrite: false)
        defer { server.stop() }
        let port = server.boundPort
        #expect(port > 0)

        func post(_ body: [String: Any], authToken: String?) async throws -> (Int, [String: Any]) {
            let url = URL(string: "http://127.0.0.1:\(port)/mcp")!
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let authToken {
                req.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
            }
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as! HTTPURLResponse).statusCode
            let json = (try JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            return (code, json)
        }

        let (unauthCode, _) = try await post(["jsonrpc": "2.0", "id": 1, "method": "tools/list"], authToken: "bad")
        #expect(unauthCode == 401)

        let (listCode, listJSON) = try await post(["jsonrpc": "2.0", "id": 2, "method": "tools/list"], authToken: token)
        #expect(listCode == 200)
        let tools = ((listJSON["result"] as? [String: Any])?["tools"] as? [[String: Any]]) ?? []
        #expect(tools.count == 12)

        let (_, readJSON) = try await post([
            "jsonrpc": "2.0",
            "id": 3,
            "method": "tools/call",
            "params": ["name": "quanclash_get_status", "arguments": [:] as [String: Any]]
        ], authToken: token)
        let readResult = readJSON["result"] as? [String: Any]
        #expect(readResult?["isError"] == nil)

        let (_, deniedJSON) = try await post([
            "jsonrpc": "2.0",
            "id": 4,
            "method": "tools/call",
            "params": ["name": "quanclash_switch_mode", "arguments": ["mode": "global"]]
        ], authToken: token)
        #expect((deniedJSON["result"] as? [String: Any])?["isError"] as? Bool == true)
        #expect(wroteMode == nil)

        server.updateSecurity(token: token, allowWrite: true)
        let (_, okJSON) = try await post([
            "jsonrpc": "2.0",
            "id": 5,
            "method": "tools/call",
            "params": ["name": "quanclash_switch_mode", "arguments": ["mode": "global"]]
        ], authToken: token)
        #expect((okJSON["result"] as? [String: Any])?["isError"] == nil)
        #expect(wroteMode == "global")
    }
}
#endif
