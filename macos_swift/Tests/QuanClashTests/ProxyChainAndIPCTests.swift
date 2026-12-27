import AppKit
import Darwin
import Foundation
import SwiftUI
@testable import QuanClash

#if canImport(Testing)
import Testing

private let sampleValidClashYAML = """
mixed-port: 7890
mode: rule

proxies:
  - { name: "🇭🇰 香港 A1 · IPLC", type: hysteria2, server: hk1.example.net, port: 443, udp: true }
  - { name: "🇭🇰 香港 B2 · BGP", type: vless, server: hk2.example.net, port: 443, udp: true }
  - { name: "🇭🇰 香港 C3 · CMI", type: trojan, server: hk3.example.net, port: 443, udp: true }
  - { name: "🇯🇵 东京 01 · 软银", type: trojan, server: jp1.example.net, port: 443, udp: true }
  - { name: "🇯🇵 大阪 02 · IIJ", type: vless, server: jp2.example.net, port: 443, udp: true }
  - { name: "🇸🇬 新加坡 01 · 狮城", type: hysteria2, server: sg1.example.net, port: 443, udp: true }
  - { name: "🇺🇸 洛杉矶住宅家宽", type: vless, server: us1.example.net, port: 443, udp: true }
  - { name: "🇺🇸 纽约原生 IP", type: trojan, server: us2.example.net, port: 443, udp: true }
  - { name: "🇺🇸 硅谷解锁节点", type: ss, server: us3.example.net, port: 8388, udp: false }
  - { name: "🇬🇧 伦敦原生住宅", type: vless, server: gb1.example.net, port: 443, udp: true }
  - { name: "🇩🇪 法兰克福 01", type: vmess, server: de1.example.net, port: 443, udp: true }
  - { name: "剩余流量：357.4 GB", type: ss, server: 127.0.0.1, port: 80, udp: false }

proxy-groups:
  - name: "国外流量"
    type: select
    proxies:
      - "自动选择"
      - "🇭🇰 香港 A1 · IPLC"
      - "🇭🇰 香港 B2 · BGP"
      - "🇭🇰 香港 C3 · CMI"
      - "🇯🇵 东京 01 · 软银"
      - "🇯🇵 大阪 02 · IIJ"
      - "🇸🇬 新加坡 01 · 狮城"
      - "🇺🇸 洛杉矶住宅家宽"
      - "🇺🇸 纽约原生 IP"
      - "🇺🇸 硅谷解锁节点"
      - "🇬🇧 伦敦原生住宅"
      - "🇩🇪 法兰克福 01"
      - "剩余流量：357.4 GB"
      - "DIRECT"
  - name: "自动选择"
    type: url-test
    url: "https://www.gstatic.com/generate_204"
    proxies:
      - "🇭🇰 香港 A1 · IPLC"
      - "🇯🇵 东京 01 · 软银"
      - "🇸🇬 新加坡 01 · 狮城"
  - name: "AI 专用"
    type: select
    proxies:
      - "🇺🇸 洛杉矶住宅家宽"
      - "🇺🇸 纽约原生 IP"
      - "🇯🇵 东京 01 · 软银"
  - name: "流媒体解锁"
    type: select
    proxies:
      - "🇭🇰 香港 B2 · BGP"
      - "🇯🇵 大阪 02 · IIJ"
      - "🇺🇸 硅谷解锁节点"
      - "🇬🇧 伦敦原生住宅"
"""

private let sampleBackupYAML = """
proxies:
  - { name: "🇯🇵 东京低延迟 01", type: vless, server: jp-bak.example.org, port: 443, udp: true }
  - { name: "🇸🇬 新加坡备用 02", type: trojan, server: sg-bak.example.org, port: 443, udp: true }

proxy-groups:
  - name: "Proxy"
    type: select
    proxies:
      - "🇯🇵 东京低延迟 01"
      - "🇸🇬 新加坡备用 02"
      - "DIRECT"
"""

@Test func clashYAMLParserExtractsRealNodesGroupsAndRegions() {
    let parsed = ClashConfigParser.parse(yaml: sampleValidClashYAML)
    #expect(parsed.nodes.count == 12)
    #expect(parsed.groups.count == 4)
    #expect(parsed.groups[0].name == "国外流量")
    #expect(parsed.groups[0].type == .selector)
    #expect(parsed.groups[1].type == .urlTest)

    let hk = parsed.nodes.first(where: { $0.name.contains("香港 A1") })
    #expect(hk?.regionId == "hk")
    #expect(hk?.regionFlag == "🇭🇰")
    #expect(hk?.supportsUdp == true)

    let usNonUdp = parsed.nodes.first(where: { $0.name.contains("硅谷") })
    #expect(usNonUdp?.supportsUdp == false)

    let info = ClashConfigParser.parseSubscriptionUserInfo("upload=10737418240; download=142337890713; total=536870912000; expire=1829400000")
    #expect(info != nil)
    #expect(info?.hasTraffic == true)
    #expect((info?.usedPercent ?? 0) > 25.0)
}

