import Foundation
#if canImport(Darwin)
import Darwin
#endif

struct McpAuditEntry: Identifiable, Hashable {
    let id = UUID()
    let timestamp: Date
    let toolName: String
    let isWrite: Bool
    let status: String // "ok" | "denied" | "error"
    let detail: String
}

struct McpToolDescriptor {
    let name: String
    let description: String
    let isWrite: Bool
    let inputSchema: [String: Any]

    func toJSON() -> [String: Any] {
        [
            "name": name,
            "description": description,
            "inputSchema": inputSchema
        ]
    }
}

struct McpConfig: Codable, Hashable {
    var enabled: Bool = false
    var port: Int = 17890
    var allowWrite: Bool = false
    var token: String

    static func generateToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 24)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status == errSecSuccess {
            return bytes.map { String(format: "%02x", $0) }.joined()
        }
        return UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    }

    static func makeDefault() -> McpConfig {
        McpConfig(enabled: false, port: 17890, allowWrite: false, token: generateToken())
    }

    func clientConfigJSON(activePort: Int? = nil) -> String {
        let p = activePort ?? port
        let obj: [String: Any] = [
            "mcpServers": [
                "quanclash": [
                    "url": "http://127.0.0.1:\(p)/mcp",
                    "headers": [
                        "Authorization": "Bearer \(token)"
                    ]
                ]
            ]
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }
}

enum McpToolRegistry {
    static let tools: [McpToolDescriptor] = [
        McpToolDescriptor(
            name: "quanclash_get_status",
            description: "获取 QuanClash 当前运行状态（内核引擎、版本、内存、模式、TUN/系统代理、当前订阅名）。绝不返回密码或订阅链接。",
            isWrite: false,
            inputSchema: ["type": "object", "properties": [:] as [String: Any]]
        ),
        McpToolDescriptor(
            name: "quanclash_list_proxies",
            description: "列出当前策略组、选中的节点、成员数量与延迟。",
            isWrite: false,
            inputSchema: ["type": "object", "properties": [:] as [String: Any]]
        ),
        McpToolDescriptor(
            name: "quanclash_list_chains",
            description: "列出自动发现的订阅自带链（零克隆）以及用户自建链式代理。",
            isWrite: false,
            inputSchema: ["type": "object", "properties": [:] as [String: Any]]
        ),
        McpToolDescriptor(
            name: "quanclash_list_routing_packs",
            description: "列出官方内置、社区高星精选、自定义及自动发现的智能路由方案。",
            isWrite: false,
            inputSchema: ["type": "object", "properties": [:] as [String: Any]]
        ),
        McpToolDescriptor(
            name: "quanclash_get_diagnostics",
            description: "获取当前 DNS 路由路径诊断与双出口分流风险提示。",
            isWrite: false,
            inputSchema: ["type": "object", "properties": [:] as [String: Any]]
        ),
        McpToolDescriptor(
            name: "quanclash_list_connections",
            description: "查看当前活跃连接（可按关键词过滤，默认最多 50 条）。",
            isWrite: false,
            inputSchema: [
                "type": "object",
                "properties": [
                    "query": ["type": "string", "description": "域名或进程关键词"],
                    "limit": ["type": "integer", "description": "最大返回条数（1-100）"]
                ]
            ]
        ),
        McpToolDescriptor(
            name: "quanclash_test_delay",
            description: "对指定代理节点或策略组触发延迟测速。",
            isWrite: false,
            inputSchema: [
                "type": "object",
                "required": ["proxyName"],
                "properties": [
                    "proxyName": ["type": "string", "description": "节点或策略组名"]
                ]
            ]
        ),
        McpToolDescriptor(
            name: "quanclash_switch_proxy",
            description: "切换指定策略组选中的节点（需要开启允许 MCP 写入）。",
            isWrite: true,
            inputSchema: [
                "type": "object",
                "required": ["groupName", "proxyName"],
                "properties": [
                    "groupName": ["type": "string"],
                    "proxyName": ["type": "string"]
                ]
            ]
        ),
        McpToolDescriptor(
            name: "quanclash_switch_mode",
            description: "切换出站模式：rule / global / direct（需要开启允许 MCP 写入）。",
            isWrite: true,
            inputSchema: [
                "type": "object",
                "required": ["mode"],
                "properties": [
                    "mode": ["type": "string", "enum": ["rule", "global", "direct"]]
                ]
            ]
        ),
        McpToolDescriptor(
            name: "quanclash_activate_routing_pack",
            description: "启用指定 ID 的智能路由方案（需要开启允许 MCP 写入）。",
            isWrite: true,
            inputSchema: [
                "type": "object",
                "required": ["packId"],
                "properties": [
                    "packId": ["type": "string"]
                ]
            ]
        ),
        McpToolDescriptor(
            name: "quanclash_add_custom_rule",
            description: "向当前自定义规则方案追加一条分流规则（需要开启允许 MCP 写入）。",
            isWrite: true,
            inputSchema: [
                "type": "object",
                "required": ["rule"],
                "properties": [
                    "rule": ["type": "string", "description": "例如 DOMAIN-SUFFIX,example.com,@exit_clean"]
                ]
            ]
        ),
        McpToolDescriptor(
            name: "quanclash_switch_core",
            description: "切换代理内核：mihomo / seraph（需要开启允许 MCP 写入）。",
            isWrite: true,
            inputSchema: [
                "type": "object",
                "required": ["engine"],
                "properties": [
                    "engine": ["type": "string", "enum": ["mihomo", "seraph"]]
                ]
            ]
        )
    ]

