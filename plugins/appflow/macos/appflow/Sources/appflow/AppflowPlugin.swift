import Cocoa
import FlutterMacOS
import Foundation

public class AppflowPlugin: NSObject, FlutterPlugin {
    private var iconCache: [String: Data] = [:]
    private let iconCacheLock = NSLock()
    private let maxIconCacheEntries = 256

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "appflow",
            binaryMessenger: registrar.messenger
        )
        let instance = AppflowPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]

        switch call.method {
        case "discoverInstalledApps":
            DispatchQueue.global(qos: .userInitiated).async {
                let apps = self.discoverInstalledApps()
                DispatchQueue.main.async {
                    result(apps)
                }
            }
        case "listRunningApps":
            result(listRunningApps())
        case "inspectExecutable":
            let path = (args["path"] as? String) ?? ""
            result(inspectExecutable(at: path))
        case "getExecutableIcon":
            let path = (args["path"] as? String) ?? ""
            DispatchQueue.global(qos: .userInitiated).async {
                let png = self.extractIconPNG(for: path)
                DispatchQueue.main.async {
                    if let png = png {
                        result(FlutterStandardTypedData(bytes: png))
                    } else {
                        result(nil)
                    }
                }
            }
        case "launchApp":
            let path = (args["path"] as? String) ?? ""
            launchApplication(at: path, result: result)
        case "startSession":
            // On macOS, AppFlow traffic capture is handled live by Mihomo's utun
            // dynamic process-tree router. Optionally launch/activate the app.
            let sessionId = (args["sessionId"] as? String) ?? ""
            let execPath = (args["executablePath"] as? String) ?? ""
            startMacSession(sessionId: sessionId, executablePath: execPath, result: result)
        case "stopSession", "stopAllSessions":
            // Never force-terminate user macOS apps when disabling a routing rule.
            result(true)
        case "getSessionStatus":
            result(nil)
        case "getAllSessions":
            result([[String: Any]]())
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - App Discovery

    private func discoverInstalledApps() -> [[String: Any]] {
        let fm = FileManager.default
        let homeApps = NSHomeDirectory() + "/Applications"
        let searchRoots = [
            "/Applications",
            homeApps,
            "/System/Applications",
            "/System/Applications/Utilities",
        ]

        var seen = Set<String>()
        var results: [[String: Any]] = []

        func appendAppBundle(at url: URL) {
            let resolved = url.resolvingSymlinksInPath()
            let bundlePath = resolved.path
            guard bundlePath.lowercased().hasSuffix(".app") else { return }
            guard !seen.contains(bundlePath) else { return }
            guard let bundle = Bundle(url: resolved) else { return }
            guard let execPath = bundle.executablePath, !execPath.isEmpty else { return }
            guard fm.isExecutableFile(atPath: execPath) else { return }

            let info = bundle.infoDictionary ?? [:]
            let displayName =
                (info["CFBundleDisplayName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? (info["CFBundleName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? resolved.deletingPathExtension().lastPathComponent
            let bundleId = (info["CFBundleIdentifier"] as? String) ?? ""

            // Exclude QuanClash itself so users don't accidentally loop core traffic.
            if bundleId == Bundle.main.bundleIdentifier || bundleId == "com.quanclash.app" {
                return
            }

            seen.insert(bundlePath)
            results.append([
                "name": displayName.isEmpty ? resolved.deletingPathExtension().lastPathComponent : displayName,
                "executablePath": execPath,
                "bundlePath": bundlePath,
                "publisher": bundleId,
            ])
        }

        for root in searchRoots {
            let rootURL = URL(fileURLWithPath: root, isDirectory: true)
            guard let items = try? fm.contentsOfDirectory(
                at: rootURL,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }
            for item in items {
                if item.pathExtension.lowercased() == "app" {
                    appendAppBundle(at: item)
                } else {
                    // Scan one level deeper (e.g., /Applications/Setapp, /Applications/Utilities).
                    let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                    if isDir, let subItems = try? fm.contentsOfDirectory(
                        at: item,
                        includingPropertiesForKeys: nil,
                        options: [.skipsHiddenFiles]
                    ) {
                        for sub in subItems where sub.pathExtension.lowercased() == "app" {
                            appendAppBundle(at: sub)
                        }
                    }
                }
            }
        }

        // Also include currently running GUI apps residing outside /Applications.
        for running in NSWorkspace.shared.runningApplications {
            guard running.activationPolicy == .regular, let bundleURL = running.bundleURL else {
                continue
            }
            appendAppBundle(at: bundleURL)
        }

        results.sort { a, b in
            let na = (a["name"] as? String) ?? ""
            let nb = (b["name"] as? String) ?? ""
            return na.localizedCaseInsensitiveCompare(nb) == .orderedAscending
        }
        return results
    }

    private func listRunningApps() -> [[String: Any]] {
        var seen = Set<String>()
        var results: [[String: Any]] = []
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular else { continue }
            guard let bundleURL = app.bundleURL else { continue }
            let bundlePath = bundleURL.resolvingSymlinksInPath().path
            let bundleId = app.bundleIdentifier ?? ""
            if bundleId == Bundle.main.bundleIdentifier || bundleId == "com.quanclash.app" {
                continue
            }
            guard !seen.contains(bundlePath) else { continue }
            seen.insert(bundlePath)

            let execPath = app.executableURL?.path ?? Bundle(url: bundleURL)?.executablePath ?? bundlePath
            let name = app.localizedName ?? bundleURL.deletingPathExtension().lastPathComponent
            results.append([
                "name": name,
                "executablePath": execPath,
                "bundlePath": bundlePath,
                "publisher": bundleId,
                "pid": Int(app.processIdentifier),
            ])
        }
        results.sort { a, b in
            let na = (a["name"] as? String) ?? ""
            let nb = (b["name"] as? String) ?? ""
            return na.localizedCaseInsensitiveCompare(nb) == .orderedAscending
        }
        return results
    }

    // MARK: - Executable & Bundle Inspection

    private func inspectExecutable(at rawPath: String) -> [String: Any] {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return [
                "exists": false,
                "supportedX64": false,
                "arch": "missing",
                "canonicalPath": "",
                "displayName": "",
                "errorCode": "empty_path",
            ]
        }

        let fm = FileManager.default
        let inputURL = URL(fileURLWithPath: trimmed).resolvingSymlinksInPath()
        var execPath = inputURL.path
        var displayName = inputURL.deletingPathExtension().lastPathComponent

        if execPath.lowercased().hasSuffix(".app") {
            if let bundle = Bundle(url: inputURL) {
                let info = bundle.infoDictionary ?? [:]
                if let name = (info["CFBundleDisplayName"] as? String) ?? (info["CFBundleName"] as? String),
                   !name.isEmpty {
                    displayName = name
                }
                if let resolvedExec = bundle.executablePath, !resolvedExec.isEmpty {
                    execPath = resolvedExec
                }
            }
        } else if let bundleRoot = extractAppBundlePath(from: execPath),
                  let bundle = Bundle(path: bundleRoot) {
            let info = bundle.infoDictionary ?? [:]
            if let name = (info["CFBundleDisplayName"] as? String) ?? (info["CFBundleName"] as? String),
               !name.isEmpty {
                displayName = name
            }
        }

        guard fm.fileExists(atPath: execPath) else {
            return [
                "exists": false,
                "supportedX64": false,
                "arch": "missing",
                "canonicalPath": execPath,
                "displayName": displayName,
                "errorCode": "file_not_found",
            ]
        }

        let arch = detectMachOArch(at: execPath)
        return [
            "exists": true,
            // macOS TUN/utun process routing supports all native & universal architectures.
            "supportedX64": true,
            "arch": arch,
            "canonicalPath": execPath,
            "displayName": displayName,
            "errorCode": "",
        ]
    }

    private func detectMachOArch(at path: String) -> String {
        guard let handle = FileHandle(forReadingAtPath: path) else {
            return "unknown"
        }
        defer { try? handle.close() }
        let header = handle.readData(ofLength: 16)
        guard header.count >= 8 else { return "unknown" }

        let magic = header.withUnsafeBytes { $0.load(as: UInt32.self) }
        switch magic {
        case 0xCAFEBABE, 0xBEBAFECA, 0xCAFEBABF, 0xBFBAFECA:
            return "universal"
        case 0xFEEDFACF, 0xCFFAEDFE:
            let cpuType = header.withUnsafeBytes { ptr -> UInt32 in
                let raw = ptr.load(fromByteOffset: 4, as: UInt32.self)
                return magic == 0xCFFAEDFE ? raw.byteSwapped : raw
            }
            if cpuType == 0x0100000C { return "arm64" }
            if cpuType == 0x01000007 { return "x86_64" }
            return "64bit"
        default:
            if header.starts(with: Data([0x23, 0x21])) { // "#!"
                return "script"
            }
            return "binary"
        }
    }

    private func extractAppBundlePath(from path: String) -> String? {
        let lower = path.lowercased()
        if lower.hasSuffix(".app") {
            return path
        }
        if let range = lower.range(of: ".app/") {
            let endIdx = path.index(range.upperBound, offsetBy: -1)
            return String(path[..<endIdx])
        }
        return nil
    }

    // MARK: - Native Squircle Icon Extraction

    private func extractIconPNG(for rawPath: String) -> Data? {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let iconTarget = extractAppBundlePath(from: trimmed) ?? trimmed
        guard FileManager.default.fileExists(atPath: iconTarget) else { return nil }

        iconCacheLock.lock()
        if let cached = iconCache[iconTarget] {
            iconCacheLock.unlock()
            return cached
        }
        iconCacheLock.unlock()

        let icon = NSWorkspace.shared.icon(forFile: iconTarget)
        let targetSize = NSSize(width: 128, height: 128)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(targetSize.width),
            pixelsHigh: Int(targetSize.height),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        icon.draw(
            in: NSRect(origin: .zero, size: targetSize),
            from: .zero,
            operation: .copy,
            fraction: 1.0
        )
        NSGraphicsContext.restoreGraphicsState()

        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            return nil
        }

        iconCacheLock.lock()
        if iconCache.count >= maxIconCacheEntries {
            iconCache.removeAll(keepingCapacity: true)
        }
        iconCache[iconTarget] = pngData
        iconCacheLock.unlock()

        return pngData
    }

    // MARK: - Application Launch / Activation

    private func launchApplication(at rawPath: String, result: @escaping FlutterResult) {
        let target = extractAppBundlePath(from: rawPath) ?? rawPath
        let url = URL(fileURLWithPath: target)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { app, error in
            DispatchQueue.main.async {
                if let error = error {
                    result(FlutterError(code: "launch_failed", message: error.localizedDescription, details: nil))
                } else {
                    result(Int(app?.processIdentifier ?? 0))
                }
            }
        }
    }

    private func startMacSession(
        sessionId: String,
        executablePath: String,
        result: @escaping FlutterResult
    ) {
        let target = extractAppBundlePath(from: executablePath) ?? executablePath
        let url = URL(fileURLWithPath: target)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { app, error in
            DispatchQueue.main.async {
                if let error = error {
                    result([
                        "ok": false,
                        "snapshot": [
                            "sessionId": sessionId,
                            "status": "failed",
                            "errorStage": "launch",
                            "errorCode": "open_failed",
                            "errorMessage": error.localizedDescription,
                        ],
                    ])
                    return
                }
                let pid = Int(app?.processIdentifier ?? 0)
                result([
                    "ok": true,
                    "snapshot": [
                        "sessionId": sessionId,
                        "status": "active",
                        "rootPid": pid,
                        "rootAlive": pid > 0,
                        "managedProcessCount": pid > 0 ? 1 : 0,
                        "coverageNote": "Managed via macOS Mihomo utun AppFlow bundle & ancestry rules.",
                    ],
                ])
            }
        }
    }
}