@Test @MainActor func proxyChainWorkbenchDnDReorderUndoApplyWorkflow() throws {
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qc-test-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }

    let yamlURL = tmpDir.appendingPathComponent("main.yaml")
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
    try sampleValidClashYAML.write(to: yamlURL, atomically: true, encoding: .utf8)

    let store = ProfileStorage(customBaseDirectory: tmpDir.appendingPathComponent("store", isDirectory: true))
    let state = AppState(storage: store, startBackgroundTasks: false)

    // 1. Starts genuinely empty (zero hardcoded fake state)
    #expect(state.profiles.isEmpty)
    #expect(state.proxyGroups.isEmpty)
    #expect(state.availableNodeNames.isEmpty)

    // 2. Import real local YAML profile
    #expect(state.importLocalYAMLFile(from: yamlURL, customLabel: "主力 IPLC 专线"))
    #expect(state.profiles.count == 1)
    #expect(state.proxyGroups.count == 4)
    #expect(state.availableNodeNames.count == 12)

    // 3. Create new chain
    guard let chain = state.createNewChain() else {
        Issue.record("Failed to create chain")
        return
    }
    let cid = chain.id

    // 4. Drag nodes from pool into Entry & Exit
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇭🇰 香港 A1 · IPLC", to: .entry, from: .pool))
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇯🇵 东京 01 · 软银", to: .entry, from: .pool))
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇺🇸 洛杉矶住宅家宽", to: .exit, from: .pool))
    #expect(state.isChainDirty(cid))
    #expect(state.workingChain(for: cid)?.entryNodes == ["🇭🇰 香港 A1 · IPLC", "🇯🇵 东京 01 · 软银"])

    // 5. Reorder Entry nodes (via drag-insertBefore AND explicit reorder)
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇯🇵 东京 01 · 软银", to: .entry, from: .entry, insertBefore: "🇭🇰 香港 A1 · IPLC"))
    #expect(state.workingChain(for: cid)?.entryNodes == ["🇯🇵 东京 01 · 软银", "🇭🇰 香港 A1 · IPLC"])

    state.reorderChainNode(chainId: cid, isEntry: true, from: 0, to: 1)
    #expect(state.workingChain(for: cid)?.entryNodes == ["🇭🇰 香港 A1 · IPLC", "🇯🇵 东京 01 · 软银"])

    // 6. Move node across sides: Entry → Exit
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇯🇵 东京 01 · 软银", to: .exit, from: .entry))
    #expect(state.workingChain(for: cid)?.entryNodes == ["🇭🇰 香港 A1 · IPLC"])
    #expect(state.workingChain(for: cid)?.exitNodes == ["🇺🇸 洛杉矶住宅家宽", "🇯🇵 东京 01 · 软银"])

    // 7. Undo / Discard draft restores applied empty chain
    state.discardChainDraft(id: cid)
    #expect(!state.isChainDirty(cid))
    #expect(state.workingChain(for: cid)?.entryNodes.isEmpty == true)

    // 8. Re-orchestrate, rename, change strategy, and Apply
    state.updateChainDraft(id: cid) {
        $0.name = "AI 住宅纯净链"
        $0.entryStrategy = .urlTest
        $0.exitStrategy = .select
    }
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇭🇰 香港 A1 · IPLC", to: .entry, from: .pool))
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇯🇵 东京 01 · 软银", to: .entry, from: .pool))
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇺🇸 洛杉矶住宅家宽", to: .exit, from: .pool))
    #expect(state.addOrMoveChainNode(chainId: cid, nodeName: "🇺🇸 纽约原生 IP", to: .exit, from: .pool))
    #expect(state.isChainDirty(cid))

    #expect(state.applyChainDraft(id: cid))
    #expect(!state.isChainDirty(cid))

    // 9. Verify chain is injected into real Proxy Groups (`链式代理` + primary selector `国外流量`)
    #expect(state.proxyGroups.contains(where: { $0.name == chainAggregateGroupName }))
    let foreign = state.proxyGroups.first(where: { $0.name == "国外流量" })
    #expect(foreign?.memberNames.contains("AI 住宅纯净链") == true)

    // 10. Set as current egress & verify Dashboard active chain state
    #expect(state.setChainAsCurrentEgress(id: cid))
    #expect(state.currentActiveChain?.groupName == "AI 住宅纯净链")

    let yaml = ProxyChainYAMLGenerator.render(chain: state.appliedChain(for: cid)!)
    #expect(yaml.contains("dialer-proxy: \"AI 住宅纯净链 · 入口\""))
}

@Test @MainActor func captureVerificationScreenshotsAt1200x780IfRequested() throws {
    guard let outDirPath = ProcessInfo.processInfo.environment["QUANCLASH_VERIFY_SCREENSHOT_DIR"],
          !outDirPath.isEmpty else {
        return
    }

    let outDir = URL(fileURLWithPath: outDirPath, isDirectory: true)
    try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

    // Initialize AppKit headless offscreen graphics context for true SwiftUI rendering
    _ = NSApplication.shared

    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qc-snap-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

    let store = ProfileStorage(customBaseDirectory: tmpDir.appendingPathComponent("store", isDirectory: true))
    let state = AppState(storage: store, startBackgroundTasks: false)
    state.themeMode = .light

    func renderPNG(_ filename: String) throws {
        let rootView = MainShellView(state: state, onToggleMenuPopover: {})
            .frame(width: 1200, height: 780)
        let hosting = NSHostingView(rootView: rootView)
        hosting.appearance = NSAppearance(named: state.themeMode.isDark ? .darkAqua : .aqua)
        hosting.frame = NSRect(x: 0, y: 0, width: 1200, height: 780)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 780),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: state.themeMode.isDark ? .darkAqua : .aqua)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        hosting.layoutSubtreeIfNeeded()

        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
            Issue.record("Failed to allocate bitmap rep for \(filename)")
            return
        }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            Issue.record("Failed to encode PNG for \(filename)")
            return
        }
        try pngData.write(to: outDir.appendingPathComponent(filename))
        window.orderOut(nil)
    }

    // Snapshot 0: Genuine Empty State (no profiles imported yet)
    state.currentPage = .proxies
    try renderPNG("00_empty_proxies.png")

    // Populate with real parsed YAML profiles (1 remote-metadata + 2 local files) for visual verification
    let p1URL = tmpDir.appendingPathComponent("iplc.yaml")
    let p2URL = tmpDir.appendingPathComponent("backup.yaml")
    try sampleValidClashYAML.write(to: p1URL, atomically: true, encoding: .utf8)
    try sampleBackupYAML.write(to: p2URL, atomically: true, encoding: .utf8)

    #expect(state.importLocalYAMLFile(from: p1URL, customLabel: "主力 IPLC 专线订阅"))
    #expect(state.importLocalYAMLFile(from: p2URL, customLabel: "日本软银低延迟备用"))
    #expect(state.importLocalYAMLFile(from: p2URL, customLabel: "自建 Reality 家宽"))

    // Attach realistic Subscription-Userinfo metadata to Profile 0 to verify ring & progress UI
    if !state.profiles.isEmpty {
        state.profiles[0].sourceType = .url
        state.profiles[0].url = "https://sub.quanclash.net/api/v1/client/subscribe?token=secret999"
        state.profiles[0].autoUpdate = true
        state.profiles[0].autoUpdateHours = 12
        state.profiles[0].subscriptionInfo = ClashConfigParser.parseSubscriptionUserInfo(
            "upload=15360000000; download=137640000000; total=536870912000; expire=\(Int64(Date().timeIntervalSince1970 + 24 * 86400))"
        )
        state.saveStoreToDisk()
    }

    // Seed measured delays on nodes to verify color-coded latency display
    state.nodeDelays = [
        "🇭🇰 香港 A1 · IPLC": 46,
        "🇭🇰 香港 B2 · BGP": 54,
        "🇭🇰 香港 C3 · CMI": 62,
        "🇯🇵 东京 01 · 软银": 68,
        "🇯🇵 大阪 02 · IIJ": 74,
        "🇸🇬 新加坡 01 · 狮城": 82,
        "🇺🇸 洛杉矶住宅家宽": 148,
        "🇺🇸 纽约原生 IP": 168,
        "🇺🇸 硅谷解锁节点": 152,
        "🇬🇧 伦敦原生住宅": 212,
        "🇩🇪 法兰克福 01": -1
    ]
    state.nodeRiskScores = [
        "🇺🇸 洛杉矶住宅家宽": 5,
        "🇭🇰 香港 A1 · IPLC": 14
    ]

    // Create & apply Chain 1, create Chain 2 with unsaved draft after DnD + reorder!
    if let c1 = state.createNewChain() {
        state.updateChainDraft(id: c1.id) {
            $0.name = "AI 住宅纯净链"
            $0.entryStrategy = .urlTest
            $0.exitStrategy = .select
        }
        state.addOrMoveChainNode(chainId: c1.id, nodeName: "🇭🇰 香港 A1 · IPLC", to: .entry, from: .pool)
        state.addOrMoveChainNode(chainId: c1.id, nodeName: "🇯🇵 东京 01 · 软银", to: .entry, from: .pool)
        state.addOrMoveChainNode(chainId: c1.id, nodeName: "🇺🇸 洛杉矶住宅家宽", to: .exit, from: .pool)
        state.addOrMoveChainNode(chainId: c1.id, nodeName: "🇺🇸 纽约原生 IP", to: .exit, from: .pool)
        state.applyChainDraft(id: c1.id)
        state.setChainAsCurrentEgress(id: c1.id)
    }

    // Snapshot 1: Dashboard (Light)
    state.toastMessage = nil
    state.currentPage = .dashboard
    try renderPNG("01_dashboard_light.png")

    // Snapshot 2: Proxies (Card View + Region Sections + Group Tabs)
    state.toastMessage = nil
    state.currentPage = .proxies
    state.selectGroup("国外流量")
    state.proxiesGroupMode = .region
    state.proxiesLayoutMode = .card
    try renderPNG("02_proxies_cards.png")

    // Snapshot 3: Proxies (List View + Chain Group Banner)
    state.toastMessage = nil
    state.selectGroup(chainAggregateGroupName)
    state.proxiesLayoutMode = .list
    try renderPNG("03_proxies_list.png")

    // Snapshot 4: Profiles (3D Stacked Carousel)
    state.toastMessage = nil
    state.currentPage = .profiles
    try renderPNG("04_profiles_carousel.png")

    // Snapshot 5: Proxy Chains Workbench (Unsaved Draft after DnD + Reorder)
    state.toastMessage = nil
    state.currentPage = .chains
    if let cid = state.chainsForActiveProfile.first?.id {
        state.selectedChainId = cid
        state.reorderChainNode(chainId: cid, isEntry: true, from: 0, to: 1)
        state.addOrMoveChainNode(chainId: cid, nodeName: "🇸🇬 新加坡 01 · 狮城", to: .entry, from: .pool)
    }
    try renderPNG("05_chains_dirty_draft.png")

    // Snapshot 6: Proxy Chains Workbench (After Apply — clean saved state)
    if let cid = state.chainsForActiveProfile.first?.id {
        state.applyChainDraft(id: cid)
    }
    try renderPNG("06_chains_applied.png")

    // Snapshot 7: Dashboard (Dark Velvet check)
    state.toastMessage = nil
    state.themeMode = .dark
    state.currentPage = .dashboard
    try renderPNG("07_dashboard_dark.png")
}

