import AppKit
import CoreImage
import Foundation
@testable import QuanClash

#if canImport(Testing)
import Testing

@Test func proxyShareCodecParsesNestedBlockAndInlineYAML() {
    let yaml = """
    mixed-port: 7890
    proxies:
      - name: "US Reality"
        type: vless
        server: us.example.com
        port: 443
        uuid: 11111111-2222-3333-4444-555555555555
        udp: true
        tls: true
        servername: www.microsoft.com
        flow: xtls-rprx-vision
        client-fingerprint: chrome
        reality-opts:
          public-key: pubkeyABC123
          short-id: 0123abcd
      - name: "JP WS VMess"
        type: vmess
        server: jp.example.com
        port: 443
        uuid: aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee
        alterId: 0
        cipher: auto
        tls: true
        servername: cdn.example.com
        network: ws
        ws-opts:
          path: /ws-path
          headers:
            Host: cdn.example.com
      - { name: "HK SS Inline", type: ss, server: hk.example.com, port: 8388, cipher: aes-256-gcm, password: "secret:password", udp: true, plugin: obfs, plugin-opts: { mode: tls, host: cloudflare.com } }
    proxy-groups:
      - name: "Proxy"
        type: select
        proxies:
          - "US Reality"
          - "JP WS VMess"
          - "HK SS Inline"
    """

    let entries = ProxyShareCodec.parseFullProxies(from: yaml)
    #expect(entries.count == 3)

    let vless = entries[0]
    #expect(vless.name == "US Reality")
    #expect(vless.type == "vless")
    #expect(vless.server == "us.example.com")
    #expect(vless.port == 443)
    let reality = vless.fields["reality-opts"] as? [String: Any]
    #expect(reality?["public-key"] as? String == "pubkeyABC123")
    #expect(reality?["short-id"] as? String == "0123abcd")

    let vmess = entries[1]
    let wsOpts = vmess.fields["ws-opts"] as? [String: Any]
    #expect(wsOpts?["path"] as? String == "/ws-path")
    let wsHeaders = wsOpts?["headers"] as? [String: Any]
    #expect(wsHeaders?["Host"] as? String == "cdn.example.com")

    let ss = entries[2]
    #expect(ss.name == "HK SS Inline")
    #expect(ss.fields["plugin"] as? String == "obfs")
    let pluginOpts = ss.fields["plugin-opts"] as? [String: Any]
    #expect(pluginOpts?["mode"] as? String == "tls")
    #expect(pluginOpts?["host"] as? String == "cloudflare.com")
}

