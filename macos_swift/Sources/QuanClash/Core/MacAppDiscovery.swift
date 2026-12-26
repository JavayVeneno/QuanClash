import AppKit
import Darwin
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

/// Checks and elevates `QuanClashCore` SUID-root permissions on macOS so `utun` VIF/TUN works.
enum CorePrivilegeManager {
    /// Returns true if `binaryPath` is owned by root (`uid == 0`) with the setuid bit (`S_ISUID`) set.
    static func isCoreAuthorized(binaryPath: String) -> Bool {
        var st = stat()
        guard stat(binaryPath, &st) == 0 else { return false }
        let isRoot = st.st_uid == 0
        let hasSetUID = (st.st_mode & S_ISUID) != 0
        return isRoot && hasSetUID
    }

    /// Prompts the user with macOS native administrator dialog to grant SUID-root on `QuanClashCore`.
    static func authorizeCore(binaryPath: String) async -> (ok: Bool, error: String?) {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let escapedShell = "'" + binaryPath.replacingOccurrences(of: "'", with: "'\\''") + "'"
                let shellCmd = "chown root:admin \(escapedShell) && chmod +sx \(escapedShell)"
                let appleScript = "do shell script \"\(shellCmd.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\""))\" with administrator privileges"

                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                proc.arguments = ["-e", appleScript]
                let errPipe = Pipe()
                proc.standardOutput = FileHandle.nullDevice
                proc.standardError = errPipe
                do {
                    try proc.run()
                    proc.waitUntilExit()
                    if proc.terminationStatus == 0 {
                        cont.resume(returning: (true, nil))
                    } else {
                        let data = errPipe.fileHandleForReading.readDataToEndOfFile()
                        let msg = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
                        cont.resume(returning: (false, msg?.isEmpty == false ? msg : "未授予管理员权限"))
                    }
                } catch {
                    cont.resume(returning: (false, error.localizedDescription))
                }
            }
        }
    }
}

/// Manages macOS Wi-Fi / Ethernet HTTP & SOCKS5 system proxy settings via `/usr/sbin/networksetup`.
enum SystemProxyManager {
    static let defaultBypassDomains: [String] = [
        "127.0.0.1",
        "localhost",
        "*.local",
        "192.168.0.0/16",
        "10.0.0.0/8",
        "172.16.0.0/12",
        "::1",
    ]

    static func activeNetworkServices() -> [String] {
        let output = runNetworkSetup(["-listallnetworkservices"]) ?? ""
        let allEnabled = output
            .split(separator: "\n")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("*") && !$0.hasPrefix("An asterisk") && !$0.hasPrefix("星号") }

        let excluded: (String) -> Bool = { name in
            name.localizedCaseInsensitiveContains("Bluetooth")
                || name.contains("蓝牙")
                || name.localizedCaseInsensitiveContains("Bridge")
                || name.contains("网桥")
                || name.localizedCaseInsensitiveContains("FireWire")
                || name.localizedCaseInsensitiveContains("iPhone USB")
        }

        let eligible = allEnabled.filter { !excluded($0) }
        let preferred = eligible.filter {
            $0.localizedCaseInsensitiveContains("Wi-Fi")
                || $0.localizedCaseInsensitiveContains("Ethernet")
                || $0.contains("以太网")
                || $0.localizedCaseInsensitiveContains("LAN")
                || $0.localizedCaseInsensitiveContains("USB")
                || $0.localizedCaseInsensitiveContains("Thunderbolt")
                || $0.contains("雷雳")
                || $0.localizedCaseInsensitiveContains("VirtIO")
                || $0.localizedCaseInsensitiveContains("Network")
                || $0.contains("网络")
        }
        return preferred.isEmpty ? eligible : preferred
    }

    static func isSystemProxyEnabled(port: Int = 7890) -> Bool {
        let services = activeNetworkServices()
        let targets = services.isEmpty ? ["Wi-Fi", "Ethernet"] : services
        for service in targets {
            if let out = runNetworkSetup(["-getwebproxy", service]),
               out.contains("Enabled: Yes"),
               out.contains("Server: 127.0.0.1"),
               out.contains("Port: \(port)") {
                return true
            }
        }
        return false
    }

    static func apply(enabled: Bool, port: Int = 7890, completion: (@Sendable (Bool, [String]) -> Void)? = nil) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = applySync(enabled: enabled, port: port)
            completion?(result.ok, result.services)
        }
    }

    @discardableResult
    static func applySync(enabled: Bool, port: Int = 7890) -> (ok: Bool, services: [String]) {
        let services = activeNetworkServices()
        let targets = services.isEmpty ? ["Wi-Fi", "Ethernet"] : services
        var anySucceeded = false
        for service in targets {
            if enabled {
                let a = runNetworkSetupStatus(["-setwebproxy", service, "127.0.0.1", "\(port)"])
                let b = runNetworkSetupStatus(["-setsecurewebproxy", service, "127.0.0.1", "\(port)"])
                let c = runNetworkSetupStatus(["-setsocksfirewallproxy", service, "127.0.0.1", "\(port)"])
                _ = runNetworkSetupStatus(["-setproxybypassdomains", service] + defaultBypassDomains)
                let d = runNetworkSetupStatus(["-setwebproxystate", service, "on"])
                let e = runNetworkSetupStatus(["-setsecurewebproxystate", service, "on"])
                let f = runNetworkSetupStatus(["-setsocksfirewallproxystate", service, "on"])
                if a || b || c || d || e || f { anySucceeded = true }
            } else {
                let a = runNetworkSetupStatus(["-setwebproxystate", service, "off"])
                let b = runNetworkSetupStatus(["-setsecurewebproxystate", service, "off"])
                let c = runNetworkSetupStatus(["-setsocksfirewallproxystate", service, "off"])
                if a || b || c { anySucceeded = true }
            }
        }
        return (anySucceeded, targets)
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

    private static func runNetworkSetupStatus(_ args: [String]) -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        proc.arguments = args
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }
}