@Test func proxyChainYAMLMergeProducesValidSingleSectionMihomoYAML() {
    let blockStyleYAML = """
    mixed-port: 7890
    mode: rule

    proxies:
      - name: "🇭🇰 香港 A1"
        type: hysteria2
        server: hk1.example.net
        port: 443
        password: secret-password
        udp: true
      - { name: "🇯🇵 东京 01", type: trojan, server: jp1.example.net, port: 443, password: jp-pw, udp: true }
      - name: "🇺🇸 洛杉矶家宽"
        type: vless
        server: us1.example.net
        port: 443
        uuid: 11111111-2222-3333-4444-555555555555
        udp: true

    proxy-groups:
      - name: "国外流量"
        type: select
        proxies:
          - "🇭🇰 香港 A1"
          - "DIRECT"
      - name: "自动选择"
        type: url-test
        url: "https://www.gstatic.com/generate_204"
        proxies:
          - "🇭🇰 香港 A1"

    rules:
      - MATCH,国外流量
    """

    let profileId = UUID()
    let multiChain = ProxyChainModel(
        profileId: profileId,
        name: "AI 住宅链",
        enabled: true,
        entryStrategy: .urlTest,
        exitStrategy: .fallback,
        entryNodes: ["🇭🇰 香港 A1", "🇯🇵 东京 01"],
        exitNodes: ["🇺🇸 洛杉矶家宽"],
        failurePolicy: .block
    )

    let merged = ProxyChainYAMLGenerator.mergeIntoBaseYAML(baseYAML: blockStyleYAML, chains: [multiChain])

    // Must not duplicate top-level `proxies:` or `proxy-groups:` keys
    let topLevelProxiesCount = merged.components(separatedBy: .newlines).filter { $0 == "proxies:" }.count
    let topLevelGroupsCount = merged.components(separatedBy: .newlines).filter { $0 == "proxy-groups:" }.count
    #expect(topLevelProxiesCount == 1)
    #expect(topLevelGroupsCount == 1)

    // Cloned exit node keeps real protocol/server/uuid and sets dialer-proxy without fake `source:` key
    #expect(!merged.contains("source:"))
    #expect(merged.contains("name: \"AI 住宅链\""))
    #expect(merged.contains("uuid: 11111111-2222-3333-4444-555555555555"))
    #expect(merged.contains("dialer-proxy: \"AI 住宅链 · 入口\""))

    // Entry group is hidden and chain is injected into `国外流量` select group + `链式代理` aggregate group
    #expect(merged.contains("name: \"AI 住宅链 · 入口\""))
    #expect(merged.contains("hidden: true"))
    #expect(merged.contains("name: \"\(chainAggregateGroupName)\""))

    // Reparse merged YAML and verify Mihomo-equivalent structure
    let reparsed = ClashConfigParser.parse(yaml: merged)
    let clonedExit = reparsed.nodes.first(where: { $0.name == "AI 住宅链" })
    #expect(clonedExit != nil)
    #expect(clonedExit?.server == "us1.example.net")
    #expect(clonedExit?.existingDialer == "AI 住宅链 · 入口")

    let foreign = reparsed.groups.first(where: { $0.name == "国外流量" })
    #expect(foreign?.memberNames.contains("AI 住宅链") == true)
    #expect(foreign?.memberNames.contains(chainAggregateGroupName) == true)
}

