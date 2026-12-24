import Foundation
import QuanClashCoreKit
import XCTest

final class CoreKitTests: XCTestCase {
    func testWireFrameRoundTripAcrossSplitChunks() {
        let first = Data("{\"id\":\"1\",\"method\":\"getVersion\"}".utf8)
        let second = Data("{\"id\":\"2\",\"method\":\"getProxies\"}".utf8)
        var combined = CoreWireFrame.encode(first)
        combined.append(CoreWireFrame.encode(second))

        var decoder = CoreFrameDecoder()
        var decoded: [Data] = []
        // Feed 3 bytes at a time to stress-test incremental TCP framing.
        var offset = 0
        while offset < combined.count {
            let end = min(offset + 3, combined.count)
            decoded.append(contentsOf: decoder.append(combined.subdata(in: offset..<end)))
            offset = end
        }

        XCTAssertEqual(decoded.count, 2)
        XCTAssertEqual(decoded[0], first)
        XCTAssertEqual(decoded[1], second)
    }

    func testConfigYamlAssemblerOverridesAndInjectsRelayChains() {
        let base = """
        mixed-port: 9999
        mode: global
        proxies:
          - name: HK-01
            type: ss
          - name: US-01
            type: ss
        proxy-groups:
          - name: PROXY
            type: select
            proxies:
              - HK-01
        rules:
          - MATCH,PROXY
        """
        var prefs = AppPreferences()
        prefs.mixedPort = 7890
        prefs.outboundMode = .rule
        prefs.allowLan = true

        let chain = ProxyChainConfig(name: "HK->US", hops: ["HK-01", "US-01"], enabled: true)
        let assembled = ConfigYamlAssembler.assemble(baseYAML: base, preferences: prefs, chains: [chain])

        XCTAssertTrue(assembled.contains("mixed-port: 7890"))
        XCTAssertFalse(assembled.contains("mixed-port: 9999"))
        XCTAssertTrue(assembled.contains("mode: rule"))
        XCTAssertTrue(assembled.contains("allow-lan: true"))
        XCTAssertTrue(assembled.contains("type: relay"))
        XCTAssertTrue(assembled.contains("name: \"HK->US\""))
    }

    func testSubscriptionHeaderParsingAndRegionClassification() {
        let info = SubscriptionInfo.parseHeader("upload=1024; download=2048; total=10240; expire=1800000000")
        XCTAssertEqual(info?.upload, 1024)
        XCTAssertEqual(info?.download, 2048)
        XCTAssertEqual(info?.total, 10240)
        XCTAssertEqual(info?.expire, 1_800_000_000)

        XCTAssertEqual(RegionClassifier.classify("🇭🇰 Hong Kong 01"), "香港")
        XCTAssertEqual(RegionClassifier.classify("Tokyo BGP 03"), "日本")
        XCTAssertEqual(RegionClassifier.classify("SG-Direct"), "新加坡")
        XCTAssertEqual(RegionClassifier.classify("US-West 01"), "美国")
        XCTAssertEqual(RegionClassifier.classify("Australia Sydney"), "澳大利亚")
        XCTAssertEqual(RegionClassifier.classify("Custom Node"), "其他")
        XCTAssertEqual(TrafficFormatter.duration(3661), "01:01:01")
    }
}