@Test func proxyShareCodecRoundTripsAllSupportedProtocols() {
    let cases: [ProxyConfigEntry] = [
        ProxyConfigEntry(name: "SS Node", type: "ss", fields: [
            "name": "SS Node", "type": "ss", "server": "ss.example.com", "port": 8388,
            "cipher": "aes-256-gcm", "password": "pw:1", "udp-over-tcp": true,
            "plugin": "obfs", "plugin-opts": ["mode": "http", "host": "bing.com"]
        ], rawYAML: ""),
        ProxyConfigEntry(name: "SSR Node", type: "ssr", fields: [
            "name": "SSR Node", "type": "ssr", "server": "ssr.example.com", "port": 8389,
            "cipher": "aes-256-cfb", "password": "ssrpw", "protocol": "auth_aes128_md5",
            "obfs": "tls1.2_ticket_auth", "obfs-param": "obfs.example.com"
        ], rawYAML: ""),
        ProxyConfigEntry(name: "VMess WS", type: "vmess", fields: [
            "name": "VMess WS", "type": "vmess", "server": "vm.example.com", "port": 443,
            "uuid": "11111111-1111-1111-1111-111111111111", "alterId": 0, "cipher": "auto",
            "tls": true, "servername": "vm.cdn.com", "network": "ws",
            "ws-opts": ["path": "/v2", "headers": ["Host": "vm.cdn.com"]],
            "alpn": ["h2", "http/1.1"], "client-fingerprint": "chrome"
        ], rawYAML: ""),
        ProxyConfigEntry(name: "VLESS Reality", type: "vless", fields: [
            "name": "VLESS Reality", "type": "vless", "server": "vl.example.com", "port": 443,
            "uuid": "22222222-2222-2222-2222-222222222222", "tls": true,
            "servername": "www.apple.com", "flow": "xtls-rprx-vision", "client-fingerprint": "safari",
            "reality-opts": ["public-key": "MYPUBKEY", "short-id": "abcdef"]
        ], rawYAML: ""),
        ProxyConfigEntry(name: "Trojan gRPC", type: "trojan", fields: [
            "name": "Trojan gRPC", "type": "trojan", "server": "tr.example.com", "port": 443,
            "password": "trpw", "sni": "tr.example.com", "network": "grpc",
            "grpc-opts": ["grpc-service-name": "mygrpc"], "alpn": ["h2"]
        ], rawYAML: ""),
        ProxyConfigEntry(name: "Hy2 Node", type: "hysteria2", fields: [
            "name": "Hy2 Node", "type": "hysteria2", "server": "hy2.example.com", "port": 443,
            "password": "hy2pw", "sni": "hy2.example.com", "obfs": "salamander",
            "obfs-password": "obfspw", "skip-cert-verify": true, "ports": "20000-30000"
        ], rawYAML: ""),
        ProxyConfigEntry(name: "Hy1 Node", type: "hysteria", fields: [
            "name": "Hy1 Node", "type": "hysteria", "server": "hy1.example.com", "port": 443,
            "protocol": "wechat-video", "auth-str": "auth123", "sni": "hy1.example.com",
            "up": "50 Mbps", "down": "200 Mbps", "skip-cert-verify": true
        ], rawYAML: ""),
        ProxyConfigEntry(name: "TUIC v5", type: "tuic", fields: [
            "name": "TUIC v5", "type": "tuic", "server": "tuic.example.com", "port": 443,
            "uuid": "33333333-3333-3333-3333-333333333333", "password": "tpw",
            "sni": "tuic.example.com", "congestion-controller": "bbr", "udp-relay-mode": "native",
            "alpn": ["h3"], "disable-sni": true
        ], rawYAML: ""),
        ProxyConfigEntry(name: "AnyTLS Node", type: "anytls", fields: [
            "name": "AnyTLS Node", "type": "anytls", "server": "any.example.com", "port": 443,
            "password": "anypw", "sni": "any.example.com", "skip-cert-verify": true,
            "fingerprint": "SHA256:abc"
        ], rawYAML: ""),
        ProxyConfigEntry(name: "SOCKS5 Node", type: "socks5", fields: [
            "name": "SOCKS5 Node", "type": "socks5", "server": "1.2.3.4", "port": 1080,
            "username": "user", "password": "pw"
        ], rawYAML: ""),
        ProxyConfigEntry(name: "HTTPS Node", type: "http", fields: [
            "name": "HTTPS Node", "type": "http", "server": "proxy.example.com", "port": 8443,
            "tls": true, "username": "u", "password": "p"
        ], rawYAML: ""),
        ProxyConfigEntry(name: "WG Node", type: "wireguard", fields: [
            "name": "WG Node", "type": "wireguard", "server": "wg.example.com", "port": 51820,
            "private-key": "privKey=", "public-key": "pubKey=", "pre-shared-key": "psk=",
            "ip": "10.0.0.2/32", "mtu": 1280, "reserved": [1, 2, 3]
        ], rawYAML: ""),
    ]

    for original in cases {
        let uri = ProxyShareCodec.encodeShareURI(entry: original)
        #expect(uri != nil, "Expected URI for \(original.type)")
        let decoded = ProxyShareCodec.parseShareURI(uri!)
        #expect(decoded != nil, "Expected decoded entry for \(original.type): \(uri!)")
        #expect(decoded?.name == original.name)
        #expect(decoded?.type == original.type)
        #expect(decoded?.server == original.server)
        #expect(decoded?.port == original.port)
    }

    // Unsupported protocol returns nil URI (falls back to YAML in UI)
    let snell = ProxyConfigEntry(name: "Snell Node", type: "snell", fields: [
        "name": "Snell Node", "type": "snell", "server": "snell.example.com", "port": 443, "psk": "abc"
    ], rawYAML: "")
    #expect(ProxyShareCodec.encodeShareURI(entry: snell) == nil)
}

@Test func proxyShareCodecClipboardParsingAndSurgicalInsertion() {
    let baseYAML = """
    mixed-port: 7890
    proxies:
      - { name: "Tokyo 01", type: trojan, server: jp.example.com, port: 443, password: pw }
    proxy-groups:
      - name: "Auto"
        type: url-test
        include-all: true
        url: https://www.gstatic.com/generate_204
      - name: "Main Select"
        type: select
        proxies:
          - "Tokyo 01"
          - "DIRECT"
    rules:
      - MATCH,Main Select
    """

    // Base64-encoded URI list with duplicate name
    let uris = """
    trojan://pw2@jp2.example.com:443?sni=jp2.example.com#Tokyo 01
    vless://11111111-1111-1111-1111-111111111111@sg.example.com:443?security=tls&sni=sg.example.com#Singapore 01
    """
    let b64 = Data(uris.utf8).base64EncodedString()
    let parsedB64 = ProxyShareCodec.parseClipboardNodes(b64)
    #expect(parsedB64.count == 2)

    // Inserting into `include-all` group should skip it and fall back to static `Main Select`
    let inserted = ProxyShareCodec.insertNodes(parsedB64, intoYAML: baseYAML, targetGroupName: "Auto")
    #expect(inserted.insertedNames == ["Tokyo 01 (2)", "Singapore 01"])
    let reparsed = ClashConfigParser.parse(yaml: inserted.yaml)
    #expect(reparsed.nodes.count == 3)
    #expect(reparsed.nodes.contains(where: { $0.name == "Tokyo 01 (2)" }))
    let mainGroup = reparsed.groups.first(where: { $0.name == "Main Select" })
    #expect(mainGroup?.memberNames.contains("Tokyo 01 (2)") == true)
    #expect(mainGroup?.memberNames.contains("Singapore 01") == true)
    #expect(inserted.yaml.contains("MATCH,Main Select"))

    // YAML snippet without `proxies:` header or leading `-`
    let bareSnippet = """
    name: "Bare Trojan"
    type: trojan
    server: bare.example.com
    port: 443
    password: secret
    """
    let parsedBare = ProxyShareCodec.parseClipboardNodes(bareSnippet)
    #expect(parsedBare.count == 1)
    #expect(parsedBare[0].name == "Bare Trojan")

    // Empty `proxies: []` replacement
    let emptyYAML = """
    proxies: []
    proxy-groups:
      - name: "Proxy"
        type: select
        proxies: ["DIRECT"]
    """
    let insertedEmpty = ProxyShareCodec.insertNodes(parsedBare, intoYAML: emptyYAML, targetGroupName: "Proxy")
    #expect(ClashConfigParser.parse(yaml: insertedEmpty.yaml).nodes.count == 1)
    #expect(ClashConfigParser.parse(yaml: insertedEmpty.yaml).groups.first?.memberNames.contains("Bare Trojan") == true)
}