@Test func coreModelsEncodeNonNilTunSchemaAndDecodeConnectionsSnapshot() throws {
    let update = CoreUpdateParams(
        tun: CoreTunSchema(
            enable: true,
            device: "utun3",
            stack: "mixed",
            dnsHijack: ["any:53"],
            autoRoute: true,
            routeAddress: []
        ),
        allowLan: false,
        mixedPort: 7890,
        mode: "rule",
        unifiedDelay: true
    )
    let encoded = try JSONEncoder().encode(update)
    let jsonObj = try JSONSerialization.jsonObject(with: encoded) as? [String: Any]
    let tunObj = jsonObj?["tun"] as? [String: Any]
    #expect(tunObj?["device"] as? String == "utun3")
    #expect(tunObj?["route-address"] as? [String] == [])

    let connJSON = """
    {
      "uploadTotal": 1024,
      "downloadTotal": 8192,
      "connections": [
        {
          "id": "conn-1",
          "upload": 256,
          "download": 4096,
          "chains": ["AI 住宅链", "国外流量"],
          "rule": "DOMAIN-SUFFIX",
          "rulePayload": "openai.com",
          "metadata": {
            "network": "tcp",
            "type": "HTTP",
            "destinationIP": "104.18.32.47",
            "destinationPort": "443",
            "host": "api.openai.com",
            "process": "Cursor"
          }
        }
      ]
    }
    """
    let snap = try JSONDecoder().decode(CoreConnectionsSnapshot.self, from: Data(connJSON.utf8))
    #expect(snap.connections?.count == 1)
    #expect(snap.connections?.first?.metadata?.host == "api.openai.com")
    #expect(snap.connections?.first?.chains?.first == "AI 住宅链")

    // Verify backwards compatibility when store.json lacks appFlowRules
    let legacyStoreJSON = #"{"profiles":[],"chains":[]}"#
    let decodedStore = try JSONDecoder().decode(PersistedStoreSnapshot.self, from: Data(legacyStoreJSON.utf8))
    #expect(decodedStore.appFlowRules.isEmpty)
}

