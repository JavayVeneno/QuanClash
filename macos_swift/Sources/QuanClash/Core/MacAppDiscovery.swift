import AppKit
import Foundation

/// Discovers real installed macOS applications and extracts crisp native `NSImage` icons
/// for the AppFlow studio (mirroring `plugins/appflow/.../AppflowPlugin.swift`).
final class MacAppDiscovery {
    static let shared = MacAppDiscovery()
    private var iconCache: [String: NSImage] = [:]
    private let lock = NSLock()

    func discoverInstalledApps(limit: Int = 28) -> [AppFlowEntry] {
        let fm = FileManager.default
        let searchRoots = [
            "/Applications",
            NSHomeDirectory() + "/Applications",
            "/System/Applications"
        ]

        var seen = Set<String>()
        var found: [AppFlowEntry] = []
        let palette = ["#6C5CE7", "#007AFF", "#0EA5E9", "#10B981", "#F97316", "#EC4899"]

        for root in searchRoots {
            let rootURL = URL(fileURLWithPath: root, isDirectory: true)
            guard let items = try? fm.contentsOfDirectory(
                at: rootURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for item in items {
                guard item.pathExtension.lowercased() == "app" else { continue }
                let resolved = item.resolvingSymlinksInPath()
                let bundlePath = resolved.path
                guard !seen.contains(bundlePath) else { continue }
                guard let bundle = Bundle(url: resolved),
                      let execPath = bundle.executablePath,
                      fm.isExecutableFile(atPath: execPath) else { continue }

                let info = bundle.infoDictionary ?? [:]
                let bundleId = (info["CFBundleIdentifier"] as? String) ?? ""
                if bundleId == Bundle.main.bundleIdentifier || bundleId == "com.quanclash.app" || bundleId == "com.quanclash.macos.swift" {
                    continue
                }

                let rawName = (info["CFBundleDisplayName"] as? String)
                    ?? (info["CFBundleName"] as? String)
                    ?? resolved.deletingPathExtension().lastPathComponent
                let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
                let mono = String(name.prefix(2))
                let colorHex = palette[abs(name.hashValue) % palette.count]

                seen.insert(bundlePath)
                found.append(AppFlowEntry(
                    name: name,
                    bundleId: bundleId.isEmpty ? resolved.lastPathComponent : bundleId,
                    bundlePath: bundlePath,
                    executablePath: execPath,
                    monogram: mono,
                    accentHex: colorHex,
                    targetEgress: "DIRECT",
                    isEnabled: false,
                    activeConnections: 0,
                    trafficLabel: "0 连接"
                ))
            }
        }

        let priorityOrder = ["Cursor", "Google Chrome", "Arc", "Safari", "Telegram", "WeChat", "Slack", "Discord", "Terminal", "Warp", "Visual Studio Code", "Ghostty", "Antigravity"]
        found.sort { a, b in
            let ia = priorityOrder.firstIndex(of: a.name) ?? 999
            let ib = priorityOrder.firstIndex(of: b.name) ?? 999
            if ia != ib { return ia < ib }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }

        return Array(found.prefix(limit))
    }

    func icon(for bundlePath: String) -> NSImage? {
        guard !bundlePath.isEmpty, FileManager.default.fileExists(atPath: bundlePath) else {
            return nil
        }
        lock.lock()
        if let cached = iconCache[bundlePath] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let img = NSWorkspace.shared.icon(forFile: bundlePath)
        img.size = NSSize(width: 64, height: 64)

        lock.lock()
        iconCache[bundlePath] = img
        lock.unlock()
        return img
    }
}

/// Manages macOS Wi-Fi / Ethernet HTTP & SOCKS5 system proxy settings via `/usr/sbin/networksetup`.
enum SystemProxyManager {
    static func activeNetworkServices() -> [String] {
        let output = runNetworkSetup(["-listallnetworkservices"]) ?? ""
        let allEnabled = output
            .split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("*") && !$0.hasPrefix("An asterisk") }

        let preferred = allEnabled.filter {
            $0.localizedCaseInsensitiveContains("Wi-Fi")
                || $0.localizedCaseInsensitiveContains("Ethernet")
                || $0.localizedCaseInsensitiveContains("LAN")
                || $0.localizedCaseInsensitiveContains("USB")
                || $0.localizedCaseInsensitiveContains("Thunderbolt")
                || $0.localizedCaseInsensitiveContains("VirtIO")
        }
        if !preferred.isEmpty {
            return preferred
        }
        // Fallback for virtualized macOS NICs with non-standard names (exclude Bluetooth/Bridge).
        return allEnabled.filter {
            !$0.localizedCaseInsensitiveContains("Bluetooth")
                && !$0.localizedCaseInsensitiveContains("Bridge")
                && !$0.localizedCaseInsensitiveContains("FireWire")
        }
    }

    static func apply(enabled: Bool, port: Int = 7890) {
        DispatchQueue.global(qos: .userInitiated).async {
            applySync(enabled: enabled, port: port)
        }
    }

    static func applySync(enabled: Bool, port: Int = 7890) {
        let services = activeNetworkServices()
        let targets = services.isEmpty ? ["Wi-Fi", "Ethernet"] : services
        for service in targets {
            if enabled {
                _ = runNetworkSetup(["-setwebproxy", service, "127.0.0.1", "\(port)"])
                _ = runNetworkSetup(["-setsecurewebproxy", service, "127.0.0.1", "\(port)"])
                _ = runNetworkSetup(["-setsocksfirewallproxy", service, "127.0.0.1", "\(port)"])
                _ = runNetworkSetup(["-setwebproxystate", service, "on"])
                _ = runNetworkSetup(["-setsecurewebproxystate", service, "on"])
                _ = runNetworkSetup(["-setsocksfirewallproxystate", service, "on"])
            } else {
                _ = runNetworkSetup(["-setwebproxystate", service, "off"])
                _ = runNetworkSetup(["-setsecurewebproxystate", service, "off"])
                _ = runNetworkSetup(["-setsocksfirewallproxystate", service, "off"])
            }
        }
    }

    @discardableResult
    private static func runNetworkSetup(_ args: [String]) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }
}
