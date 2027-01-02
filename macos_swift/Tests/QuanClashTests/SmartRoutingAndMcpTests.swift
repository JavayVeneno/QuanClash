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

    @Test("Zero-indent, four-space, and bare-dash proxy-groups validate live in Seraph and support native chain changeProxy")
    func zeroIndentAndSmartRoutingLiveSeraphValidation() async throws {
        guard let seraphBin = CoreIPCClient.discoverCoreBinary(engine: .seraph) else {
            return
        }
        let manifest = try #require(SmartRoutingEngine.loadBundledManifest())
        let pure = try #require(manifest.officialPacks.first { $0.id == "quanclash-pure-exit" })
        let smart = try #require(manifest.officialPacks.first { $0.id == "quanclash-smart" })
        let loyal = try #require(manifest.communityPacks.first { $0.id == "loyalsoldier-clash-rules" })

        let zeroIndent2Space = """
        mixed-port: 7890
        proxies:
        - name: Relay-01
          type: vless
          server: 127.0.0.1
          port: 18443
          uuid: 00000000-0000-0000-0000-000000000001
        - name: Relay-02
          type: vless
          server: 127.0.0.1
          port: 18444
          uuid: 00000000-0000-0000-0000-000000000002
        - name: US-Exit-01
          type: http
          server: 127.0.0.1
          port: 18081
          dialer-proxy: 前置-机场
        - name: US-Exit-02
          type: http
          server: 127.0.0.1
          port: 18082
          dialer-proxy: 前置-机场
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
        - MATCH,落地-US-ISP
        """

        let zeroIndent4Space = """
        mixed-port: 7890
        proxies:
        - name: Node-A
          type: http
          server: 127.0.0.1
          port: 18083
        - name: Node-B
          type: http
          server: 127.0.0.1
          port: 18084
        proxy-groups:
        - name: "选择出口"
          type: "select"
          proxies:
            - DIRECT
            - "Node-A"
            - "Node-B"
        rules:
          - GEOSITE,CN,DIRECT
          - "MATCH,选择出口"
        """

        let bareDash2Space = """
        mixed-port: 7890
        proxies:
          -
            name: Node-C
            type: http
            server: 127.0.0.1
            port: 18085
        proxy-groups:
          -
            name: '🌐 默认代理'
            type: select
            proxies:
              - Node-C
              - DIRECT
        rules:
          - MATCH,🌐 默认代理
        """

        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("qc-sr-indent-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let client = CoreIPCClient()
        defer { client.stop() }
        try await client.start(coreBinaryURL: seraphBin, connectTimeoutSeconds: 6.0)
        _ = try await client.invokeJSONString(
            method: .initClash,
            encodable: CoreInitParams(homeDir: tmpDir.path, version: 1)
        )

        let profileId = UUID()
        let customChain = ProxyChainModel(
            profileId: profileId,
            name: "测试链式1",
            enabled: true,
            entryNodes: ["Relay-01"],
            exitNodes: ["US-Exit-01"]
        )

        let fixtures: [(String, String, [ProxyChainModel])] = [
            ("zero2", zeroIndent2Space, [customChain]),
            ("zero4", zeroIndent4Space, []),
            ("bare2", bareDash2Space, []),
        ]

        for (label, baseYAML, chains) in fixtures {
            for pack in [pure, smart, loyal] {
                let routed = SmartRoutingEngine.apply(baseYAML: baseYAML, pack: pack)
                if pack.id == pure.id {
                    #expect(routed.addedGroupNames.isEmpty)
                } else {
                    #expect(!routed.addedGroupNames.isEmpty)
                }
                let runtimeYAML = ProxyChainYAMLGenerator.prepareRuntimeYAML(
                    baseYAML: routed.yaml,
                    chains: chains,
                    mixedPort: 0,
                    outboundMode: .rule,
                    enableDefaultDNS: true,
                    dnsSecurityMode: .proxyOnly
                )
                let cfgURL = tmpDir.appendingPathComponent("config.yaml")
                try runtimeYAML.write(to: cfgURL, atomically: true, encoding: .utf8)

                let valRaw = try await client.invoke(method: .validateConfig, data: cfgURL.path)
                let valObj = try JSONSerialization.jsonObject(with: valRaw) as? [String: Any]
                let valErr = valObj?["data"] as? String ?? ""
                #expect(valErr.isEmpty, "validateConfig failed for \(label)+\(pack.id): \(valErr)")

                if label == "zero2" && pack.id == smart.id {
                    let setupRaw = try await client.invokeJSONString(
                        method: .setupConfig,
                        encodable: CoreSetupParams(selectedMap: [:], testURL: ProxyChainYAMLGenerator.defaultTestURL)
                    )
                    let setupObj = try JSONSerialization.jsonObject(with: setupRaw) as? [String: Any]
                    let setupErr = setupObj?["data"] as? String ?? ""
                    #expect(setupErr.isEmpty, "setupConfig failed: \(setupErr)")

                    let proxiesRaw = try await client.invoke(method: .getProxies)
                    let proxiesObj = try JSONSerialization.jsonObject(with: proxiesRaw) as? [String: Any]
                    let proxiesData = (proxiesObj?["data"] as? [String: Any])?["proxies"] as? [String: Any] ?? [:]
                    #expect(proxiesData["前置-机场"] != nil)
                    #expect(proxiesData["落地-US-ISP"] != nil)
                    #expect(proxiesData["🤖 AI 与开发"] != nil)

                    for (g, target) in [
                        ("前置-机场", "Relay-02"),
                        ("落地-US-ISP", "US-Exit-02"),
                        ("🤖 AI 与开发", "前置-机场")
                    ] {
                        let chRaw = try await client.invokeJSONString(
                            method: .changeProxy,
                            encodable: CoreChangeProxyParams(groupName: g, proxyName: target)
                        )
                        let chObj = try JSONSerialization.jsonObject(with: chRaw) as? [String: Any]
                        let chErr = chObj?["data"] as? String ?? ""
                        #expect(chErr.isEmpty, "changeProxy(\(g) -> \(target)) failed: \(chErr)")
                    }
                }
            }
        }
    }

    @MainActor
    @Test("AppState.activateRoutingPack updates proxyGroups and selectedGroupName immediately")
    func appStateActivateRoutingPackUpdatesProxyGroups() async throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("qc-sr-appstate-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let suiteName = "qc-sr-test-\(UUID().uuidString)"
        let testDefaults = try #require(UserDefaults(suiteName: suiteName))
        defer { testDefaults.removePersistentDomain(forName: suiteName) }
        let storage = ProfileStorage(customBaseDirectory: tmpDir)
        let state = AppState(storage: storage, startBackgroundTasks: false, userDefaults: testDefaults)
        let yaml = """
        mixed-port: 7890
        proxies:
        - name: Relay-01
          type: http
          server: 127.0.0.1
          port: 18081
        - name: US-Exit-01
          type: http
          server: 127.0.0.1
          port: 18082
          dialer-proxy: 前置-机场
        proxy-groups:
        - name: 前置-机场
          type: select
          proxies:
          - Relay-01
        - name: 落地-US-ISP
          type: select
          proxies:
          - US-Exit-01
        rules:
        - DOMAIN-SUFFIX,google.com,前置-机场
        - MATCH,落地-US-ISP
        """
        let fixtureURL = tmpDir.appendingPathComponent("test-chained.yaml")
        try yaml.write(to: fixtureURL, atomically: true, encoding: .utf8)
        let ok = state.importLocalYAMLFile(from: fixtureURL, customLabel: "test-chained")
        #expect(ok)
        #expect(state.discoveredSubscriptionChains.first?.hasDualExitSplit == true)

        state.activateRoutingPack("quanclash-smart")
        #expect(state.proxyGroups.contains { $0.name == "🤖 AI 与开发" })
        #expect(state.proxyGroups.contains { $0.name == "前置-机场" })
        #expect(state.proxyGroups.contains { $0.name == "落地-US-ISP" })
        #expect(state.selectedGroupName == state.proxyGroups.first?.name)
        #expect(state.selectedGroupName != "前置-机场")
        #expect(state.discoveredSubscriptionChains.first?.hasDualExitSplit == false)
    }

    @Test("All local profiles validate cleanly in Seraph with pure-exit and smart routing packs")
    func validateRealLocalProfilesInSeraphIfPresent() async throws {
        guard let seraphBin = CoreIPCClient.discoverCoreBinary(engine: .seraph) else { return }
        let profilesDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/QuanClash/profiles", isDirectory: true)
        guard FileManager.default.fileExists(atPath: profilesDir.path) else { return }
        let files = (try? FileManager.default.contentsOfDirectory(at: profilesDir, includingPropertiesForKeys: nil))?
            .filter { $0.pathExtension == "yaml" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent } ?? []
        guard !files.isEmpty else { return }

        let manifest = try #require(SmartRoutingEngine.loadBundledManifest())
        let packs = manifest.officialPacks + manifest.communityPacks

        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("qc-sr-real-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let client = CoreIPCClient()
        defer { client.stop() }
        try await client.start(coreBinaryURL: seraphBin, connectTimeoutSeconds: 6.0)
        _ = try await client.invokeJSONString(
            method: .initClash,
            encodable: CoreInitParams(homeDir: tmpDir.path, version: 1)
        )

        for file in files {
            let baseYAML = try String(contentsOf: file, encoding: .utf8)
            for pack in packs {
                let routed = SmartRoutingEngine.apply(baseYAML: baseYAML, pack: pack)
                let runtimeYAML = ProxyChainYAMLGenerator.prepareRuntimeYAML(
                    baseYAML: routed.yaml,
                    chains: [],
                    mixedPort: 0,
                    outboundMode: .rule,
                    enableDefaultDNS: true,
                    dnsSecurityMode: .proxyOnly
                )
                let cfgURL = tmpDir.appendingPathComponent("config.yaml")
                try runtimeYAML.write(to: cfgURL, atomically: true, encoding: .utf8)
                let valRaw = try await client.invoke(method: .validateConfig, data: cfgURL.path)
                let valObj = try JSONSerialization.jsonObject(with: valRaw) as? [String: Any]
                let valErr = valObj?["data"] as? String ?? ""
                #expect(valErr.isEmpty, "Real profile \(file.lastPathComponent) + \(pack.id) failed: \(valErr)")
            }
        }
    }
}
#endif