@Test func coreIPCClientHandlesRoundTripAndTimeoutWithoutDeadlock() async throws {
    let sockPath = "/tmp/qc_ipc_\(UUID().uuidString.prefix(8)).sock"
    let client = CoreIPCClient(socketPath: sockPath)
    defer { client.stop() }

    // Connect a mock peer on a background thread that answers `getVersion` and ignores `forceGc` (to test timeout).
    let listenTask = Task {
        try await client.startListeningOnly(timeoutSeconds: 3.0)
    }

    try await Task.sleep(nanoseconds: 120_000_000)

    let peerQueue = DispatchQueue(label: "test.ipc.peer")
    peerQueue.async {
        let fd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        defer { Darwin.close(fd) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(sockPath.utf8)
        withUnsafeMutableBytes(of: &addr.sun_path) { buf in
            buf.initializeMemory(as: UInt8.self, repeating: 0)
            for (i, b) in bytes.enumerated() { buf[i] = b }
        }
        let rc = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard rc == 0 else { return }

        // Read first frame (`getVersion`) and echo a valid ActionResult frame back
        var lenBytes = [UInt8](repeating: 0, count: 4)
        guard Darwin.read(fd, &lenBytes, 4) == 4 else { return }
        let reqLen = lenBytes.withUnsafeBytes { Int($0.load(as: UInt32.self).littleEndian) }
        var reqBuf = Data(count: reqLen)
        let readOK = reqBuf.withUnsafeMutableBytes { rawPtr -> Bool in
            guard let base = rawPtr.baseAddress else { return false }
            var got = 0
            while got < reqLen {
                let n = Darwin.read(fd, base.advanced(by: got), reqLen - got)
                if n <= 0 { return false }
                got += n
            }
            return true
        }
        guard readOK else { return }
        if let reqObj = try? JSONSerialization.jsonObject(with: reqBuf) as? [String: Any],
           let id = reqObj["id"] as? String {
            // First emit a `loaded` push event whose `data` is a primitive String (matches core/hub.go DefaultProviderLoadedHook).
            // Previously this crashed `JSONSerialization.data(withJSONObject:)` with an uncaught Obj-C NSInvalidArgumentException!
            let pushObj: [String: Any] = [
                "id": "",
                "method": "message",
                "code": 0,
                "data": ["type": "loaded", "data": "🌐 默认代理"]
            ]
            if let pushData = try? JSONSerialization.data(withJSONObject: pushObj) {
                var pushLenLE = UInt32(pushData.count).littleEndian
                var pushFrame = Data(bytes: &pushLenLE, count: 4)
                pushFrame.append(pushData)
                pushFrame.withUnsafeBytes { ptr in
                    if let base = ptr.baseAddress {
                        _ = Darwin.write(fd, base, pushFrame.count)
                    }
                }
            }

            let respObj: [String: Any] = ["id": id, "method": "getVersion", "code": 0, "data": "v1.19.test"]
            if let respData = try? JSONSerialization.data(withJSONObject: respObj) {
                var respLenLE = UInt32(respData.count).littleEndian
                var frame = Data(bytes: &respLenLE, count: 4)
                frame.append(respData)
                frame.withUnsafeBytes { ptr in
                    if let base = ptr.baseAddress {
                        _ = Darwin.write(fd, base, frame.count)
                    }
                }
            }
        }
        // Keep connection open briefly without replying to second request so client timeout fires
        Thread.sleep(forTimeInterval: 1.5)
    }

    try await listenTask.value
    #expect(client.isConnected)

    let verRaw = try await client.invoke(method: .getVersion, timeoutSeconds: 2.0)
    let verObj = try JSONSerialization.jsonObject(with: verRaw) as? [String: Any]
    #expect(verObj?["data"] as? String == "v1.19.test")

    // Verify timeout actually fires (was previously deadlocked because readLoop blocked ioQueue)
    var didTimeout = false
    do {
        _ = try await client.invoke(method: .forceGc, timeoutSeconds: 0.35)
    } catch CoreIPCError.timeout(let method) {
        didTimeout = (method == "forceGc")
    }
    #expect(didTimeout)
}

@Test func clashConfigParserHandlesSameIndentListsFourSpaceIndentBOMAndNestedMaps() {
    let yaml = "\u{FEFF}proxies:\n" + """
        - name: HK-01
          type: vmess
          server: 1.2.3.4
          port: 443
          ws-opts:
            path: /ws
            headers:
              type: bogus-nested-type
              name: bogus-nested-name
        - name: JP-01
          type: trojan
          server: 5.6.7.8
          port: 443
    proxy-groups:
        - name: Proxy
          type: select
          proxies:
          - HK-01
          - JP-01
    """
    let parsed = ClashConfigParser.parse(yaml: yaml)
    #expect(parsed.nodes.count == 2)
    #expect(parsed.nodes[0].name == "HK-01")
    #expect(parsed.nodes[0].protocolName == "vmess")
    #expect(parsed.groups.count == 1)
    #expect(parsed.groups[0].name == "Proxy")
    #expect(parsed.groups[0].memberNames == ["HK-01", "JP-01"])
}

@Test func subscriptionNormalizerHandlesProviderOnlyBase64YAMLAndURILists() {
    let providerOnly = """
    mixed-port: 7890
    proxy-providers:
      airport:
        type: http
        url: https://example.com/sub
    proxy-groups:
      - name: Auto
        type: url-test
        use:
          - airport
    """
    #expect(ClashConfigParser.normalizeSubscriptionPayload(providerOnly) != nil)

    // Base64-encoded Clash YAML
    let b64Yaml = Data(providerOnly.utf8).base64EncodedString()
    #expect(ClashConfigParser.normalizeSubscriptionPayload(b64Yaml) != nil)

    // Base64-encoded trojan + ss + hysteria2 URI list
    let uriList = """
    trojan://secretpass@hk.example.com:443?sni=hk.example.com#HongKong-01
    hysteria2://hy2pass@jp.example.com:8443?sni=jp.example.com&insecure=1#Tokyo-01
    ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ=@sg.example.com:8388#Singapore-01
    """
    let b64URIs = Data(uriList.utf8).base64EncodedString()
    let normalized = ClashConfigParser.normalizeSubscriptionPayload(b64URIs)
    #expect(normalized != nil)
    let parsed = ClashConfigParser.parse(yaml: normalized ?? "")
    #expect(parsed.nodes.count == 3)
    #expect(parsed.nodes.map(\.name).contains("HongKong-01"))
    #expect(parsed.nodes.map(\.name).contains("Tokyo-01"))
    #expect(parsed.nodes.map(\.name).contains("Singapore-01"))
    #expect(parsed.groups.count == 2)

    // HTML page should still be rejected
    #expect(ClashConfigParser.normalizeSubscriptionPayload("<!DOCTYPE html><html><body>Login</body></html>") == nil)
}

@Test func prepareRuntimeYAMLHandlesBareDashListsAndNeutralizesPortConflicts() {
    let bareDashYAML = """
    port: 7890
    socks-port: 7891
    redir-port: 7892
    allow-lan: false
    mode: rule
    external-controller: '127.0.0.1:9090'
    proxies:
      -
        name: 香港A1
        type: vmess
        server: hk.example.com
        port: 10887
        uuid: 11111111-2222-3333-4444-555555555555
        alterId: 0
        cipher: auto
        udp: true
      -
        name: 日本A1
        type: vmess
        server: jp.example.com
        port: 10887
        uuid: 22222222-2222-3333-4444-555555555555
        alterId: 0
        cipher: auto
        udp: true
    proxy-groups:
      -
        name: '🌐 默认代理'
        type: select
        proxies:
          - 香港A1
          - '官网地址: 1.2.3.4'
          - 日本A1
    rules:
      - GEOIP,CN,DIRECT
      - MATCH,🌐 默认代理
    """

    let chain = ProxyChainModel(
        profileId: UUID(),
        name: "新建链 1",
        enabled: true,
        entryStrategy: .fallback,
        exitStrategy: .fallback,
        entryNodes: ["香港A1"],
        exitNodes: ["日本A1"],
        failurePolicy: .block
    )

    let runtimeYAML = ProxyChainYAMLGenerator.prepareRuntimeYAML(
        baseYAML: bareDashYAML,
        chains: [chain],
        mixedPort: 7890,
        outboundMode: .rule,
        enableDefaultDNS: true
    )

    // Must neutralize conflicting legacy ports so ReCreateMixed(7890) never collides with ReCreateHTTP(7890)
    let runtimeLines = runtimeYAML.components(separatedBy: .newlines)
    #expect(runtimeLines.contains("mixed-port: 7890"))
    #expect(runtimeLines.contains("port: 0"))
    #expect(runtimeLines.contains("socks-port: 0"))
    #expect(runtimeLines.contains("redir-port: 0"))
    #expect(runtimeLines.contains("external-controller: \"\""))
    #expect(!runtimeLines.contains("port: 7890"))
    #expect(!runtimeLines.contains("socks-port: 7891"))

    // Must inject anti-leak DNS block with respect-rules + proxy-server-nameserver + IP-DoH when missing
    #expect(runtimeYAML.contains("\ndns:\n  enable: true"))
    #expect(runtimeYAML.contains("respect-rules: true"))
    #expect(runtimeYAML.contains("proxy-server-nameserver:"))
    #expect(runtimeYAML.contains("https://223.5.5.5/dns-query"))
    #expect(runtimeYAML.contains("https://1.1.1.1/dns-query"))

    // Must clone bare-dash exit proxy and APPEND chain into bare-dash select group without hijacking index-0 default
    #expect(runtimeYAML.contains("name: \"新建链 1\""))
    #expect(runtimeYAML.contains("dialer-proxy: \"香港A1\""))
    #expect(runtimeYAML.contains("- \"新建链 1\""))

    let reparsed = ClashConfigParser.parse(yaml: runtimeYAML)
    #expect(reparsed.nodes.contains(where: { $0.name == "新建链 1" && $0.existingDialer == "香港A1" }))
    let defaultGroup = reparsed.groups.first(where: { $0.name == "🌐 默认代理" })
    #expect(defaultGroup?.memberNames.first == "香港A1")
    #expect(defaultGroup?.memberNames.contains("新建链 1") == true)
    #expect(defaultGroup?.memberNames.contains("官网地址: 1.2.3.4") == true)
}

@Test func profileStorageRepairsCorruptGeoDBFromBundle() throws {
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qc-geo-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }

    let storeDir = tmpDir.appendingPathComponent("home", isDirectory: true)
    let bundleGeoDir = tmpDir.appendingPathComponent("bundle_geo", isDirectory: true)
    try FileManager.default.createDirectory(at: storeDir, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: bundleGeoDir, withIntermediateDirectories: true)

    // Simulate a corrupt partial lowercase `geoip.metadb` (> 1 KB garbage) left by an earlier failed download
    let corruptLower = storeDir.appendingPathComponent("geoip.metadb")
    try Data(repeating: 0x41, count: 8192).write(to: corruptLower)

    // Create valid synthetic bundled Geo files (>= 1 MB + MaxMind metadata marker for MMDB)
    var validMMDB = Data(repeating: 0x00, count: 1_050_000)
    validMMDB.append(contentsOf: [0xAB, 0xCD, 0xEF])
    validMMDB.append(Data("MaxMind.com".utf8))
    let validDat = Data(repeating: 0x55, count: 1_050_000)

    try validMMDB.write(to: bundleGeoDir.appendingPathComponent("GEOIP.metadb"))
    try validDat.write(to: bundleGeoDir.appendingPathComponent("GEOIP.dat"))
    try validDat.write(to: bundleGeoDir.appendingPathComponent("GEOSITE.dat"))
    try validMMDB.write(to: bundleGeoDir.appendingPathComponent("ASN.mmdb"))

    let storage = ProfileStorage(customBaseDirectory: storeDir)
    let missing = storage.installBundledGeoFilesIfNeeded(extraSearchDirs: [bundleGeoDir])
    #expect(missing.isEmpty)

    let installedMMDB = storeDir.appendingPathComponent("GEOIP.metadb")
    #expect(ProfileStorage.isValidGeoFile(at: installedMMDB, isMMDB: true, minBytes: 1_000_000))
}

