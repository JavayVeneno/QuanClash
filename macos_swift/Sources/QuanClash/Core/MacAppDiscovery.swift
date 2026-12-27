import AppKit
import Darwin
import Foundation

/// Discovers real installed macOS applications and extracts crisp native `NSImage` icons
/// for the AppFlow studio (mirroring `plugins/appflow/.../AppflowPlugin.swift`).
final class MacAppDiscovery {
    static let shared = MacAppDiscovery()
    private let iconCache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 36
        cache.totalCostLimit = 2 * 1024 * 1024
        return cache
    }()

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
        let key = bundlePath as NSString
        if let cached = iconCache.object(forKey: key) {
            return cached
        }

        // Rasterize the multi-representation .icns down to a single crisp 84x84 (42pt @2x)
        // bitmap (~28 KB) instead of retaining multi-megabyte 512/1024px icon representations.
        let source = NSWorkspace.shared.icon(forFile: bundlePath)
        let pixelSide = 84
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        var thumbnail: NSImage?
        if let ctx = CGContext(
            data: nil,
            width: pixelSide,
            height: pixelSide,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.interpolationQuality = .high
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            source.draw(
                in: NSRect(x: 0, y: 0, width: pixelSide, height: pixelSide),
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0
            )
            NSGraphicsContext.restoreGraphicsState()
            if let cg = ctx.makeImage() {
                thumbnail = NSImage(cgImage: cg, size: NSSize(width: 42, height: 42))
            }
        }
        let finalImg = thumbnail ?? {
            source.size = NSSize(width: 42, height: 42)
            return source
        }()

        iconCache.setObject(finalImg, forKey: key, cost: pixelSide * pixelSide * 4)
        return finalImg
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
                let shellCmd = "chown root:admin \(escapedShell) && chmod 4755 \(escapedShell) && (xattr -d com.apple.quarantine \(escapedShell) 2>/dev/null || true)"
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

    static func apply(
        enabled: Bool,
        port: Int = 7890,
        bypassDomains: [String] = defaultBypassDomains,
        completion: (@Sendable (Bool, [String]) -> Void)? = nil
    ) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = applySync(enabled: enabled, port: port, bypassDomains: bypassDomains)
            completion?(result.ok, result.services)
        }
    }

    @discardableResult
    static func applySync(
        enabled: Bool,
        port: Int = 7890,
        bypassDomains: [String] = defaultBypassDomains
    ) -> (ok: Bool, services: [String]) {
        let services = activeNetworkServices()
        let targets = services.isEmpty ? ["Wi-Fi", "Ethernet"] : services
        let effectiveBypass = bypassDomains.isEmpty ? defaultBypassDomains : bypassDomains
        var anySucceeded = false
        for service in targets {
            if enabled {
                let a = runNetworkSetupStatus(["-setwebproxy", service, "127.0.0.1", "\(port)"])
                let b = runNetworkSetupStatus(["-setsecurewebproxy", service, "127.0.0.1", "\(port)"])
                let c = runNetworkSetupStatus(["-setsocksfirewallproxy", service, "127.0.0.1", "\(port)"])
                _ = runNetworkSetupStatus(["-setproxybypassdomains", service] + effectiveBypass)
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

/// Manages macOS system DNS takeover while VIF/TUN is enabled (mirroring FlClash `lib/common/system.dart`).
///
/// Why `223.5.5.5` instead of `198.18.0.2`:
/// 1. macOS DHCP DNS (`10.0.2.3`, `192.168.1.1`, etc.) lives on the local LAN subnet (`en0`), so its
///    packets bypass `utun` and leak/poison DNS instead of hitting `tun.dns-hijack: ["any:53"]`.
/// 2. `223.5.5.5` is a public routable IP outside LAN, so while `utun` is up ALL UDP/TCP:53 queries
///    route into `utun` and are immediately hijacked by Mihomo's fake-ip engine (never reaching 223.5.5.5).
/// 3. If the app ever terminates unexpectedly (`SIGKILL`), `223.5.5.5` remains a working DNS resolver so
///    the user's Mac never loses internet access.
enum SystemDNSManager {
    private static let lock = NSLock()
    /// Maps network service name -> original DNS servers (`[]` means DHCP / `Empty`).
    private static var savedOriginDNS: [String: [String]] = [:]
    static let takeoverDNSServer = "223.5.5.5"

    static func apply(enabled: Bool, completion: (@Sendable (Bool) -> Void)? = nil) {
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = enabled ? enableSync() : restoreSync()
            completion?(ok)
        }
    }

    @discardableResult
    static func enableSync() -> Bool {
        let services = SystemProxyManager.activeNetworkServices()
        let targets = services.isEmpty ? ["Wi-Fi", "Ethernet"] : services
        var anyOK = false

        lock.lock()
        for service in targets {
            if savedOriginDNS[service] == nil {
                savedOriginDNS[service] = getDNSServers(for: service)
            }
        }
        lock.unlock()

        for service in targets {
            if runStatus("/usr/sbin/networksetup", ["-setdnsservers", service, takeoverDNSServer]) {
                anyOK = true
            }
        }
        if anyOK {
            flushDNSCache()
        }
        return anyOK
    }

    @discardableResult
    static func restoreSync() -> Bool {
        lock.lock()
        let snapshot = savedOriginDNS
        savedOriginDNS.removeAll()
        lock.unlock()

        guard !snapshot.isEmpty else { return true }
        var anyOK = false
        for (service, origin) in snapshot {
            let args: [String] = origin.isEmpty
                ? ["-setdnsservers", service, "Empty"]
                : (["-setdnsservers", service] + origin)
            if runStatus("/usr/sbin/networksetup", args) {
                anyOK = true
            }
        }
        if anyOK {
            flushDNSCache()
        }
        return anyOK
    }

    private static func getDNSServers(for service: String) -> [String] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        proc.arguments = ["-getdnsservers", service]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            proc.waitUntilExit()
            let out = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if out.isEmpty
                || out.hasPrefix("There aren't any DNS Servers")
                || out.contains("没有任何")
                || out.hasPrefix("**") {
                return []
            }
            return out
                .split(separator: "\n")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        } catch {
            return []
        }
    }

    private static func flushDNSCache() {
        _ = runStatus("/usr/bin/dscacheutil", ["-flushcache"])
    }

    @discardableResult
    private static func runStatus(_ path: String, _ args: [String]) -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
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