    static func descriptor(for name: String) -> McpToolDescriptor? {
        tools.first { $0.name == name }
    }
}

/// Loopback-only HTTP/1.1 Streamable MCP server (`127.0.0.1:<port>/mcp`) with Bearer auth.
final class QuanClashMcpServer {
    typealias ToolHandler = (_ name: String, _ args: [String: Any]) -> Result<[String: Any], McpToolCallError>

    struct McpToolCallError: Error {
        let message: String
        let status: String // "denied" | "error"
    }

    private let queue = DispatchQueue(label: "com.quanclash.mcp.server", qos: .userInitiated)
    private let lock = NSLock()
    private var listenFD: Int32 = -1
    private var _running = false
    private var _boundPort: Int = 0
    private var _token: String = ""
    private var _allowWrite = false
    private var _auditLog: [McpAuditEntry] = []

    var toolHandler: ToolHandler?
    var onAudit: ((McpAuditEntry) -> Void)?

    var isRunning: Bool {
        lock.lock(); defer { lock.unlock() }
        return _running
    }

    var boundPort: Int {
        lock.lock(); defer { lock.unlock() }
        return _boundPort
    }

    var auditLog: [McpAuditEntry] {
        lock.lock(); defer { lock.unlock() }
        return _auditLog
    }

    func updateSecurity(token: String, allowWrite: Bool) {
        lock.lock()
        _token = token
        _allowWrite = allowWrite
        lock.unlock()
    }