@Test @MainActor func globalModeSyncsToPrimarySelectorAndRuntimeYAMLInjectsSnifferAndOverridesLeakyDNS() throws {
    let leakyYAML = """
    mixed-port: 7890
    dns:
      enable: true
      nameserver:
        - 114.114.114.114
    proxies:
      - { name: "台湾A3", type: vmess, server: tw3.example.com, port: 443, udp: true }
    proxy-groups:
      - name: "🌐 默认代理"
        type: select
        proxies:
          - "台湾A3"
          - "DIRECT"
    rules:
      - MATCH,🌐 默认代理
    """

    let runtimeYAML = ProxyChainYAMLGenerator.prepareRuntimeYAML(
        baseYAML: leakyYAML,
        chains: [],
        mixedPort: 7890,
        outboundMode: .global,
        enableDefaultDNS: true,
        dnsSecurityMode: .proxyOnly
    )

    // Must strip leaky subscription DNS and replace with anti-leak DoH + fake-ip-filter
    #expect(!runtimeYAML.contains("114.114.114.114"))
    #expect(runtimeYAML.contains("respect-rules: true"))
    #expect(runtimeYAML.contains("fake-ip-filter:"))
    #expect(runtimeYAML.contains("https://1.1.1.1/dns-query"))

    // Must inject sniffer for TUN pure-IP domain recovery
    #expect(runtimeYAML.contains("\nsniffer:\n  enable: true"))
    #expect(runtimeYAML.contains("parse-pure-ip: true"))

    // AppState must populate GLOBAL -> primary selector group so Global mode never falls back to DIRECT
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qc-global-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
    let yamlURL = tmpDir.appendingPathComponent("sub.yaml")
    try leakyYAML.write(to: yamlURL, atomically: true, encoding: .utf8)

    let store = ProfileStorage(customBaseDirectory: tmpDir.appendingPathComponent("store", isDirectory: true))
    let state = AppState(storage: store, startBackgroundTasks: false)
    #expect(state.importLocalYAMLFile(from: yamlURL, customLabel: "test"))
    #expect(state.preferredGlobalTarget() == "🌐 默认代理")
    let effectiveMap = state.effectiveSelectedMapForCore(["🌐 默认代理": "台湾A3"])
    #expect(effectiveMap["GLOBAL"] == "🌐 默认代理")
    #expect(effectiveMap["🌐 默认代理"] == "台湾A3")
}

@Test func regionSectionsIncludeRecentDeduplicateChainsAndOmitFlags() {
    let nodes: [ProxyNodeItem] = [
        ProxyNodeItem(name: "香港 A1", protocolName: "vmess", server: "hk.test", port: 443, supportsUdp: true, existingDialer: nil, regionId: "hk", regionLabel: "香港", regionFlag: "🇭🇰"),
        ProxyNodeItem(name: "日本 A5", protocolName: "vmess", server: "jp.test", port: 443, supportsUdp: true, existingDialer: nil, regionId: "jp", regionLabel: "日本", regionFlag: "🇯🇵"),
        // Chain node whose name mentions "日本" must still live EXCLUSIVELY in `链式代理`, never overlapping `日本` or `其他地区`
        ProxyNodeItem(name: "日本纯净链", protocolName: "ProxyChain · 1→1", server: nil, port: nil, supportsUdp: true, existingDialer: "香港 A1", regionId: "chain", regionLabel: "链式代理", regionFlag: nil, isChain: true),
        // Aggregate meta-group node should be suppressed when individual chains exist
        ProxyNodeItem(name: chainAggregateGroupName, protocolName: "select", server: nil, port: nil, supportsUdp: true, existingDialer: nil, regionId: "chain", regionLabel: "链式代理", regionFlag: nil, isChain: true),
    ]

    let sections = ProxyRegionMatcher.buildSections(
        nodes: nodes,
        mode: .region,
        query: "",
        recentNodeNames: ["日本 A5", "香港 A1"]
    )

    // 1. Recent Used section appears first with up to 4 recently used nodes in order
    #expect(sections.first?.id == "recent")
    #expect(sections.first?.title == "最近使用")
    #expect(sections.first?.members.map(\.name) == ["日本 A5", "香港 A1"])

    // 2. Chain section holds only individual chain node without duplicate aggregate group
    let chainSec = sections.first(where: { $0.id == "region-chain" })
    #expect(chainSec?.members.map(\.name) == ["日本纯净链"])

    // 3. No chain node leaks into Japan or Other regions, and no section carries emoji flags
    let jpSec = sections.first(where: { $0.id == "region-jp" })
    #expect(jpSec?.members.map(\.name) == ["日本 A5"])
    #expect(sections.first(where: { $0.id == "region-other" }) == nil)
    #expect(sections.allSatisfy { $0.flag == nil })
}