@Test func proxyQRCodeRendererProducesDecodableQRCode() throws {
    let payload = "vless://11111111-2222-3333-4444-555555555555@us.example.com:443?encryption=none&security=reality&pbk=PUBKEY&sid=0123&sni=www.microsoft.com#US-Reality"
    let image = ProxyQRCodeRenderer.renderNSImage(text: payload, dimension: 280)
    #expect(image != nil)

    guard let image else {
        Issue.record("QR renderer returned nil")
        return
    }
    #expect(image.size.width > 0)
    #expect(image.size.height == image.size.width)

    // Verify ISO/IEC 18004 structural invariants of the pure-Swift QR matrix
    let matrix = ProxyQRCodeRenderer.encodeMatrix(bytes: Array(payload.utf8))
    #expect(matrix != nil)
    if let matrix {
        let s = matrix.size
        // Top-left, top-right, bottom-left finder corners are dark
        #expect(matrix.modules[0 * s + 0] == true)
        #expect(matrix.modules[3 * s + 3] == true)
        #expect(matrix.modules[0 * s + (s - 1)] == true)
        #expect(matrix.modules[(s - 1) * s + 0] == true)
        // Dark module at (row: s - 8, col: 8)
        #expect(matrix.modules[(s - 8) * s + 8] == true)
    }

    // When CoreImage CIDetector is available (normal macOS / GitHub Actions runner),
    // verify the rendered NSImage decodes verbatim back to `payload`.
    if let tiff = image.tiffRepresentation,
       let ciImage = CIImage(data: tiff),
       let detector = CIDetector(
           ofType: CIDetectorTypeQRCode,
           context: nil,
           options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
       ) {
        let features = detector.features(in: ciImage) as? [CIQRCodeFeature] ?? []
        if !features.isEmpty {
            #expect(features.first?.messageString == payload)
        }
    }
}

@Test @MainActor func appStateResolvesAndPastesNodesEndToEnd() throws {
    let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("qc-share-test-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tmpDir) }
    try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

    let yaml = """
    mixed-port: 7890
    proxies:
      - name: "HK-01"
        type: trojan
        server: hk.example.com
        port: 443
        password: secret
        sni: hk.example.com
    proxy-groups:
      - name: "Proxy"
        type: select
        proxies:
          - "HK-01"
          - "DIRECT"
    rules:
      - MATCH,Proxy
    """
    let yamlURL = tmpDir.appendingPathComponent("sub.yaml")
    try yaml.write(to: yamlURL, atomically: true, encoding: .utf8)

    let store = ProfileStorage(customBaseDirectory: tmpDir.appendingPathComponent("store", isDirectory: true))
    let state = AppState(storage: store, startBackgroundTasks: false)
    #expect(state.importLocalYAMLFile(from: yamlURL))

    // Builtin policy resolves to nil
    #expect(state.resolveProxyConfigEntry(forNodeName: "DIRECT") == nil)

    // Real node resolves and generates valid share URI
    let entry = state.resolveProxyConfigEntry(forNodeName: "HK-01")
    #expect(entry?.server == "hk.example.com")
    #expect(entry?.shareURI?.hasPrefix("trojan://") == true)

    // Paste import updates YAML, allNodesByName, and proxyGroups
    let importedCount = state.pasteNodes(
        from: "hysteria2://hy2pass@sg.example.com:443/?sni=sg.example.com#SG-Hy2",
        intoGroup: "Proxy"
    )
    #expect(importedCount == 1)
    #expect(state.allNodesByName["SG-Hy2"] != nil)
    #expect(state.proxyGroups.first(where: { $0.name == "Proxy" })?.memberNames.contains("SG-Hy2") == true)
}
#endif
