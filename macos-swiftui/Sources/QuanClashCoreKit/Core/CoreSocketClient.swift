import Foundation
import Network

public enum CorePushEvent {
    case log(level: String, payload: String)
    case delay(CoreDelayResult)
    case request(ConnectionTracker)
    case providerLoaded(String)
    case geoUpdate(type: String, updating: Bool, error: String?)
    case disconnected(String)
}

public enum CoreClientError: LocalizedError {
    case binaryNotFound(String)
    case notConnected
    case timeout(String)
    case coreError(String)
    case invalidResponse(String)

    public var errorDescription: String? {
        switch self {
        case .binaryNotFound(let path):
            return "未找到 QuanClashCore 内核文件：\(path)"
        case .notConnected:
            return "代理内核尚未连接"
        case .timeout(let method):
            return "内核调用超时：\(method)"
        case .coreError(let msg):
            return msg
        case .invalidResponse(let msg):
            return "内核返回格式异常：\(msg)"
        }
    }
}

/// Manages the local loopback `NWListener`, spawns `QuanClashCore <port>`,
/// and multiplexes 4-byte length-prefixed JSON-RPC frames with push events.
public final class CoreSocketClient: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.quanclash.core.ipc")
    private var listener: NWListener?
    private var connection: NWConnection?
    private var process: Process?
    private var decoder = CoreFrameDecoder()
    private var pending: [String: CheckedContinuation<[String: Any], Error>] = [:]
    private var connectContinuation: CheckedContinuation<Void, Error>?
    private var isConnected = false

    public var onEvent: ((CorePushEvent) -> Void)?
    public private(set) var corePID: Int32?

    public init() {}

    deinit {
        stop()
    }

    public static func locateCoreBinary() -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []

        if let envPath = ProcessInfo.processInfo.environment["QUANCLASH_CORE_PATH"], !envPath.isEmpty {
            candidates.append(URL(fileURLWithPath: envPath))
        }
        if let bundleExec = Bundle.main.executableURL?.deletingLastPathComponent() {
            candidates.append(bundleExec.appendingPathComponent("QuanClashCore"))
            candidates.append(bundleExec.appendingPathComponent("../Resources/QuanClashCore").standardizedFileURL)
        }
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath)
        candidates.append(cwd.appendingPathComponent("QuanClashCore"))
        candidates.append(cwd.appendingPathComponent("dist/QuanClashCore"))
        candidates.append(cwd.appendingPathComponent("../core/QuanClashCore").standardizedFileURL)
        candidates.append(cwd.appendingPathComponent("../macos/Runner/QuanClashCore").standardizedFileURL)

        return candidates.first { fm.isExecutableFile(atPath: $0.path) }
    }

    public func start(binaryURL: URL? = nil) async throws {
        stop()

        guard let coreURL = binaryURL ?? Self.locateCoreBinary() else {
            throw CoreClientError.binaryNotFound("Contents/MacOS/QuanClashCore")
        }

        let port = try await startListener()

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                self.connectContinuation = continuation

                let proc = Process()
                proc.executableURL = coreURL
                proc.arguments = ["\(port)"]
                let errPipe = Pipe()
                proc.standardError = errPipe
                proc.standardOutput = Pipe()
                proc.terminationHandler = { [weak self] terminated in
                    self?.queue.async {
                        self?.handleDisconnect(reason: "内核进程退出 (code=\(terminated.terminationStatus))")
                    }
                }
                do {
                    try proc.run()
                    self.process = proc
                    self.corePID = proc.processIdentifier
                } catch {
                    self.connectContinuation = nil
                    continuation.resume(throwing: error)
                }
            }

            // Guard against a stalled core handshake.
            queue.asyncAfter(deadline: .now() + 8.0) { [weak self] in
                guard let self, let cont = self.connectContinuation else { return }
                self.connectContinuation = nil
                cont.resume(throwing: CoreClientError.timeout("core handshake"))
            }
        }
    }

    public func stop() {
        queue.sync {
            isConnected = false
            decoder.reset()
            connection?.cancel()
            connection = nil
            listener?.cancel()
            listener = nil
            if let proc = process, proc.isRunning {
                proc.terminate()
            }
            process = nil
            corePID = nil

            let waiting = pending
            pending.removeAll()
            for (_, cont) in waiting {
                cont.resume(throwing: CoreClientError.notConnected)
            }
            if let cont = connectContinuation {
                connectContinuation = nil
                cont.resume(throwing: CoreClientError.notConnected)
            }
        }
    }

    public func invoke(
        method: CoreActionMethod,
        data: Any? = nil,
        timeoutSeconds: Double = 10.0
    ) async throws -> Any? {
        let id = "\(method.rawValue)#\(UUID().uuidString)"
        let payload = try CoreWireFrame.makeActionPayload(id: id, method: method, data: data)
        let frame = CoreWireFrame.encode(payload)

        let rawResult: [String: Any] = try await withCheckedThrowingContinuation { continuation in
            queue.async {
                guard self.isConnected, let conn = self.connection else {
                    continuation.resume(throwing: CoreClientError.notConnected)
                    return
                }
                self.pending[id] = continuation
                conn.send(content: frame, completion: .contentProcessed { [weak self] error in
                    if let error {
                        self?.queue.async {
                            if let cont = self?.pending.removeValue(forKey: id) {
                                cont.resume(throwing: error)
                            }
                        }
                    }
                })
                self.queue.asyncAfter(deadline: .now() + timeoutSeconds) { [weak self] in
                    if let cont = self?.pending.removeValue(forKey: id) {
                        cont.resume(throwing: CoreClientError.timeout(method.rawValue))
                    }
                }
            }
        }

        let code = rawResult["code"] as? Int ?? 0
        if code != 0 {
            let msg = (rawResult["data"] as? String) ?? "core error (\(code))"
            throw CoreClientError.coreError(msg)
        }
        return rawResult["data"]
    }

    public func invokeString(
        method: CoreActionMethod,
        data: Any? = nil,
        timeoutSeconds: Double = 10.0
    ) async throws -> String {
        let value = try await invoke(method: method, data: data, timeoutSeconds: timeoutSeconds)
        if let str = value as? String { return str }
        if value == nil || value is NSNull { return "" }
        return "\(value!)"
    }

    public func invokeDecodable<T: Decodable>(
        _ type: T.Type,
        method: CoreActionMethod,
        data: Any? = nil,
        timeoutSeconds: Double = 10.0
    ) async throws -> T {
        let value = try await invoke(method: method, data: data, timeoutSeconds: timeoutSeconds)
        let jsonData: Data
        if let str = value as? String {
            jsonData = Data(str.utf8)
        } else if let obj = value, JSONSerialization.isValidJSONObject(obj) {
            jsonData = try JSONSerialization.data(withJSONObject: obj)
        } else {
            throw CoreClientError.invalidResponse(method.rawValue)
        }
        return try JSONDecoder().decode(T.self, from: jsonData)
    }

    // MARK: - Private Network Listener & Receive Loop

    private func startListener() async throws -> UInt16 {
        let params = NWParameters.tcp
        params.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: .any)
        let nwListener = try NWListener(using: params)

        return try await withCheckedThrowingContinuation { continuation in
            var resumed = false
            nwListener.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    if !resumed, let port = nwListener.port?.rawValue {
                        resumed = true
                        self?.listener = nwListener
                        continuation.resume(returning: port)
                    }
                case .failed(let err):
                    if !resumed {
                        resumed = true
                        continuation.resume(throwing: err)
                    }
                default:
                    break
                }
            }

            nwListener.newConnectionHandler = { [weak self] newConn in
                self?.acceptConnection(newConn)
            }
            nwListener.start(queue: queue)
        }
    }

    private func acceptConnection(_ newConn: NWConnection) {
        connection?.cancel()
        connection = newConn
        decoder.reset()

        newConn.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.isConnected = true
                if let cont = self.connectContinuation {
                    self.connectContinuation = nil
                    cont.resume(returning: ())
                }
                self.receiveNext(on: newConn)
            case .failed(let err):
                self.handleDisconnect(reason: err.localizedDescription)
            case .cancelled:
                self.handleDisconnect(reason: "连接已关闭")
            default:
                break
            }
        }
        newConn.start(queue: queue)
    }

    private func receiveNext(on conn: NWConnection) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                let frames = self.decoder.append(data)
                for frame in frames {
                    self.handleFrame(frame)
                }
            }
            if isComplete || error != nil {
                self.handleDisconnect(reason: error?.localizedDescription ?? "内核断开连接")
                return
            }
            self.receiveNext(on: conn)
        }
    }

    private func handleFrame(_ frame: Data) {
        guard let obj = try? JSONSerialization.jsonObject(with: frame) as? [String: Any] else {
            return
        }
        let id = (obj["id"] as? String) ?? ""
        if !id.isEmpty {
            if let cont = pending.removeValue(forKey: id) {
                cont.resume(returning: obj)
            }
            return
        }

        // Push message (id == "", method == "message")
        guard let messageDict = obj["data"] as? [String: Any],
              let type = messageDict["type"] as? String else {
            return
        }
        let payload = messageDict["data"]

        switch type {
        case "log":
            if let dict = payload as? [String: Any] {
                let level = (dict["LogLevel"] as? String) ?? (dict["type"] as? String) ?? "info"
                let text = (dict["Payload"] as? String) ?? (dict["payload"] as? String) ?? ""
                if !text.isEmpty {
                    onEvent?(.log(level: level, payload: text))
                }
            }
        case "delay":
            if let dict = payload,
               JSONSerialization.isValidJSONObject(dict),
               let raw = try? JSONSerialization.data(withJSONObject: dict),
               let delay = try? JSONDecoder().decode(CoreDelayResult.self, from: raw) {
                onEvent?(.delay(delay))
            }
        case "request":
            if let dict = payload,
               JSONSerialization.isValidJSONObject(dict),
               let raw = try? JSONSerialization.data(withJSONObject: dict),
               let tracker = try? JSONDecoder().decode(ConnectionTracker.self, from: raw) {
                onEvent?(.request(tracker))
            }
        case "loaded":
            if let name = payload as? String {
                onEvent?(.providerLoaded(name))
            }
        case "geoUpdate":
            if let dict = payload as? [String: Any] {
                let gType = (dict["type"] as? String) ?? ""
                let updating = (dict["updating"] as? Bool) ?? false
                let err = dict["error"] as? String
                onEvent?(.geoUpdate(type: gType, updating: updating, error: err))
            }
        default:
            break
        }
    }

    private func handleDisconnect(reason: String) {
        let wasConnected = isConnected
        isConnected = false
        let waiting = pending
        pending.removeAll()
        for (_, cont) in waiting {
            cont.resume(throwing: CoreClientError.notConnected)
        }
        if let cont = connectContinuation {
            connectContinuation = nil
            cont.resume(throwing: CoreClientError.coreError(reason))
        }
        if wasConnected {
            onEvent?(.disconnected(reason))
        }
    }
}