@Test @MainActor func resolveCoreBinarySelectionAndTunErrorExtraction() throws {
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qc-corepick-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

    // 1. Direct executable binary
    let directBin = tmpDir.appendingPathComponent("QuanClashCore")
    try "#!/bin/sh\nexit 0\n".write(to: directBin, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directBin.path)
    #expect(AppState.resolveCoreBinarySelection(directBin)?.path == directBin.resolvingSymlinksInPath().path)

    // 2. `.app` bundle automatically resolves to `Contents/MacOS/QuanClashCore` (and `QuanClashRustCore` for Rust)
    let appBundle = tmpDir.appendingPathComponent("QuanClash.app", isDirectory: true)
    let macOSDir = appBundle.appendingPathComponent("Contents/MacOS", isDirectory: true)
    try FileManager.default.createDirectory(at: macOSDir, withIntermediateDirectories: true)
    let bundledCore = macOSDir.appendingPathComponent("QuanClashCore")
    try "#!/bin/sh\nexit 0\n".write(to: bundledCore, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bundledCore.path)
    #expect(AppState.resolveCoreBinarySelection(appBundle, engine: .mihomo)?.path == bundledCore.resolvingSymlinksInPath().path)

    let bundledQuanCore = macOSDir.appendingPathComponent("QuanCore")
    try "#!/bin/sh\nexit 0\n".write(to: bundledQuanCore, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bundledQuanCore.path)
    #expect(AppState.resolveCoreBinarySelection(appBundle, engine: .quanCore)?.path == bundledQuanCore.resolvingSymlinksInPath().path)
    #expect(CoreEngineKind.quanCore.title == "Quan Core")
    #expect(CoreEngineKind.showExperimentalEngineSwitcher == false)
    #expect(CoreEngineKind(persistedRawValue: "rust") == .quanCore)

    // 3. Non-executable file and plain directory are rejected
    let nonExec = tmpDir.appendingPathComponent("notes.txt")
    try "hello".write(to: nonExec, atomically: true, encoding: .utf8)
    #expect(AppState.resolveCoreBinarySelection(nonExec) == nil)
    #expect(AppState.resolveCoreBinarySelection(tmpDir) == nil)

    // 4. TUN error extraction from Mihomo logrus output
    let logs = """
    time="2026-12-27T20:15:05+08:00" level=info msg="Initial configuration complete"
    time="2026-12-27T20:15:06+08:00" level=error msg="Start TUN listening error: configure tun interface: file exists"
    """
    #expect(AppState.extractTunStartupError(from: logs) == "configure tun interface: file exists")
    #expect(AppState.extractTunStartupError(from: "level=info msg=\"ok\"") == nil)

    // 5. Subscription `log-level: silent` is overridden to `log-level: warning` so TUN errors surface
    let silentYAML = """
    log-level: silent
    proxies:
      - { name: "HK1", type: vmess, server: hk.test, port: 443 }
    proxy-groups:
      - name: "Proxy"
        type: select
        proxies: ["HK1"]
    """
    let runtimeYAML = ProxyChainYAMLGenerator.prepareRuntimeYAML(baseYAML: silentYAML, chains: [])
    let lines = runtimeYAML.components(separatedBy: .newlines)
    #expect(lines.contains("log-level: warning"))
    #expect(!lines.contains("log-level: silent"))
}

@Test func coreIPCClientHandlesRapidRestartWithoutStaleDisconnectRace() async throws {
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qc-restart-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

    // Mock QuanClashCore executable that speaks the exact 4-byte LE JSON IPC framing and
    // delays exit slightly on SIGTERM/EOF to stress-test stale terminationHandler/readLoop races.
    let mockCore = tmpDir.appendingPathComponent("MockCore")
    let script = """
    #!/usr/bin/env python3
    import json, os, signal, socket, struct, sys, time

    sock_path = sys.argv[1]
    def on_term(signum, frame):
        time.sleep(0.06)
        os._exit(0)
    signal.signal(signal.SIGTERM, on_term)

    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(sock_path)
    try:
        while True:
            hdr = s.recv(4)
            if len(hdr) < 4:
                time.sleep(0.06)
                break
            n = struct.unpack("<I", hdr)[0]
            body = b""
            while len(body) < n:
                c = s.recv(n - len(body))
                if not c:
                    break
                body += c
            if len(body) < n:
                break
            req = json.loads(body.decode())
            method = req.get("method")
            resp = {"id": req.get("id", ""), "method": method, "code": 0, "data": f"pid-{os.getpid()}"}
            raw = json.dumps(resp).encode()
            s.sendall(struct.pack("<I", len(raw)) + raw)
            if method == "shutdown":
                time.sleep(0.06)
                break
    finally:
        s.close()
    """
    try script.write(to: mockCore, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: mockCore.path)

    final class DisconnectTracker: @unchecked Sendable {
        private let lock = NSLock()
        private var disconnects = 0
        func recordDisconnect() {
            lock.lock()
            disconnects += 1
            lock.unlock()
        }
        var count: Int {
            lock.lock()
            defer { lock.unlock() }
            return disconnects
        }
    }

    let tracker = DisconnectTracker()
    let client = CoreIPCClient()
    defer { client.stop() }
    client.onConnectionStateChanged = { connected, _ in
        if !connected { tracker.recordDisconnect() }
    }

    // Session 1
    try await client.start(coreBinaryURL: mockCore, connectTimeoutSeconds: 4.0)
    #expect(client.isConnected)
    let r1 = try await client.invoke(method: .getVersion, timeoutSeconds: 2.0)
    let pid1 = (try JSONSerialization.jsonObject(with: r1) as? [String: Any])?["data"] as? String

    // Rapid restart into Session 2 (exact flow triggered right after VIF SUID authorization!)
    try await client.start(coreBinaryURL: mockCore, connectTimeoutSeconds: 4.0)
    // Wait past Session 1's delayed exit to prove stale terminationHandler / readLoop never kills Session 2
    try await Task.sleep(nanoseconds: 180_000_000)

    #expect(client.isConnected)
    #expect(tracker.count == 0)
    let r2 = try await client.invoke(method: .getVersion, timeoutSeconds: 2.0)
    let pid2 = (try JSONSerialization.jsonObject(with: r2) as? [String: Any])?["data"] as? String
    #expect(pid1 != nil && pid2 != nil && pid1 != pid2)
}

@Test func colorHexCodecRoundTripsHexAndHSB() {
    #expect(ColorHexCodec.normalizeHex("#6c5ce7") == "#6C5CE7")
    #expect(ColorHexCodec.normalizeHex("0af") == "#00AAFF")
    #expect(ColorHexCodec.normalizeHex("zzzzzz") == nil)
    #expect(ColorHexCodec.normalizeHex("#12345") == nil)

    for sample in ["#6C5CE7", "#007AFF", "#10B981", "#F59E0B", "#EC4899", "#14B8A6"] {
        let hsb = ColorHexCodec.hsb(fromHex: sample)
        #expect(hsb != nil)
        let roundTripped = ColorHexCodec.hex(from: hsb!)
        #expect(roundTripped == sample)
    }
}

