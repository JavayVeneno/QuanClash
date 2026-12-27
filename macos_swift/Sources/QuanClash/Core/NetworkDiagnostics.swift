import Darwin
import Foundation

struct FetchedSubscriptionResult {
    let yaml: String
    let suggestedName: String?
    let userInfo: ProfileSubscriptionInfo?
}

enum SubscriptionFetchError: LocalizedError {
    case invalidURL
    case httpError(Int)
    case emptyResponse
    case htmlResponse
    case invalidYAML

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "订阅链接格式无效（需要 http:// 或 https://）"
        case .httpError(let code): return "订阅服务器返回 HTTP \(code)"
        case .emptyResponse: return "订阅响应内容为空"
        case .htmlResponse: return "订阅链接返回了网页（HTML），请检查订阅是否失效、被拦截或需要额外参数"
        case .invalidYAML: return "返回内容不是有效的 Clash / Mihomo YAML 配置"
        }
    }
}

/// Real macOS networking & system telemetry helpers (zero fabricated numbers).
enum NetworkDiagnostics {
    /// Lists all currently UP macOS `utun*` interfaces and their assigned IPv4 addresses (if any).
    static func activeUtunInterfaces() -> [String: String] {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return [:] }
        defer { freeifaddrs(ifaddr) }

        var result: [String: String] = [:]
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let name = String(cString: current.pointee.ifa_name)
            if isUp && name.hasPrefix("utun") {
                if result[name] == nil {
                    result[name] = ""
                }
                if let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                        result[name] = String(cString: hostname)
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return result
    }

