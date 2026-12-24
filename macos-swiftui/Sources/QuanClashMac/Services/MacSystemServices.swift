import AppKit
import Foundation
import QuanClashCoreKit
import ServiceManagement

// MARK: - Installed / Running macOS App Scanner (AppFlow Studio)

public struct MacAppDescriptor: Identifiable, Hashable {
    public var id: String { executablePath }
    public let name: String
    public let bundleId: String
    public let bundlePath: String
    public let executablePath: String
    public let isRunning: Bool
}

public enum InstalledAppScanner {
    public static func scanInstalledApps() -> [MacAppDescriptor] {
        let fm = FileManager.default
        let roots = [
            "/Applications",
            "/System/Applications",
            NSHomeDirectory() + "/Applications",
        ]
        let runningBundles = Set(
            NSWorkspace.shared.runningApplications.compactMap { $0.bundleURL?.path }
        )

        var seen = Set<String>()
        var results: [MacAppDescriptor] = []

        for root in roots {
            guard let entries = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for entry in entries where entry.hasSuffix(".app") {
                let fullPath = (root as NSString).appendingPathComponent(entry)
                guard let bundle = Bundle(path: fullPath),
                      let execPath = bundle.executablePath,
                      !seen.contains(execPath) else { continue }
                seen.insert(execPath)
                let displayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                    ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                    ?? ((entry as NSString).deletingPathExtension)
                results.append(
                    MacAppDescriptor(
                        name: displayName,
                        bundleId: bundle.bundleIdentifier ?? entry,
                        bundlePath: fullPath,
                        executablePath: execPath,
                        isRunning: runningBundles.contains(fullPath)
                    )
                )
            }
        }
        return results.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public static func scanRunningApps() -> [MacAppDescriptor] {
        var seen = Set<String>()
        var results: [MacAppDescriptor] = []
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy != .prohibited,
                  let execURL = app.executableURL else { continue }
            let execPath = execURL.path
            guard !seen.contains(execPath) else { continue }
            seen.insert(execPath)
            let name = app.localizedName ?? execURL.lastPathComponent
            results.append(
                MacAppDescriptor(
                    name: name,
                    bundleId: app.bundleIdentifier ?? name,
                    bundlePath: app.bundleURL?.path ?? execPath,
                    executablePath: execPath,
                    isRunning: true
                )
            )
        }
        return results.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public static func icon(forPath path: String) -> NSImage {
        NSWorkspace.shared.icon(forFile: path)
    }
}

// MARK: - macOS System Proxy Manager (`networksetup`)

public enum SystemProxyService {
    public static func setSystemProxy(
        enabled: Bool,
        port: Int,
        bypassDomains: [String]
    ) async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let services = activeNetworkServices()
                for service in services {
                    if enabled {
                        runNetworkSetup(["-setwebproxy", service, "127.0.0.1", "\(port)"])
                        runNetworkSetup(["-setsecurewebproxy", service, "127.0.0.1", "\(port)"])
                        runNetworkSetup(["-setsocksfirewallproxy", service, "127.0.0.1", "\(port)"])
                        runNetworkSetup(["-setwebproxystate", service, "on"])
                        runNetworkSetup(["-setsecurewebproxystate", service, "on"])
                        runNetworkSetup(["-setsocksfirewallproxystate", service, "on"])
                        if !bypassDomains.isEmpty {
                            runNetworkSetup(["-setproxybypassdomains", service] + bypassDomains)
                        }
                    } else {
                        runNetworkSetup(["-setwebproxystate", service, "off"])
                        runNetworkSetup(["-setsecurewebproxystate", service, "off"])
                        runNetworkSetup(["-setsocksfirewallproxystate", service, "off"])
                    }
                }
                continuation.resume()
            }
        }
    }

    private static func activeNetworkServices() -> [String] {
        let output = runNetworkSetup(["-listallnetworkservices"])
        return output
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("*") && !$0.hasPrefix("An asterisk") }
    }

    @discardableResult
    private static func runNetworkSetup(_ args: [String]) -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        proc.arguments = args
        let out = Pipe()
        proc.standardOutput = out
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            let data = out.fileHandleForReading.readDataToEndOfFile()
            return String(decoding: data, as: UTF8.self)
        } catch {
            return ""
        }
    }
}

// MARK: - Core SUID Privilege Helper (for macOS utun TUN & AppFlow)

public enum CorePrivilegeService {
    public static func isPrivileged(binaryURL: URL) -> Bool {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: binaryURL.path),
              let ownerID = attrs[.ownerAccountID] as? NSNumber,
              let posix = attrs[.posixPermissions] as? NSNumber else {
            return false
        }
        return ownerID.intValue == 0 && (posix.intValue & 0o4000) != 0
    }

    public static func requestPrivilegeElevation(binaryURL: URL) async -> Bool {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let escaped = binaryURL.path.replacingOccurrences(of: "'", with: "'\\''")
                let script = "do shell script \"chown root:wheel '\(escaped)' && chmod 4755 '\(escaped)'\" with administrator privileges"
                let proc = Process()
                proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                proc.arguments = ["-e", script]
                proc.standardOutput = Pipe()
                proc.standardError = Pipe()
                do {
                    try proc.run()
                    proc.waitUntilExit()
                    continuation.resume(returning: proc.terminationStatus == 0)
                } catch {
                    continuation.resume(returning: false)
                }
            }
        }
    }
}

// MARK: - Intranet IPv4 & Launch at Login

public enum IntranetIPService {
    public static func localIPv4() -> String {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return "127.0.0.1" }
        defer { freeifaddrs(ifaddr) }

        var fallback = "127.0.0.1"
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            if isUp && !isLoopback, let sa = current.pointee.ifa_addr, sa.pointee.sa_family == UInt8(AF_INET) {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(
                    sa,
                    socklen_t(sa.pointee.sa_len),
                    &host,
                    socklen_t(host.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                ) == 0 {
                    let ip = String(cString: host)
                    let name = String(cString: current.pointee.ifa_name)
                    if name == "en0" { return ip }
                    fallback = ip
                }
            }
            ptr = current.pointee.ifa_next
        }
        return fallback
    }
}

public enum LaunchAtLoginService {
    public static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    public static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Non-bundle dev runs via `swift run` cannot register SMAppService.
        }
    }
}