@Test @MainActor func customAccentPortBypassAndBackupRestoreRoundTrip() throws {
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qc-tier1-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

    let yamlURL = tmpDir.appendingPathComponent("main.yaml")
    try sampleValidClashYAML.write(to: yamlURL, atomically: true, encoding: .utf8)

    let srcStore = ProfileStorage(customBaseDirectory: tmpDir.appendingPathComponent("src", isDirectory: true))
    let srcState = AppState(storage: srcStore, startBackgroundTasks: false)

    // 1. Custom accent color & preset reset
    srcState.setCustomAccentHex("14b8a6")
    #expect(srcState.customAccentHex == "#14B8A6")
    #expect(srcState.effectiveAccentHex == "#14B8A6")
    srcState.selectPresetAccent(.ocean)
    #expect(srcState.customAccentHex == nil)
    #expect(srcState.effectiveAccentHex == AccentPreset.ocean.rawValue)

    // 2. Port validation & bypass domain deduplication
    #expect(!srcState.updateMixedPort(80))
    #expect(!srcState.updateMixedPort(70000))
    #expect(srcState.updateMixedPort(7895))
    #expect(srcState.mixedPort == 7895)

    srcState.updateBypassDomains(["localhost", " *.corp.local ", "LOCALHOST", ""])
    #expect(srcState.bypassDomains == ["localhost", "*.corp.local"])

    // 3. Export full backup bundle (with YAML + chain) and restore into fresh storage
    #expect(srcState.importLocalYAMLFile(from: yamlURL, customLabel: "主力订阅"))
    if let chain = srcState.createNewChain() {
        srcState.updateChainDraft(id: chain.id) { $0.name = "测试链" }
        _ = srcState.addOrMoveChainNode(chainId: chain.id, nodeName: "🇭🇰 香港 A1 · IPLC", to: .entry, from: .pool)
        _ = srcState.addOrMoveChainNode(chainId: chain.id, nodeName: "🇺🇸 洛杉矶住宅家宽", to: .exit, from: .pool)
        #expect(srcState.applyChainDraft(id: chain.id))
    }

    guard let backupData = srcState.buildBackupBundleData() else {
        Issue.record("Failed to encode backup bundle")
        return
    }

    let dstStore = ProfileStorage(customBaseDirectory: tmpDir.appendingPathComponent("dst", isDirectory: true))
    let dstState = AppState(storage: dstStore, startBackgroundTasks: false)
    #expect(dstState.profiles.isEmpty)
    #expect(dstState.restoreBackupData(backupData, strategy: .overwrite))
    #expect(dstState.profiles.count == 1)
    #expect(dstState.profiles.first?.displayName == "主力订阅")
    #expect(dstState.availableNodeNames.count == 12)
    #expect(dstState.allChains.contains(where: { $0.name == "测试链" }))

    // Restoring again with `.merge` should not duplicate the existing profile or chain
    #expect(dstState.restoreBackupData(backupData, strategy: .merge))
    #expect(dstState.profiles.count == 1)
    #expect(dstState.allChains.count == 1)
}

@Test func dynamicBrandIconRendersDistinctTintedPixelsAndPreservesWhiteCloud() throws {
    let emeraldImg = DynamicBrandIconRenderer.renderIcon(accentHex: "#10B981", pixelSize: 256, style: .macOSSquircle)
    let roseImg = DynamicBrandIconRenderer.renderIcon(accentHex: "#EC4899", pixelSize: 256, style: .macOSSquircle)
    let circleImg = DynamicBrandIconRenderer.renderIcon(accentHex: "#007AFF", pixelSize: 128, style: .circle)

    #expect(emeraldImg.size.width > 0 && emeraldImg.size.height > 0)
    #expect(circleImg.size.width > 0 && circleImg.size.height > 0)

    func sampleRGB(_ image: NSImage, nx: CGFloat, ny: CGFloat) -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat)? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        let x = max(0, min(rep.pixelsWide - 1, Int(nx * CGFloat(rep.pixelsWide - 1))))
        let y = max(0, min(rep.pixelsHigh - 1, Int(ny * CGFloat(rep.pixelsHigh - 1))))
        guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return nil }
        return (c.redComponent, c.greenComponent, c.blueComponent, c.alphaComponent)
    }

    // Top-left inside squircle body: background should strictly reflect Emerald vs Rose tint
    let emeraldBg = try #require(sampleRGB(emeraldImg, nx: 0.24, ny: 0.24))
    let roseBg = try #require(sampleRGB(roseImg, nx: 0.24, ny: 0.24))
    #expect(emeraldBg.a > 0.9)
    #expect(emeraldBg.g > emeraldBg.r + 0.15)
    #expect(roseBg.a > 0.9)
    #expect(roseBg.r > roseBg.g + 0.15)

    // Center lower cloud body: pure white silhouette preserved on both tinted icons
    let emeraldCloud = try #require(sampleRGB(emeraldImg, nx: 0.50, ny: 0.56))
    let roseCloud = try #require(sampleRGB(roseImg, nx: 0.50, ny: 0.56))
    #expect(emeraldCloud.r > 0.92 && emeraldCloud.g > 0.92 && emeraldCloud.b > 0.92)
    #expect(roseCloud.r > 0.92 && roseCloud.g > 0.92 && roseCloud.b > 0.92)

    // Companion accent shifting stays valid hex and distinct
    let shifted = DynamicBrandIconRenderer.shiftedAccentHex(from: "#5E5CE6", hueShift: 0.105)
    #expect(ColorHexCodec.normalizeHex(shifted) != nil)
    #expect(shifted != "#5E5CE6")
}

@Test func compactMenuBarSpeedAndBundleIconSyncWorkCleanly() throws {
    // 1. Compact menu bar speed strings stay concise and predictable
    #expect(ByteFormatter.compactMenuBarSpeed(bytesPerSec: 0) == "0 KB/s")
    #expect(ByteFormatter.compactMenuBarSpeed(bytesPerSec: 512) == "0.5 KB/s")
    #expect(ByteFormatter.compactMenuBarSpeed(bytesPerSec: 45_056) == "44 KB/s")
    #expect(ByteFormatter.compactMenuBarSpeed(bytesPerSec: 12.4 * 1024 * 1024) == "12.4 MB/s")
    #expect(ByteFormatter.compactMenuBarSpeed(bytesPerSec: 1.5 * 1024 * 1024 * 1024) == "1.5 GB/s")

    // 2. Two-line stacked menu bar template image is half the old width (~60pt) and template-tinted
    let runningImg = MenuBarStatusImageRenderer.renderStatusImage(
        isRunning: true,
        uploadText: "0 KB/s",
        downloadText: "12.4 MB/s"
    )
    #expect(runningImg.isTemplate)
    #expect(runningImg.size.height == 22)
    #expect(runningImg.size.width > 45 && runningImg.size.width <= 72)

    let pausedImg = MenuBarStatusImageRenderer.renderStatusImage(
        isRunning: false,
        uploadText: "0 KB/s",
        downloadText: "0 KB/s"
    )
    #expect(pausedImg.isTemplate)
    #expect(pausedImg.size.height == 22)
    #expect(pausedImg.size.width <= 50)

    // 3. Bundle Finder icon sync writes custom Icon\r cleanly onto a writable .app folder
    let tmpApp = FileManager.default.temporaryDirectory
        .appendingPathComponent("QuanClashIconSyncTest-\(UUID().uuidString).app", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpApp) }
    try FileManager.default.createDirectory(at: tmpApp, withIntermediateDirectories: true)

    let applied = DynamicBrandIconRenderer.applyCustomIcon(accentHex: "#10B981", toBundleURL: tmpApp)
    #expect(applied)
    #expect(FileManager.default.fileExists(atPath: tmpApp.appendingPathComponent("Icon\r").path))
}

#endif
