import Darwin
import Foundation

/// Native macOS POSIX Unix Domain Socket IPC server that drives `QuanClashCore`
/// using the exact 4-byte little-endian uint32 length-prefixed JSON protocol
/// defined in `core/server.go` and `core/dial_socket.go`.
final class CoreIPCClient: @unchecked Sendable {
    private let fixedSocketPath: String?
    private let instanceTag: String = String(UUID().uuidString.prefix(8))
    private let timeoutQueue = DispatchQueue(label: "com.quanclash.core.ipc.timeout", qos: .utility)
    private let stateLock = NSLock()
    private let writeLock = NSLock()

    private var sessionID: UInt64 = 0
    private var activeSocketPath: String = ""
    private var serverFD: Int32 = -1
    private var clientFD: Int32 = -1
    private var process: Process?
    private var stdoutPipe: Pipe?
    private var stderrPipe: Pipe?
    private var recentStderr: String = ""
    private var requestSeq: UInt64 = 0
    private var pending: [String: CheckedContinuation<Data, Error>] = [:]
    private var isRunning = false

    var onEvent: (@Sendable (CorePushEvent) -> Void)?
    var onConnectionStateChanged: (@Sendable (Bool, String?) -> Void)?

    init(socketPath: String? = nil) {
        self.fixedSocketPath = socketPath
    }

    deinit {
        stop()
    }

    /// Searches common bundle & developer paths for the selected core engine binary
    /// (`QuanClashCore` for Mihomo, or `seraph` for the optional Rust Seraph core).
    /// By default, the running `.app` bundle's embedded binary takes priority over stale saved paths.
    static func discoverCoreBinary(
        engine: CoreEngineKind = .mihomo,
        customPath: String? = nil,
        preferCustomPath: Bool = false
    ) -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []

        if preferCustomPath, let customPath, !customPath.isEmpty {
            candidates.append(URL(fileURLWithPath: customPath))
        }
        if let bundleExec = Bundle.main.executableURL?.deletingLastPathComponent() {
            for name in engine.binaryNames {
                candidates.append(bundleExec.appendingPathComponent(name))
            }
        }
        if let resources = Bundle.main.resourceURL {
            for name in engine.binaryNames {
                candidates.append(resources.appendingPathComponent(name))
            }
        }
        if !preferCustomPath, let customPath, !customPath.isEmpty {
            candidates.append(URL(fileURLWithPath: customPath))
        }
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath)
        switch engine {
        case .mihomo:
            candidates.append(cwd.appendingPathComponent("libclash/macos/QuanClashCore"))
            candidates.append(cwd.appendingPathComponent("../libclash/macos/QuanClashCore"))
        case .seraph:
            for name in engine.binaryNames {
                candidates.append(cwd.appendingPathComponent("libclash/macos/\(name)"))
                candidates.append(cwd.appendingPathComponent("../libclash/macos/\(name)"))
                candidates.append(cwd.appendingPathComponent("../Seraph/target/release/\(name)"))
                candidates.append(cwd.appendingPathComponent("../../Seraph/target/release/\(name)"))
                candidates.append(cwd.appendingPathComponent("../seraph/target/release/\(name)"))
                candidates.append(cwd.appendingPathComponent("../../seraph/target/release/\(name)"))
            }
        }

        for url in candidates {
            let resolved = url.standardizedFileURL
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: resolved.path, isDirectory: &isDir),
               !isDir.boolValue,
               fm.isExecutableFile(atPath: resolved.path) {
                return resolved
            }
        }
        return nil
    }

    var isConnected: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return clientFD >= 0
    }

    /// Gracefully shuts down any currently running `QuanClashCore` (including SUID-root
    /// instances where `SIGTERM` from a non-root parent returns `EPERM`) and waits briefly
    /// for it to release listening ports / utun adapters before launching a replacement.
    func stopGracefully(waitMilliseconds: Int = 600) async {
        let oldProcess: Process? = stateLock.withLock { self.process }
        if isConnected {
            _ = try? await invoke(method: .shutdown, timeoutSeconds: 0.45)
        }
        stop()

        guard let oldProcess, oldProcess.isRunning else { return }
        let deadline = Date().addingTimeInterval(Double(waitMilliseconds) / 1000.0)
        while oldProcess.isRunning && Date() < deadline {
            try? await Task.sleep(nanoseconds: 25_000_000)
        }
    }

    /// Starts the local Unix socket server, launches `QuanClashCore <socketPath>`,
    /// and awaits the child core dialing back in.
    func start(coreBinaryURL: URL, connectTimeoutSeconds: Double = 8.0) async throws {
        await stopGracefully(waitMilliseconds: 600)

        let (mySession, sockPath): (UInt64, String) = stateLock.withLock {
            self.sessionID += 1
            let s = self.sessionID
            let path = self.fixedSocketPath ?? "/tmp/QuanClashCore.\(ProcessInfo.processInfo.processIdentifier).\(self.instanceTag).\(s).sock"
            self.activeSocketPath = path
            self.recentStderr = ""
            return (s, path)
        }

        let fd = try createListeningUnixSocket(at: sockPath)
        stateLock.withLock {
            if self.sessionID == mySession {
                self.serverFD = fd
                self.isRunning = true
            }
        }

        let coreName = coreBinaryURL.lastPathComponent
        let proc = Process()
        proc.executableURL = coreBinaryURL
        proc.arguments = [sockPath]
        if coreName == "QuanClashCore" {
            var env = ProcessInfo.processInfo.environment
            if env["GOGC"] == nil {
                env["GOGC"] = "35"
            }
            if env["GOMEMLIMIT"] == nil {
                env["GOMEMLIMIT"] = "96MiB"
            }
            proc.environment = env
        }

        // Continuously drain BOTH stdout (mihomo logrus logs) and stderr into a bounded rolling buffer
        // so pipes never block core and we always have the latest core log line on error/timeout.
        let outPipe = Pipe()
        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            guard let self else { return }
            if let text = String(data: chunk, encoding: .utf8) {
                self.appendStderr(text, session: mySession)
            }
        }
        proc.standardOutput = outPipe

        let errPipe = Pipe()
        errPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            guard let self else { return }
            if let text = String(data: chunk, encoding: .utf8) {
                self.appendStderr(text, session: mySession)
            }
        }
        proc.standardError = errPipe

        proc.terminationHandler = { [weak self] terminated in
            guard let self else { return }
            let isCurrentSession: Bool = self.stateLock.withLock { self.sessionID == mySession }
            guard isCurrentSession else { return }

            let detail = self.latestStderrSummary()
            let suffix = detail.isEmpty ? "（exit \(terminated.terminationStatus)）" : "：\(detail)"
            // If core exited before accept() returned, close serverFD to unblock accept immediately.
            let unacceptedFD: Int32 = self.stateLock.withLock {
                guard self.sessionID == mySession else { return -1 }
                if self.clientFD < 0 && self.serverFD >= 0 {
                    let s = self.serverFD
                    self.serverFD = -1
                    return s
                }
                return -1
            }
            if unacceptedFD >= 0 {
                Darwin.shutdown(unacceptedFD, SHUT_RDWR)
                Darwin.close(unacceptedFD)
            }
            self.handleDisconnect(reason: "\(coreName) 进程已退出\(suffix)", session: mySession)
        }

        do {
            try proc.run()
        } catch {
            proc.terminationHandler = nil
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            stop()
            throw error
        }

        stateLock.withLock {
            if self.sessionID == mySession {
                self.process = proc
                self.stdoutPipe = outPipe
                self.stderrPipe = errPipe
            }
        }

        try await acceptConnection(serverFD: fd, session: mySession, timeoutSeconds: connectTimeoutSeconds)
    }

    /// Starts the Unix socket listener without launching a subprocess (used for unit tests
    /// and externally managed core binaries).
    func startListeningOnly(timeoutSeconds: Double = 5.0) async throws {
        stop()

        let (mySession, sockPath): (UInt64, String) = stateLock.withLock {
            self.sessionID += 1
            let s = self.sessionID
            let path = self.fixedSocketPath ?? "/tmp/QuanClashCore.\(ProcessInfo.processInfo.processIdentifier).\(self.instanceTag).\(s).sock"
            self.activeSocketPath = path
            self.recentStderr = ""
            return (s, path)
        }

        let fd = try createListeningUnixSocket(at: sockPath)
        stateLock.withLock {
            if self.sessionID == mySession {
                self.serverFD = fd
                self.isRunning = true
            }
        }
        try await acceptConnection(serverFD: fd, session: mySession, timeoutSeconds: timeoutSeconds)
    }

    private final class OnceGate: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false

        func tryClaim() -> Bool {
            lock.lock()
            defer { lock.unlock() }
            if done { return false }
            done = true
            return true
        }
    }

    private func acceptConnection(serverFD fd: Int32, session mySession: UInt64, timeoutSeconds: Double) async throws {
        let gate = OnceGate()
        let sessionQueue = DispatchQueue(label: "com.quanclash.core.ipc.session.\(mySession)", qos: .userInitiated)

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            let finish: @Sendable (Result<Void, Error>) -> Void = { result in
                guard gate.tryClaim() else { return }
                cont.resume(with: result)
            }

            timeoutQueue.asyncAfter(deadline: .now() + timeoutSeconds) { [weak self] in
                guard let self else { return }
                let timedOutFD: Int32 = self.stateLock.withLock {
                    guard self.sessionID == mySession, self.clientFD < 0, self.serverFD == fd else { return -1 }
                    self.serverFD = -1
                    return fd
                }
                if timedOutFD >= 0 {
                    Darwin.shutdown(timedOutFD, SHUT_RDWR)
                    Darwin.close(timedOutFD)
                    finish(.failure(CoreIPCError.timeout("connect")))
                }
            }

            sessionQueue.async { [weak self] in
                guard let self else {
                    finish(.failure(CoreIPCError.notConnected))
                    return
                }
                var addr = sockaddr_un()
                var addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
                let accepted = withUnsafeMutablePointer(to: &addr) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                        Darwin.accept(fd, sockPtr, &addrLen)
                    }
                }
                if accepted < 0 {
                    let closeFD: Int32 = self.stateLock.withLock {
                        if self.sessionID == mySession && self.serverFD == fd {
                            self.serverFD = -1
                            return fd
                        }
                        return -1
                    }
                    if closeFD >= 0 { Darwin.close(closeFD) }
                    let detail = self.latestStderrSummary()
                    let err: Error = detail.isEmpty
                        ? CoreIPCError.notConnected
                        : CoreIPCError.coreReturnedError(detail)
                    finish(.failure(err))
                    return
                }

                var noSigPipe: Int32 = 1
                _ = setsockopt(accepted, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size))

                var closeListenFD: Int32 = -1
                self.stateLock.lock()
                if !self.isRunning || self.sessionID != mySession {
                    if self.serverFD == fd {
                        self.serverFD = -1
                        closeListenFD = fd
                    }
                    self.stateLock.unlock()
                    if closeListenFD >= 0 { Darwin.close(closeListenFD) }
                    Darwin.close(accepted)
                    finish(.failure(CoreIPCError.notConnected))
                    return
                }
                self.clientFD = accepted
                if self.serverFD == fd {
                    self.serverFD = -1
                    closeListenFD = fd
                }
                self.stateLock.unlock()
                if closeListenFD >= 0 { Darwin.close(closeListenFD) }

                self.onConnectionStateChanged?(true, nil)
                finish(.success(()))
                self.readLoop(fd: accepted, session: mySession)
            }
        }
    }

    func stop() {
        stateLock.lock()
        sessionID += 1
        isRunning = false
        let cfd = clientFD
        let sfd = serverFD
        let proc = process
        let outP = stdoutPipe
        let errP = stderrPipe
        let oldSock = activeSocketPath
        clientFD = -1
        serverFD = -1
        process = nil
        stdoutPipe = nil
        stderrPipe = nil
        let waiting = pending
        pending.removeAll()
        stateLock.unlock()

        // Detach handlers first so the terminating old process never interferes with a newer session.
        proc?.terminationHandler = nil
        outP?.fileHandleForReading.readabilityHandler = nil
        errP?.fileHandleForReading.readabilityHandler = nil
        if cfd >= 0 {
            Darwin.shutdown(cfd, SHUT_RDWR)
            Darwin.close(cfd)
        }
        if sfd >= 0 {
            Darwin.shutdown(sfd, SHUT_RDWR)
            Darwin.close(sfd)
        }
        if let proc, proc.isRunning {
            proc.terminate()
        }
        if !oldSock.isEmpty {
            unlink(oldSock)
        }

        for (_, cont) in waiting {
            cont.resume(throwing: CoreIPCError.notConnected)
        }
    }

    /// Sends an Action request to `QuanClashCore` and awaits the matching `ActionResult` JSON bytes.
    func invoke(method: CoreActionMethod, data: Any? = nil, timeoutSeconds: Double = 8.0) async throws -> Data {
        guard isConnected else { throw CoreIPCError.notConnected }

        let reqID: String = stateLock.withLock {
            requestSeq += 1
            return "\(method.rawValue)#\(requestSeq)"
        }

        var payload: [String: Any] = [
            "id": reqID,
            "method": method.rawValue
        ]
        if let data {
            payload["data"] = data
        }

        guard JSONSerialization.isValidJSONObject(payload),
              let jsonData = try? JSONSerialization.data(withJSONObject: payload, options: []) else {
            throw CoreIPCError.encodingFailed
        }

        return try await withCheckedThrowingContinuation { cont in
            stateLock.lock()
            let fd = self.clientFD
            if fd < 0 {
                stateLock.unlock()
                cont.resume(throwing: CoreIPCError.notConnected)
                return
            }
            self.pending[reqID] = cont
            stateLock.unlock()

            // Schedule timeout on timeoutQueue (never blocked by readLoop).
            timeoutQueue.asyncAfter(deadline: .now() + timeoutSeconds) { [weak self] in
                guard let self else { return }
                self.stateLock.lock()
                let timedOut = self.pending.removeValue(forKey: reqID)
                self.stateLock.unlock()
                timedOut?.resume(throwing: CoreIPCError.timeout(method.rawValue))
            }

            if !self.writeFrame(fd: fd, data: jsonData) {
                self.stateLock.lock()
                let failed = self.pending.removeValue(forKey: reqID)
                self.stateLock.unlock()
                failed?.resume(throwing: CoreIPCError.notConnected)
            }
        }
    }

    func invokeJSONString<T: Encodable>(method: CoreActionMethod, encodable: T, timeoutSeconds: Double = 8.0) async throws -> Data {
        let encoded = try JSONEncoder().encode(encodable)
        guard let str = String(data: encoded, encoding: .utf8) else {
            throw CoreIPCError.encodingFailed
        }
        return try await invoke(method: method, data: str, timeoutSeconds: timeoutSeconds)
    }

    // MARK: - Stderr Ring Buffer

    private func appendStderr(_ text: String, session: UInt64) {
        stateLock.lock()
        if self.sessionID == session {
            recentStderr.append(text)
            if recentStderr.count > 65_536 {
                recentStderr = String(recentStderr.suffix(32_768))
            }
        }
        stateLock.unlock()
    }

    func clearLogBuffer() {
        stateLock.lock()
        recentStderr = ""
        stateLock.unlock()
    }

    func recentLogsSnapshot() -> String {
        stateLock.lock()
        defer { stateLock.unlock() }
        return recentStderr
    }

    func latestLogLine() -> String {
        latestStderrSummary()
    }

    private func latestStderrSummary() -> String {
        stateLock.lock()
        let raw = recentStderr
        stateLock.unlock()
        return raw
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .last ?? ""
    }

    // MARK: - POSIX Framing Helpers

    private func createListeningUnixSocket(at path: String) throws -> Int32 {
        unlink(path)
        let fd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        if fd < 0 {
            throw CoreIPCError.socketCreationFailed(errno)
        }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        let maxLen = MemoryLayout.size(ofValue: addr.sun_path)
        guard bytes.count < maxLen else {
            Darwin.close(fd)
            throw CoreIPCError.socketBindFailed(ENAMETOOLONG)
        }
        withUnsafeMutableBytes(of: &addr.sun_path) { rawBuf in
            rawBuf.initializeMemory(as: UInt8.self, repeating: 0)
            for (i, b) in bytes.enumerated() {
                rawBuf[i] = b
            }
        }

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        if bindResult != 0 {
            let err = errno
            Darwin.close(fd)
            throw CoreIPCError.socketBindFailed(err)
        }

        if Darwin.listen(fd, 4) != 0 {
            let err = errno
            Darwin.close(fd)
            throw CoreIPCError.socketBindFailed(err)
        }
        return fd
    }

    private func writeFrame(fd: Int32, data: Data) -> Bool {
        var lengthLE = UInt32(data.count).littleEndian
        var frame = Data(bytes: &lengthLE, count: 4)
        frame.append(data)

        writeLock.lock()
        defer { writeLock.unlock() }

        return frame.withUnsafeBytes { rawPtr -> Bool in
            guard let base = rawPtr.baseAddress else { return false }
            var totalWritten = 0
            while totalWritten < frame.count {
                let n = Darwin.write(fd, base.advanced(by: totalWritten), frame.count - totalWritten)
                if n < 0 {
                    if errno == EINTR { continue }
                    return false
                }
                if n == 0 { return false }
                totalWritten += n
            }
            return true
        }
    }

    private func readExact(fd: Int32, count: Int) -> Data? {
        var buffer = Data(count: count)
        let ok = buffer.withUnsafeMutableBytes { rawPtr -> Bool in
            guard let base = rawPtr.baseAddress else { return false }
            var offset = 0
            while offset < count {
                let n = Darwin.read(fd, base.advanced(by: offset), count - offset)
                if n < 0 {
                    if errno == EINTR { continue }
                    return false
                }
                if n == 0 { return false }
                offset += n
            }
            return true
        }
        return ok ? buffer : nil
    }

    private func readLoop(fd: Int32, session mySession: UInt64) {
        while true {
            guard let lenBuf = readExact(fd: fd, count: 4) else {
                handleDisconnect(reason: "IPC 连接已断开", session: mySession)
                return
            }
            let length = lenBuf.withUnsafeBytes { $0.load(as: UInt32.self).littleEndian }
            if length == 0 || length > 64 * 1024 * 1024 {
                handleDisconnect(reason: "收到非法 IPC 帧长度", session: mySession)
                return
            }
            guard let payload = readExact(fd: fd, count: Int(length)) else {
                handleDisconnect(reason: "IPC 读取中断", session: mySession)
                return
            }
            dispatchIncomingFrame(payload, session: mySession)
        }
    }

    private func dispatchIncomingFrame(_ payload: Data, session: UInt64) {
        guard let obj = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
            return
        }
        let id = obj["id"] as? String ?? ""
        let code = obj["code"] as? Int ?? 0

        if id.isEmpty {
            if let dataObj = obj["data"] as? [String: Any],
               let type = dataObj["type"] as? String {
                let inner = dataObj["data"]
                let raw: String
                if let str = inner as? String {
                    raw = str
                } else if let inner, JSONSerialization.isValidJSONObject(inner),
                          let bytes = try? JSONSerialization.data(withJSONObject: inner),
                          let encoded = String(data: bytes, encoding: .utf8) {
                    raw = encoded
                } else if let inner {
                    raw = "\(inner)"
                } else {
                    raw = "{}"
                }
                if type == "log" {
                    if let logDict = inner as? [String: Any],
                       let logPayload = logDict["Payload"] as? String,
                       !logPayload.isEmpty {
                        let level = (logDict["LogLevel"] as? String ?? "info").uppercased()
                        appendStderr("[\(level)] \(logPayload)\n", session: session)
                    } else if !raw.isEmpty && raw != "{}" {
                        appendStderr("\(raw)\n", session: session)
                    }
                }
                onEvent?(CorePushEvent(type: type, rawJSON: raw))
            }
            return
        }

        stateLock.lock()
        let cont = pending.removeValue(forKey: id)
        stateLock.unlock()

        guard let cont else { return }
        if code != 0 {
            let errText = (obj["data"] as? String) ?? "unknown error"
            cont.resume(throwing: CoreIPCError.coreReturnedError(errText))
        } else {
            cont.resume(returning: payload)
        }
    }

    private func handleDisconnect(reason: String, session mySession: UInt64) {
        stateLock.lock()
        guard self.sessionID == mySession else {
            stateLock.unlock()
            return
        }
        let wasConnected = clientFD >= 0
        if clientFD >= 0 {
            Darwin.close(clientFD)
            clientFD = -1
        }
        let waiting = pending
        pending.removeAll()
        stateLock.unlock()

        for (_, cont) in waiting {
            cont.resume(throwing: CoreIPCError.notConnected)
        }
        if wasConnected {
            onConnectionStateChanged?(false, reason)
        }
    }
}