    /// Reads the host's real local IPv4 address (e.g. `en0` / `en1`) using POSIX `getifaddrs`.
    static func intranetIPv4() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var preferred: String?
        var fallback: String?
        var ptr: UnsafeMutablePointer<ifaddrs>? = first

        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            if isUp && !isLoopback, let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: hostname)
                    let ifName = String(cString: current.pointee.ifa_name)
                    if ifName == "en0" || ifName == "en1" {
                        preferred = ip
                        break
                    } else if fallback == nil {
                        fallback = ip
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return preferred ?? fallback
    }

    /// Reads the native Swift process's true physical memory footprint (MB) via Mach `TASK_VM_INFO`
    /// (`phys_footprint`, matching macOS Activity Monitor) with fallback to `resident_size`.
    static func currentProcessMemoryMB() -> Double {
        var vmInfo = task_vm_info_data_t()
        var vmCount = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let vmKR: kern_return_t = withUnsafeMutablePointer(to: &vmInfo) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(vmCount)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPtr, &vmCount)
            }
        }
        if vmKR == KERN_SUCCESS && vmInfo.phys_footprint > 0 {
            let mb = Double(vmInfo.phys_footprint) / (1024.0 * 1024.0)
            return (mb * 10.0).rounded() / 10.0
        }

        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let kr: kern_return_t = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), intPtr, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return 0 }
        let mb = Double(info.resident_size) / (1024.0 * 1024.0)
        return (mb * 10.0).rounded() / 10.0
    }

    /// Downloads a real remote Clash subscription over HTTPS and decodes `Subscription-Userinfo`.
    /// Uses the same primary `mihomo/` + `clash-verge` UA as Flutter QuanClash, with fallback
    /// UAs and automatic Base64 / URI-list normalization so airport `?mode=auto` endpoints succeed.
    static func fetchSubscription(urlString: String) async throws -> FetchedSubscriptionResult {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            throw SubscriptionFetchError.invalidURL
        }

        let candidateUAs = [
            "mihomo/1.10.0 QuanClash/v0.1.0 clash-verge Platform/macos",
            "clash-verge/v2.2.3",
            "ClashMetaForAndroid/2.11.5.Meta",
        ]

        var lastRawText: String = ""

        for ua in candidateUAs {
            var request = URLRequest(url: url, timeoutInterval: 20)
            request.setValue(ua, forHTTPHeaderField: "User-Agent")
            request.setValue("*/*", forHTTPHeaderField: "Accept")

            let (data, response) = try await URLSession.shared.data(for: request)
            let http = response as? HTTPURLResponse
            if let http, !(200...299).contains(http.statusCode) {
                throw SubscriptionFetchError.httpError(http.statusCode)
            }
            let rawText = (String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? "")
                .replacingOccurrences(of: "\u{FEFF}", with: "")
            let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                continue
            }
            lastRawText = trimmed

            if let normalizedYAML = ClashConfigParser.normalizeSubscriptionPayload(trimmed) {
                return buildFetchedResult(yaml: normalizedYAML, url: url, http: http)
            }
        }

        if lastRawText.isEmpty {
            throw SubscriptionFetchError.emptyResponse
        }
        let lowerHead = String(lastRawText.prefix(256)).lowercased()
        if lowerHead.contains("<!doctype html") || lowerHead.contains("<html") {
            throw SubscriptionFetchError.htmlResponse
        }
        throw SubscriptionFetchError.invalidYAML
    }

    private static func buildFetchedResult(
        yaml: String,
        url: URL,
        http: HTTPURLResponse?
    ) -> FetchedSubscriptionResult {
        let userInfoHeader = http?.value(forHTTPHeaderField: "Subscription-Userinfo")
            ?? http?.value(forHTTPHeaderField: "subscription-userinfo")
        let userInfo = ClashConfigParser.parseSubscriptionUserInfo(userInfoHeader)

        var suggestedName: String? = nil
        if let disp = http?.value(forHTTPHeaderField: "Content-Disposition") {
            if let range = disp.range(of: "filename*=UTF-8''", options: .caseInsensitive) {
                let raw = String(disp[range.upperBound...]).split(separator: ";").first.map(String.init) ?? ""
                suggestedName = raw.removingPercentEncoding
            } else if let range = disp.range(of: "filename=", options: .caseInsensitive) {
                let raw = String(disp[range.upperBound...]).split(separator: ";").first.map(String.init) ?? ""
                suggestedName = raw.trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
            }
        }
        if suggestedName?.isEmpty != false {
            suggestedName = url.host
        }

        return FetchedSubscriptionResult(yaml: yaml, suggestedName: suggestedName, userInfo: userInfo)
    }

    /// Builds a `URLSession` optionally routed through the local Mihomo HTTP proxy port.
    private static func makeSession(proxyPort: Int?, timeoutSeconds: TimeInterval = 8) -> URLSession {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = timeoutSeconds
        cfg.timeoutIntervalForResource = timeoutSeconds * 1.5
        if let proxyPort, proxyPort > 0 {
            cfg.connectionProxyDictionary = [
                kCFNetworkProxiesHTTPEnable as String: true,
                kCFNetworkProxiesHTTPProxy as String: "127.0.0.1",
                kCFNetworkProxiesHTTPPort as String: proxyPort,
                kCFNetworkProxiesHTTPSEnable as String: true,
                kCFNetworkProxiesHTTPSProxy as String: "127.0.0.1",
                kCFNetworkProxiesHTTPSPort as String: proxyPort,
            ]
        }
        return URLSession(configuration: cfg)
    }

    /// Real HTTPS connectivity latency probe (`https://www.gstatic.com/generate_204`).
    /// Routes through local Mihomo proxy when `proxyPort` is supplied so it reflects active tunnel health.
    static func probeNetworkLatencyMs(proxyPort: Int? = nil) async -> Int? {
        guard let url = URL(string: "https://www.gstatic.com/generate_204") else { return nil }
        let session = makeSession(proxyPort: proxyPort, timeoutSeconds: 6)
        defer { session.invalidateAndCancel() }
        var req = URLRequest(url: url, timeoutInterval: 6)
        req.httpMethod = "HEAD"
        let start = CFAbsoluteTimeGetCurrent()
        do {
            let (_, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...399).contains(http.statusCode) else { return nil }
            let ms = Int(((CFAbsoluteTimeGetCurrent() - start) * 1000.0).rounded())
            return max(1, ms)
        } catch {
            return nil
        }
    }

    /// Measures real download throughput (Mbps) via Cloudflare's lightweight speed endpoint through local proxy.
    static func measureProxyDownloadMbps(proxyPort: Int) async -> Double? {
        guard let url = URL(string: "https://speed.cloudflare.com/__down?bytes=2000000") else { return nil }
        let session = makeSession(proxyPort: proxyPort, timeoutSeconds: 10)
        defer { session.invalidateAndCancel() }
        let req = URLRequest(url: url, timeoutInterval: 10)
        let start = CFAbsoluteTimeGetCurrent()
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode), data.count > 10_000 else {
                return nil
            }
            let elapsed = max(0.05, CFAbsoluteTimeGetCurrent() - start)
            let mbps = (Double(data.count) * 8.0) / (elapsed * 1_000_000.0)
            return (mbps * 10.0).rounded() / 10.0
        } catch {
            return nil
        }
    }

    /// Checks latest GitHub release tag for `JavayVeneno/QuanClash`.
    static func checkLatestRelease(proxyPort: Int? = nil) async -> (tag: String?, error: String?) {
        guard let url = URL(string: "https://api.github.com/repos/JavayVeneno/QuanClash/releases/latest") else {
            return (nil, "无效地址")
        }
        let session = makeSession(proxyPort: proxyPort, timeoutSeconds: 8)
        defer { session.invalidateAndCancel() }
        let currentVersion = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.1.0"
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.setValue("QuanClash-macOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else { return (nil, "网络无响应") }
            if http.statusCode == 404 {
                return ("v\(currentVersion)", nil)
            }
            guard (200...299).contains(http.statusCode) else {
                return (nil, "HTTP \(http.statusCode)")
            }
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tag = obj["tag_name"] as? String {
                return (tag, nil)
            }
            return ("v\(currentVersion)", nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    /// Lightweight WebDAV client (Basic Auth) for cross-device snapshot sync (`PROPFIND` / `PUT` / `GET`).
    static func webDAVRequest(
        method: String,
        urlString: String,
        username: String,
        password: String,
        body: Data? = nil,
        proxyPort: Int? = nil
    ) async -> (statusCode: Int?, data: Data?, error: String?) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return (nil, nil, "WebDAV 地址格式无效")
        }
        let session = makeSession(proxyPort: proxyPort, timeoutSeconds: 12)
        defer { session.invalidateAndCancel() }
        var req = URLRequest(url: url, timeoutInterval: 12)
        req.httpMethod = method
        if !username.isEmpty || !password.isEmpty {
            let token = Data("\(username):\(password)".utf8).base64EncodedString()
            req.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
        }
        if method == "PROPFIND" {
            req.setValue("0", forHTTPHeaderField: "Depth")
        }
        if let body {
            req.httpBody = body
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        }
        do {
            let (data, resp) = try await session.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode
            return (code, data, nil)
        } catch {
            return (nil, nil, error.localizedDescription)
        }
    }

    /// Real non-blocking TCP handshake latency probe to `host:port` (returns ms or `-1` on timeout/failure).
    static func tcpConnectLatencyMs(host: String, port: Int, timeoutMs: Int = 2500) async -> Int {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .utility).async {
                let start = CFAbsoluteTimeGetCurrent()
                var hints = addrinfo()
                hints.ai_socktype = SOCK_STREAM
                hints.ai_family = AF_UNSPEC
                var res: UnsafeMutablePointer<addrinfo>?
                let rc = getaddrinfo(host, String(port), &hints, &res)
                guard rc == 0, let first = res else {
                    cont.resume(returning: -1)
                    return
                }
                defer { freeaddrinfo(first) }

                let fd = socket(first.pointee.ai_family, first.pointee.ai_socktype, first.pointee.ai_protocol)
                guard fd >= 0 else {
                    cont.resume(returning: -1)
                    return
                }
                defer { Darwin.close(fd) }

                let flags = fcntl(fd, F_GETFL, 0)
                _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

                let connectRC = Darwin.connect(fd, first.pointee.ai_addr, first.pointee.ai_addrlen)
                if connectRC == 0 {
                    let ms = max(1, Int(((CFAbsoluteTimeGetCurrent() - start) * 1000.0).rounded()))
                    cont.resume(returning: ms)
                    return
                }
                if errno != EINPROGRESS {
                    cont.resume(returning: -1)
                    return
                }

                var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
                let pollRC = Darwin.poll(&pfd, 1, Int32(timeoutMs))
                guard pollRC > 0 else {
                    cont.resume(returning: -1)
                    return
                }
                var soError: Int32 = 0
                var len = socklen_t(MemoryLayout<Int32>.size)
                if getsockopt(fd, SOL_SOCKET, SO_ERROR, &soError, &len) == 0 && soError == 0 {
                    let ms = max(1, Int(((CFAbsoluteTimeGetCurrent() - start) * 1000.0).rounded()))
                    cont.resume(returning: ms)
                } else {
                    cont.resume(returning: -1)
                }
            }
        }
    }
}
