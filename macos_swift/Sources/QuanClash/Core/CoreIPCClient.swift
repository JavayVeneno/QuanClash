import Darwin
import Foundation

/// Native macOS POSIX Unix Domain Socket IPC server that drives `QuanClashCore`
/// using the exact 4-byte little-endian uint32 length-prefixed JSON protocol
/// defined in `core/server.go` and `core/dial_socket.go`.
final class CoreIPCClient: @unchecked Sendable {
    private let socketPath: String
    private let readQueue = DispatchQueue(label: "com.quanclash.core.ipc.read", qos: .userInitiated)
    private let timeoutQueue = DispatchQueue(label: "com.quanclash.core.ipc.timeout", qos: .utility)
    private let stateLock = NSLock()
    private let writeLock = NSLock()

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
        let pid = ProcessInfo.processInfo.processIdentifier
        self.socketPath = socketPath ?? "/tmp/QuanClashCore.\(pid).sock"
    }

    deinit {
        stop()
    }

    /// Searches common bundle & developer paths for `QuanClashCore`.
    /// By default, the running `.app` bundle's embedded binary takes priority over stale saved paths.
    static func discoverCoreBinary(customPath: String? = nil, preferCustomPath: Bool = false) -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []

        if preferCustomPath, let customPath, !customPath.isEmpty {
            candidates.append(URL(fileURLWithPath: customPath))
        }
        if let bundleExec = Bundle.main.executableURL?.deletingLastPathComponent() {
            candidates.append(bundleExec.appendingPathComponent("QuanClashCore"))
        }
        if let resources = Bundle.main.resourceURL {
            candidates.append(resources.appendingPathComponent("QuanClashCore"))
        }
        if !preferCustomPath, let customPath, !customPath.isEmpty {
            candidates.append(URL(fileURLWithPath: customPath))
        }
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath)
        candidates.append(cwd.appendingPathComponent("libclash/macos/QuanClashCore"))
        candidates.append(cwd.appendingPathComponent("../libclash/macos/QuanClashCore"))

        for url in candidates {
            let resolved = url.standardizedFileURL
            if fm.isExecutableFile(atPath: resolved.path) {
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

    /// Starts the local Unix socket server, launches `QuanClashCore <socketPath>`,
    /// and awaits the child core dialing back in.
    func start(coreBinaryURL: URL, connectTimeoutSeconds: Double = 8.0) async throws {
        stop()

        let fd = try createListeningUnixSocket(at: socketPath)
        stateLock.withLock {
            self.serverFD = fd
            self.isRunning = true
            self.recentStderr = ""
        }

        let proc = Process()
        proc.executableURL = coreBinaryURL
        proc.arguments = [socketPath]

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
                self.appendStderr(text)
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
                self.appendStderr(text)
            }
        }
        proc.standardError = errPipe

        proc.terminationHandler = { [weak self] terminated in
            guard let self else { return }
            let detail = self.latestStderrSummary()
            let suffix = detail.isEmpty ? "（exit \(terminated.terminationStatus)）" : "：\(detail)"
            // If core exited before accept() returned, close serverFD to unblock accept immediately.
            let unacceptedFD: Int32 = self.stateLock.withLock {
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
            self.handleDisconnect(reason: "QuanClashCore 进程已退出\(suffix)")
        }

        do {
            try proc.run()
        } catch {
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            stop()
            throw error
        }

        stateLock.withLock {
            self.process = proc
            self.stdoutPipe = outPipe
            self.stderrPipe = errPipe
        }

        try await acceptConnection(serverFD: fd, timeoutSeconds: connectTimeoutSeconds)
    }

    /// Starts the Unix socket listener without launching a subprocess (used for unit tests
    /// and externally managed core binaries).
    func startListeningOnly(timeoutSeconds: Double = 5.0) async throws {
        stop()

        let fd = try createListeningUnixSocket(at: socketPath)
        stateLock.withLock {
            self.serverFD = fd
            self.isRunning = true
            self.recentStderr = ""
        }
        try await acceptConnection(serverFD: fd, timeoutSeconds: timeoutSeconds)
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

    private func acceptConnection(serverFD fd: Int32, timeoutSeconds: Double) async throws {
        let gate = OnceGate()

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            let finish: @Sendable (Result<Void, Error>) -> Void = { result in
                guard gate.tryClaim() else { return }
                cont.resume(with: result)
            }

            timeoutQueue.asyncAfter(deadline: .now() + timeoutSeconds) { [weak self] in
                guard let self else { return }
                let stillWaiting: Bool = self.stateLock.withLock { self.clientFD < 0 && self.serverFD == fd }
                if stillWaiting {
                    Darwin.shutdown(fd, SHUT_RDWR)
                    Darwin.close(fd)
                    self.stateLock.withLock {
                        if self.serverFD == fd { self.serverFD = -1 }
                    }
                    finish(.failure(CoreIPCError.timeout("connect")))
                }
            }

            readQueue.async { [weak self] in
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
                    let detail = self.latestStderrSummary()
                    let err: Error = detail.isEmpty
                        ? CoreIPCError.notConnected
                        : CoreIPCError.coreReturnedError(detail)
                    finish(.failure(err))
                    return
                }

                var noSigPipe: Int32 = 1
                _ = setsockopt(accepted, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size))

                self.stateLock.lock()
                if !self.isRunning {
                    self.stateLock.unlock()
                    Darwin.close(accepted)
                    finish(.failure(CoreIPCError.notConnected))
                    return
                }
                self.clientFD = accepted
                if self.serverFD == fd {
                    self.serverFD = -1
                }
                self.stateLock.unlock()
                Darwin.close(fd)

                self.onConnectionStateChanged?(true, nil)
                finish(.success(()))
                self.readLoop(fd: accepted)
            }
        }
    }

    func stop() {
        stateLock.lock()
        isRunning = false
        let cfd = clientFD
        let sfd = serverFD
        let proc = process
        let outP = stdoutPipe
        let errP = stderrPipe
        clientFD = -1
        serverFD = -1
        process = nil
        stdoutPipe = nil
        stderrPipe = nil
        let waiting = pending
        pending.removeAll()
        stateLock.unlock()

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
        unlink(socketPath)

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

    private func appendStderr(_ text: String) {
        stateLock.lock()
        recentStderr.append(text)
        if recentStderr.count > 4096 {
            recentStderr = String(recentStderr.suffix(2048))
        }
        stateLock.unlock()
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

    private func readLoop(fd: Int32) {
        while true {
            guard let lenBuf = readExact(fd: fd, count: 4) else {
                handleDisconnect(reason: "IPC 连接已断开")
                return
            }
            let length = lenBuf.withUnsafeBytes { $0.load(as: UInt32.self).littleEndian }
            if length == 0 || length > 64 * 1024 * 1024 {
                handleDisconnect(reason: "收到非法 IPC 帧长度")
                return
            }
            guard let payload = readExact(fd: fd, count: Int(length)) else {
                handleDisconnect(reason: "IPC 读取中断")
                return
            }
            dispatchIncomingFrame(payload)
        }
    }

    private func dispatchIncomingFrame(_ payload: Data) {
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

    private func handleDisconnect(reason: String) {
        stateLock.lock()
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
