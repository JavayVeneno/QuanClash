import Foundation

// MARK: - 4-Byte Little-Endian Length-Prefixed Framing (core/server.go)

public enum CoreWireFrame {
    public static func encode(_ payload: Data) -> Data {
        var length = UInt32(payload.count).littleEndian
        var frame = Data(capacity: 4 + payload.count)
        withUnsafeBytes(of: &length) { frame.append(contentsOf: $0) }
        frame.append(payload)
        return frame
    }

    public static func makeActionPayload(
        id: String,
        method: CoreActionMethod,
        data: Any?
    ) throws -> Data {
        var obj: [String: Any] = [
            "id": id,
            "method": method.rawValue,
        ]
        if let data {
            obj["data"] = data
        } else {
            obj["data"] = NSNull()
        }
        return try JSONSerialization.data(withJSONObject: obj, options: [])
    }

    public static func encodeJSONString<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        let data = try encoder.encode(value)
        return String(decoding: data, as: UTF8.self)
    }
}

public struct CoreFrameDecoder {
    private var buffer = Data()

    public init() {}

    public mutating func append(_ chunk: Data) -> [Data] {
        buffer.append(chunk)
        var frames: [Data] = []
        while buffer.count >= 4 {
            let length = buffer.withUnsafeBytes { raw -> UInt32 in
                let ptr = raw.bindMemory(to: UInt8.self)
                let b0 = UInt32(ptr[0])
                let b1 = UInt32(ptr[1]) << 8
                let b2 = UInt32(ptr[2]) << 16
                let b3 = UInt32(ptr[3]) << 24
                return b0 | b1 | b2 | b3
            }
            let total = 4 + Int(length)
            guard buffer.count >= total else { break }
            let payload = buffer.subdata(in: 4..<total)
            frames.append(payload)
            buffer.removeSubrange(0..<total)
        }
        return frames
    }

    public mutating func reset() {
        buffer.removeAll(keepingCapacity: false)
    }
}

// MARK: - Config YAML Merger (Produces <HomeDir>/config.yaml for Mihomo)

public enum ConfigYamlAssembler {
    private static let managedTopKeys: Set<String> = [
        "mixed-port",
        "allow-lan",
        "mode",
        "log-level",
        "ipv6",
        "find-process-mode",
        "tcp-concurrent",
        "unified-delay",
    ]

    public static func assemble(
        baseYAML: String,
        preferences: AppPreferences,
        chains: [ProxyChainConfig] = []
    ) -> String {
        var lines = baseYAML
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")

        // Strip managed scalar top-level overrides so user settings always win cleanly.
        lines.removeAll { line in
            guard !line.hasPrefix(" "), !line.hasPrefix("\t"), !line.hasPrefix("#") else {
                return false
            }
            guard let colon = line.firstIndex(of: ":") else { return false }
            let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
            return managedTopKeys.contains(key)
        }

        let headerBlock = """
        # Managed runtime overrides by QuanClash macOS (SwiftUI)
        mixed-port: \(preferences.mixedPort)
        allow-lan: \(preferences.allowLan ? "true" : "false")
        mode: \(preferences.outboundMode.rawValue)
        log-level: \(preferences.logLevel.rawValue)
        ipv6: \(preferences.ipv6 ? "true" : "false")
        find-process-mode: always
        tcp-concurrent: \(preferences.tcpConcurrent ? "true" : "false")
        unified-delay: \(preferences.unifiedDelay ? "true" : "false")
        """

        var merged = headerBlock + "\n" + lines.joined(separator: "\n")

        // Inject enabled custom Proxy Chains as Mihomo `relay` proxy-groups if `proxy-groups:` exists.
        let activeChains = chains.filter { $0.enabled && $0.hops.count >= 2 }
        if !activeChains.isEmpty,
           let range = merged.range(of: "\nproxy-groups:\n") ?? merged.range(of: "proxy-groups:\n") {
            var chainYaml = ""
            for chain in activeChains {
                let escapedName = chain.name.replacingOccurrences(of: "\"", with: "\\\"")
                chainYaml += "  - name: \"\(escapedName)\"\n"
                chainYaml += "    type: relay\n"
                chainYaml += "    proxies:\n"
                for hop in chain.hops {
                    let escapedHop = hop.replacingOccurrences(of: "\"", with: "\\\"")
                    chainYaml += "      - \"\(escapedHop)\"\n"
                }
            }
            merged.insert(contentsOf: chainYaml, at: range.upperBound)
        }

        return merged
    }

    public static let starterProfileYAML: String = """
    port: 7890
    socks-port: 7891
    allow-lan: false
    mode: rule
    log-level: info
    dns:
      enable: true
      enhanced-mode: fake-ip
      nameserver:
        - 223.5.5.5
        - 119.29.29.29
    proxies: []
    proxy-groups:
      - name: PROXY
        type: select
        proxies:
          - DIRECT
    rules:
      - MATCH,PROXY
    """
}