    func start(port: Int, token: String, allowWrite: Bool) throws {
        stop()

        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw NSError(domain: "McpServer", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: "Failed to create loopback socket"])
        }

        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(port).bigEndian
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))

        let bindRes = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                bind(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindRes == 0 else {
            let err = errno
            close(fd)
            throw NSError(domain: "McpServer", code: Int(err), userInfo: [NSLocalizedDescriptionKey: "MCP 端口 \(port) 绑定失败 (errno \(err))"])
        }

        guard listen(fd, 16) == 0 else {
            let err = errno
            close(fd)
            throw NSError(domain: "McpServer", code: Int(err), userInfo: [NSLocalizedDescriptionKey: "MCP 监听失败 (errno \(err))"])
        }

        var boundAddr = sockaddr_in()
        var addrLen = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &boundAddr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                getsockname(fd, sa, &addrLen)
            }
        }
        let actualPort = Int(UInt16(bigEndian: boundAddr.sin_port))

        lock.lock()
        listenFD = fd
        _running = true
        _boundPort = actualPort
        _token = token
        _allowWrite = allowWrite
        lock.unlock()

        queue.async { [weak self] in
            self?.acceptLoop(serverFD: fd)
        }
    }

    func stop() {
        lock.lock()
        let fd = listenFD
        listenFD = -1
        _running = false
        _boundPort = 0
        lock.unlock()

        if fd >= 0 {
            shutdown(fd, SHUT_RDWR)
            close(fd)
        }
    }

    private func acceptLoop(serverFD: Int32) {
        while true {
            var clientAddr = sockaddr_in()
            var clientLen = socklen_t(MemoryLayout<sockaddr_in>.size)
            let clientFD = withUnsafeMutablePointer(to: &clientAddr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    accept(serverFD, sa, &clientLen)
                }
            }
            if clientFD < 0 {
                break
            }
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.handleClient(fd: clientFD)
            }
        }
    }

    private func handleClient(fd: Int32) {
        defer { close(fd) }
        var timeout = timeval(tv_sec: 5, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))

        guard let request = readHTTPRequest(fd: fd) else { return }

        let path = request.path.split(separator: "?", maxSplits: 1).first.map(String.init) ?? request.path
        if request.method == "OPTIONS" {
            sendHTTP(fd: fd, status: "204 No Content", body: Data())
            return
        }
        if path == "/health" && request.method == "GET" {
            let body = try? JSONSerialization.data(withJSONObject: ["ok": true, "server": "quanclash-mcp"])
            sendHTTP(fd: fd, status: "200 OK", body: body ?? Data())
            return
        }
        guard path == "/mcp" else {
            let body = try? JSONSerialization.data(withJSONObject: ["error": "not found"])
            sendHTTP(fd: fd, status: "404 Not Found", body: body ?? Data())
            return
        }
        guard request.method == "POST" else {
            let body = try? JSONSerialization.data(withJSONObject: ["error": "method not allowed"])
            sendHTTP(fd: fd, status: "405 Method Not Allowed", body: body ?? Data())
            return
        }

        lock.lock()
        let expectedToken = _token
        let allowWrite = _allowWrite
        lock.unlock()

        let authHeader = request.headers["authorization"] ?? ""
        let providedToken = authHeader.lowercased().hasPrefix("bearer ")
            ? String(authHeader.dropFirst(7)).trimmingCharacters(in: .whitespaces)
            : ""
        guard constantTimeEquals(providedToken, expectedToken), !expectedToken.isEmpty else {
            let body = try? JSONSerialization.data(withJSONObject: ["error": "unauthorized"])
            sendHTTP(fd: fd, status: "401 Unauthorized", body: body ?? Data())
            return
        }

        guard let rpc = (try? JSONSerialization.jsonObject(with: request.body)) as? [String: Any],
              let method = rpc["method"] as? String else {
            let errObj: [String: Any] = [
                "jsonrpc": "2.0",
                "id": NSNull(),
                "error": ["code": -32700, "message": "Invalid JSON-RPC request"]
            ]
            let data = (try? JSONSerialization.data(withJSONObject: errObj)) ?? Data()
            sendHTTP(fd: fd, status: "400 Bad Request", body: data)
            return
        }

        let id = rpc["id"]
        if id == nil {
            // Notification (e.g., notifications/initialized)
            sendHTTP(fd: fd, status: "202 Accepted", body: Data())
            return
        }

        let response = dispatchRPC(id: id!, method: method, params: rpc["params"] as? [String: Any] ?? [:], allowWrite: allowWrite)
        let data = (try? JSONSerialization.data(withJSONObject: response)) ?? Data()
        sendHTTP(fd: fd, status: "200 OK", body: data)
    }

    private func dispatchRPC(id: Any, method: String, params: [String: Any], allowWrite: Bool) -> [String: Any] {
        switch method {
        case "initialize":
            return [
                "jsonrpc": "2.0",
                "id": id,
                "result": [
                    "protocolVersion": "2024-11-05",
                    "capabilities": [
                        "tools": [:] as [String: Any]
                    ],
                    "serverInfo": [
                        "name": "quanclash-mcp",
                        "version": "1.0.0"
                    ]
                ]
            ]

        case "ping":
            return ["jsonrpc": "2.0", "id": id, "result": [:] as [String: Any]]

        case "tools/list":
            return [
                "jsonrpc": "2.0",
                "id": id,
                "result": [
                    "tools": McpToolRegistry.tools.map { $0.toJSON() }
                ]
            ]

        case "tools/call":
            guard let toolName = params["name"] as? String,
                  let desc = McpToolRegistry.descriptor(for: toolName) else {
                return [
                    "jsonrpc": "2.0",
                    "id": id,
                    "error": ["code": -32602, "message": "Unknown MCP tool"]
                ]
            }
            if desc.isWrite && !allowWrite {
                recordAudit(toolName: toolName, isWrite: true, status: "denied", detail: "写入权限未开启")
                return [
                    "jsonrpc": "2.0",
                    "id": id,
                    "result": [
                        "isError": true,
                        "content": [
                            ["type": "text", "text": "拒绝执行：请在 QuanClash 设置 → 内核与 DNS → MCP 服务中开启「允许修改配置」。"]
                        ]
                    ]
                ]
            }
            let args = params["arguments"] as? [String: Any] ?? [:]
            guard let handler = toolHandler else {
                return [
                    "jsonrpc": "2.0",
                    "id": id,
                    "result": [
                        "isError": true,
                        "content": [["type": "text", "text": "MCP handler unavailable"]]
                    ]
                ]
            }
            switch handler(toolName, args) {
            case .success(let payload):
                recordAudit(toolName: toolName, isWrite: desc.isWrite, status: "ok", detail: "完成")
                let text = (try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]))
                    .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
                return [
                    "jsonrpc": "2.0",
                    "id": id,
                    "result": [
                        "content": [["type": "text", "text": text]]
                    ]
                ]
            case .failure(let err):
                recordAudit(toolName: toolName, isWrite: desc.isWrite, status: err.status, detail: err.message)
                return [
                    "jsonrpc": "2.0",
                    "id": id,
                    "result": [
                        "isError": true,
                        "content": [["type": "text", "text": err.message]]
                    ]
                ]
            }

        default:
            return [
                "jsonrpc": "2.0",
                "id": id,
                "error": ["code": -32601, "message": "Method not found: \(method)"]
            ]
        }
    }

    private func recordAudit(toolName: String, isWrite: Bool, status: String, detail: String) {
        let entry = McpAuditEntry(timestamp: Date(), toolName: toolName, isWrite: isWrite, status: status, detail: detail)
        lock.lock()
        _auditLog.insert(entry, at: 0)
        if _auditLog.count > 100 {
            _auditLog.removeLast(_auditLog.count - 100)
        }
        lock.unlock()
        onAudit?(entry)
    }

    private func constantTimeEquals(_ a: String, _ b: String) -> Bool {
        let ab = Array(a.utf8)
        let bb = Array(b.utf8)
        guard ab.count == bb.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<ab.count {
            diff |= ab[i] ^ bb[i]
        }
        return diff == 0
    }

    private struct HTTPRequest {
        let method: String
        let path: String
        let headers: [String: String]
        let body: Data
    }

    private func readHTTPRequest(fd: Int32) -> HTTPRequest? {
        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        let headerSep = Data("\r\n\r\n".utf8)
        var headerEndRange: Range<Data.Index>? = nil

        while headerEndRange == nil {
            let n = recv(fd, &chunk, chunk.count, 0)
            if n <= 0 { return nil }
            buffer.append(chunk, count: n)
            if buffer.count > 64 * 1024 { return nil }
            headerEndRange = buffer.range(of: headerSep)
        }

        guard let endRange = headerEndRange,
              let headerText = String(data: buffer[..<endRange.lowerBound], encoding: .utf8) else {
            return nil
        }
        let lines = headerText.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return nil }
        let reqParts = requestLine.split(separator: " ")
        guard reqParts.count >= 2 else { return nil }
        let method = String(reqParts[0]).uppercased()
        let path = String(reqParts[1])

        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            if let colon = line.firstIndex(of: ":") {
                let k = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let v = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers[k] = v
            }
        }

        let contentLength = min(Int(headers["content-length"] ?? "0") ?? 0, 2 * 1024 * 1024)
        var body = Data(buffer[endRange.upperBound...])
        while body.count < contentLength {
            let n = recv(fd, &chunk, chunk.count, 0)
            if n <= 0 { break }
            body.append(chunk, count: n)
        }
        if body.count > contentLength {
            body = body.prefix(contentLength)
        }
        return HTTPRequest(method: method, path: path, headers: headers, body: body)
    }

    private func sendHTTP(fd: Int32, status: String, body: Data) {
        let header = """
        HTTP/1.1 \(status)\r
        Content-Type: application/json; charset=utf-8\r
        Content-Length: \(body.count)\r
        Connection: close\r
        \r

        """
        var packet = Data(header.utf8)
        packet.append(body)
        packet.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var sent = 0
            while sent < packet.count {
                let n = send(fd, base.advanced(by: sent), packet.count - sent, 0)
                if n <= 0 { break }
                sent += n
            }
        }
    }
}
