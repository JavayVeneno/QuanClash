import AppKit
import Foundation
import Observation
import QuanClashCoreKit
import SwiftUI

public struct ToastMessage: Identifiable, Equatable {
    public let id = UUID()
    public let text: String
    public let isError: Bool

    public init(_ text: String, isError: Bool = false) {
        self.text = text
        self.isError = isError
    }
}

@MainActor
@Observable
public final class AppStore {
    // MARK: - Navigation & Shell UI State
    public var selectedDestination: SidebarDestination = .dashboard
    public var showCommandPalette = false
    public var isWindowPinned = false
    public var toast: ToastMessage?

    // MARK: - Core Runtime State
    public var coreStatus: CoreStatus = .disconnected
    public var coreVersion: String = "mihomo"
    public var coreBinaryPath: String = ""
    public var corePrivileged: Bool = false
    public var lastCoreError: String?
    public var runSeconds: Int = 0
    public var memoryBytes: UInt64 = 0
    public var currentSpeed = TrafficPair()
    public var totalTraffic = TrafficPair()
    public var speedHistory: [TrafficSample] = []
    public var localIP: String = "127.0.0.1"
    public var detectedPublicIP: String = "—"
    public var detectedPublicCountry: String = ""
    public var isDetectingNetwork = false

    // MARK: - Proxies & Latency & Quality
    public var groups: [ProxyGroupModel] = []
    public var nodesByName: [String: ProxyNodeModel] = [:]
    public var selectedMap: [String: String] = [:]
    public var delays: [String: Int32] = [:]
    public var testingNodes: Set<String> = []
    public var isBatchTesting = false
    public var nodeQualities: [String: NodeQualityResult] = [:]
    public var inspectingQualityNode: String?
    public var isProbingQuality = false

    // MARK: - Proxy Chains
    public var proxyChains: [ProxyChainConfig] = []

    // MARK: - AppFlow (macOS utun Per-App Routing)
    public var appFlowRules: [AppFlowRuleSpec] = []
    public var appFlowStatuses: [String: AppFlowRuleStatus] = [:]
    public var appFlowCoreActive = false

    // MARK: - Profiles
    public var profiles: [ProfileItem] = []
    public var activeProfileID: String?
    public var isImportingProfile = false

    // MARK: - Connections, Requests & Logs
    public var connections: [ConnectionTracker] = []
    public var requests: [ConnectionTracker] = []
    public var logs: [LogEntry] = []
    public var logsPaused = false

    // MARK: - Preferences
    public var preferences = AppPreferences()

    // MARK: - Private Infrastructure
    private let client = CoreSocketClient()
    private var tickTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private let fm = FileManager.default

    public let homeDirectory: URL
    public let profilesDirectory: URL
    private let stateFileURL: URL

    public init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        self.homeDirectory = appSupport.appendingPathComponent("QuanClashMac", isDirectory: true)
        self.profilesDirectory = homeDirectory.appendingPathComponent("profiles", isDirectory: true)
        self.stateFileURL = homeDirectory.appendingPathComponent("state.json")

        try? fm.createDirectory(at: homeDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: profilesDirectory, withIntermediateDirectories: true)

        loadPersistedState()
        ensureStarterProfile()
        refreshEnvironmentInfo()

        client.onEvent = { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleCoreEvent(event)
            }
        }

        if preferences.autoStartCore {
            Task { await startCore() }
        }
    }

    // MARK: - Computed Summaries

    public var activeProfile: ProfileItem? {
        profiles.first(where: { $0.id == activeProfileID }) ?? profiles.first
    }

    public var primaryGroup: ProxyGroupModel? {
        groups.first(where: { $0.name != "GLOBAL" && $0.name != "DIRECT" && $0.isSelectable })
            ?? groups.first
    }

    public var currentNodeName: String {
        if preferences.outboundMode == .direct { return "直连 (DIRECT)" }
        if preferences.outboundMode == .global,
           let global = groups.first(where: { $0.name == "GLOBAL" }) {
            return resolveRealNode(global.now)
        }
        guard let group = primaryGroup else { return "未选择" }
        return resolveRealNode(group.now)
    }

    public var currentNodeDelay: Int32? {
        delays[currentNodeName]
    }

    public var selectableEgressNames: [String] {
        var names: [String] = ["DIRECT", "REJECT"]
        for g in groups where !names.contains(g.name) {
            names.append(g.name)
        }
        for node in nodesByName.values.sorted(by: { $0.name < $1.name }) where !node.isGroup && !names.contains(node.name) {
            names.append(node.name)
        }
        return names
    }

    public var leafNodeNames: [String] {
        nodesByName.values
            .filter { !$0.isGroup && $0.name != "DIRECT" && $0.name != "REJECT" }
            .map(\.name)
            .sorted()
    }

    public func resolveRealNode(_ name: String, depth: Int = 0) -> String {
        guard depth < 6 else { return name }
        if let group = groups.first(where: { $0.name == name }), !group.now.isEmpty, group.now != name {
            return resolveRealNode(group.now, depth: depth + 1)
        }
        return name
    }

    // MARK: - Toast & Window Controls

    public func showToast(_ text: String, isError: Bool = false) {
        toast = ToastMessage(text, isError: isError)
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    public func toggleWindowPin() {
        isWindowPinned.toggle()
        let level: NSWindow.Level = isWindowPinned ? .floating : .normal
        for win in NSApplication.shared.windows where win.canBecomeMain {
            win.level = level
        }
        showToast(isWindowPinned ? "窗口已置顶" : "已取消窗口置顶")
    }

    public func refreshEnvironmentInfo() {
        localIP = IntranetIPService.localIPv4()
        if let bin = CoreSocketClient.locateCoreBinary() {
            coreBinaryPath = bin.path
            corePrivileged = CorePrivilegeService.isPrivileged(binaryURL: bin)
        } else {
            coreBinaryPath = "未检测到 QuanClashCore"
            corePrivileged = false
        }
        preferences.launchAtLogin = LaunchAtLoginService.isEnabled
    }

    // MARK: - Core Lifecycle

    public func toggleCore() async {
        if coreStatus == .connected || coreStatus == .connecting {
            await stopCore()
        } else {
            await startCore()
        }
    }

    public func startCore() async {
        guard coreStatus != .connecting else { return }
        coreStatus = .connecting
        lastCoreError = nil
        refreshEnvironmentInfo()

        do {
            try await client.start()

            let initJSON = try CoreWireFrame.encodeJSONString(
                CoreInitParams(homeDir: homeDirectory.path, version: 1)
            )
            _ = try await client.invoke(method: .initClash, data: initJSON)

            try writeActiveRuntimeConfig()

            let setupJSON = try CoreWireFrame.encodeJSONString(
                CoreSetupParams(selectedMap: selectedMap, testURL: preferences.testURL)
            )
            let setupErr = try await client.invokeString(method: .setupConfig, data: setupJSON, timeoutSeconds: 15)
            if !setupErr.isEmpty {
                throw CoreClientError.coreError("配置加载失败：\(setupErr)")
            }

            _ = try await client.invoke(method: .startListener)
            _ = try await client.invoke(method: .startLog)

            await applyRuntimeUpdateConfig()

            if let ver = try? await client.invokeString(method: .getVersion), !ver.isEmpty {
                coreVersion = ver
            }

            coreStatus = .connected
            runSeconds = 0
            await refreshProxies()
            await syncAppFlowRules()

            if preferences.systemProxyEnabled {
                await SystemProxyService.setSystemProxy(
                    enabled: true,
                    port: preferences.mixedPort,
                    bypassDomains: preferences.bypassDomains
                )
            }

            startPollingLoop()
            showToast("QuanClash 核心已启动")
        } catch {
            coreStatus = .error
            lastCoreError = error.localizedDescription
            showToast(error.localizedDescription, isError: true)
            client.stop()
        }
    }

    public func stopCore() async {
        tickTask?.cancel()
        tickTask = nil

        if preferences.systemProxyEnabled {
            await SystemProxyService.setSystemProxy(enabled: false, port: preferences.mixedPort, bypassDomains: [])
        }

        if coreStatus == .connected {
            _ = try? await client.invoke(method: .stopLog, timeoutSeconds: 2)
            _ = try? await client.invoke(method: .stopListener, timeoutSeconds: 2)
            _ = try? await client.invoke(method: .shutdown, timeoutSeconds: 3)
        }
        client.stop()
        coreStatus = .disconnected
        runSeconds = 0
        currentSpeed = TrafficPair()
        appFlowCoreActive = false
        showToast("已停止代理核心")
    }

    public func reloadConfig() async {
        guard coreStatus == .connected else { return }
        do {
            try writeActiveRuntimeConfig()
            let setupJSON = try CoreWireFrame.encodeJSONString(
                CoreSetupParams(selectedMap: selectedMap, testURL: preferences.testURL)
            )
            let err = try await client.invokeString(method: .setupConfig, data: setupJSON, timeoutSeconds: 15)
            if !err.isEmpty {
                showToast("重载失败：\(err)", isError: true)
                return
            }
            await applyRuntimeUpdateConfig()
            await refreshProxies()
            await syncAppFlowRules()
            showToast("配置已重载")
        } catch {
            showToast("重载失败：\(error.localizedDescription)", isError: true)
        }
    }

    private func writeActiveRuntimeConfig() throws {
        let baseYAML: String
        if let profile = activeProfile {
            let fileURL = profilesDirectory.appendingPathComponent(profile.fileName)
            baseYAML = (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ConfigYamlAssembler.starterProfileYAML
        } else {
            baseYAML = ConfigYamlAssembler.starterProfileYAML
        }

        let merged = ConfigYamlAssembler.assemble(
            baseYAML: baseYAML,
            preferences: preferences,
            chains: proxyChains
        )
        let runtimeURL = homeDirectory.appendingPathComponent("config.yaml")
        try merged.write(to: runtimeURL, atomically: true, encoding: .utf8)
    }

    private func applyRuntimeUpdateConfig() async {
        guard coreStatus == .connected || coreStatus == .connecting else { return }
        let tun = CoreTunSchema(
            enable: preferences.tunEnabled,
            device: preferences.tunDevice,
            stack: preferences.tunStack.rawValue,
            dnsHijack: ["any:53"],
            autoRoute: true,
            routeAddress: []
        )
        let params = CoreUpdateParams(
            tun: tun,
            allowLan: preferences.allowLan,
            mixedPort: preferences.mixedPort,
            findProcessMode: "always",
            mode: preferences.outboundMode.rawValue,
            logLevel: preferences.logLevel.rawValue,
            ipv6: preferences.ipv6,
            sniffing: preferences.sniffing,
            tcpConcurrent: preferences.tcpConcurrent,
            unifiedDelay: preferences.unifiedDelay
        )
        if let json = try? CoreWireFrame.encodeJSONString(params) {
            _ = try? await client.invokeString(method: .updateConfig, data: json)
        }
    }

    // MARK: - Outbound Mode, TUN & System Proxy

    public func setOutboundMode(_ mode: OutboundMode) async {
        preferences.outboundMode = mode
        persistState()
        await applyRuntimeUpdateConfig()
        showToast("已切换至\(mode.displayName)模式")
    }

    public func setSystemProxyEnabled(_ enabled: Bool) async {
        preferences.systemProxyEnabled = enabled
        persistState()
        await SystemProxyService.setSystemProxy(
            enabled: enabled,
            port: preferences.mixedPort,
            bypassDomains: preferences.bypassDomains
        )
        showToast(enabled ? "系统代理已开启 (127.0.0.1:\(preferences.mixedPort))" : "系统代理已关闭")
    }

    public func setTunEnabled(_ enabled: Bool) async {
        if enabled, let bin = CoreSocketClient.locateCoreBinary(), !CorePrivilegeService.isPrivileged(binaryURL: bin) {
            let granted = await CorePrivilegeService.requestPrivilegeElevation(binaryURL: bin)
            refreshEnvironmentInfo()
            if !granted {
                preferences.tunEnabled = false
                persistState()
                showToast("开启虚拟网卡 (utun) 需要管理员授权", isError: true)
                return
            }
            // Restart core so the newly SUID-root binary runs with utun privileges.
            preferences.tunEnabled = true
            persistState()
            if coreStatus == .connected {
                await stopCore()
                await startCore()
            }
            return
        }
        preferences.tunEnabled = enabled
        persistState()
        await applyRuntimeUpdateConfig()
        showToast(enabled ? "虚拟网卡 (VIF · utun) 已开启" : "虚拟网卡已关闭")
    }

    public func requestCorePrivilege() async {
        guard let bin = CoreSocketClient.locateCoreBinary() else {
            showToast("未找到 QuanClashCore 文件", isError: true)
            return
        }
        let ok = await CorePrivilegeService.requestPrivilegeElevation(binaryURL: bin)
        refreshEnvironmentInfo()
        showToast(ok ? "内核提权成功，支持 utun 虚拟网卡与 AppFlow" : "提权已取消或失败", isError: !ok)
    }

    public func requestMemoryGC() async {
        guard coreStatus == .connected else { return }
        _ = try? await client.invoke(method: .forceGc)
        await refreshMemory()
        showToast("已触发核心内存回收 (GC)")
    }

    public func updatePreferences(_ mutate: (inout AppPreferences) -> Void) async {
        let oldPort = preferences.mixedPort
        mutate(&preferences)
        persistState()
        LaunchAtLoginService.setEnabled(preferences.launchAtLogin)
        await applyRuntimeUpdateConfig()
        if preferences.systemProxyEnabled && oldPort != preferences.mixedPort {
            await SystemProxyService.setSystemProxy(
                enabled: true,
                port: preferences.mixedPort,
                bypassDomains: preferences.bypassDomains
            )
        }
    }

    // MARK: - Proxies, Delay Testing & Node Quality

    public func refreshProxies() async {
        guard coreStatus == .connected else { return }
        do {
            let resp = try await client.invokeDecodable(ProxiesResponse.self, method: .getProxies)
            let rawMap = resp.proxies ?? [:]
            let orderedGroups = resp.all ?? []

            var parsedGroups: [ProxyGroupModel] = []
            var parsedNodes: [String: ProxyNodeModel] = [:]

            for (name, raw) in rawMap {
                let type = raw.type ?? "Unknown"
                let isGroup = (raw.all?.isEmpty == false)
                parsedNodes[name] = ProxyNodeModel(
                    name: name,
                    type: type,
                    udp: raw.udp ?? true,
                    isGroup: isGroup
                )
                if let lastDelay = raw.history?.last?.delay, lastDelay > 0, delays[name] == nil {
                    delays[name] = Int32(lastDelay)
                }
            }

            for gName in orderedGroups {
                guard let raw = rawMap[gName] else { continue }
                parsedGroups.append(
                    ProxyGroupModel(
                        name: gName,
                        type: raw.type ?? "Selector",
                        now: raw.now ?? raw.all?.first ?? "",
                        all: raw.all ?? [],
                        testUrl: raw.testUrl
                    )
                )
            }

            groups = parsedGroups
            nodesByName = parsedNodes
        } catch {
            // Keep existing groups on transient failure.
        }
    }

    public func selectProxy(groupName: String, proxyName: String) async {
        selectedMap[groupName] = proxyName
        if let idx = groups.firstIndex(where: { $0.name == groupName }) {
            groups[idx].now = proxyName
        }
        persistState()

        guard coreStatus == .connected else { return }
        do {
            let json = try CoreWireFrame.encodeJSONString(
                CoreChangeProxyParams(groupName: groupName, proxyName: proxyName)
            )
            let err = try await client.invokeString(method: .changeProxy, data: json)
            if !err.isEmpty {
                showToast("切换节点失败：\(err)", isError: true)
            } else {
                await refreshProxies()
            }
        } catch {
            showToast("切换节点失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func testDelay(nodeName: String, testUrl: String? = nil) async {
        guard coreStatus == .connected else { return }
        testingNodes.insert(nodeName)
        defer { testingNodes.remove(nodeName) }

        let url = (testUrl?.isEmpty == false ? testUrl! : preferences.testURL)
        do {
            let json = try CoreWireFrame.encodeJSONString(
                CoreTestDelayParams(proxyName: nodeName, testUrl: url, timeout: 5000)
            )
            let result = try await client.invokeDecodable(
                CoreDelayResult.self,
                method: .asyncTestDelay,
                data: json,
                timeoutSeconds: 8
            )
            delays[result.name] = result.value
        } catch {
            delays[nodeName] = -1
        }
    }

    public func testGroupDelays(_ group: ProxyGroupModel) async {
        guard coreStatus == .connected, !isBatchTesting else { return }
        isBatchTesting = true
        defer { isBatchTesting = false }

        let targets = group.all.filter { $0 != "DIRECT" && $0 != "REJECT" }
        let url = (group.testUrl?.isEmpty == false ? group.testUrl! : preferences.testURL)

        await withTaskGroup(of: Void.self) { taskGroup in
            let maxConcurrent = 10
            var iterator = targets.makeIterator()
            for _ in 0..<min(maxConcurrent, targets.count) {
                if let next = iterator.next() {
                    taskGroup.addTask { [weak self] in
                        await self?.testDelay(nodeName: next, testUrl: url)
                    }
                }
            }
            while await taskGroup.next() != nil {
                if let next = iterator.next() {
                    taskGroup.addTask { [weak self] in
                        await self?.testDelay(nodeName: next, testUrl: url)
                    }
                }
            }
        }
    }

    public func probeNodeQuality(_ proxyName: String) async {
        inspectingQualityNode = proxyName
        guard coreStatus == .connected else {
            showToast("请先启动代理核心后再检测节点质量", isError: true)
            return
        }
        isProbingQuality = true
        defer { isProbingQuality = false }

        do {
            let payload = try CoreWireFrame.encodeJSONString(
                NodeQualityRequestPayload(proxyName: proxyName, providers: ["cloudflare", "ippure"])
            )
            let result = try await client.invokeDecodable(
                NodeQualityResult.self,
                method: .testNodeQuality,
                data: payload,
                timeoutSeconds: 12
            )
            nodeQualities[proxyName] = result
        } catch {
            showToast("节点质量检测失败：\(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Proxy Chains

    public func saveProxyChain(_ chain: ProxyChainConfig) async {
        if let idx = proxyChains.firstIndex(where: { $0.id == chain.id }) {
            proxyChains[idx] = chain
        } else {
            proxyChains.append(chain)
        }
        persistState()
        await reloadConfig()
    }

    public func deleteProxyChain(id: String) async {
        proxyChains.removeAll { $0.id == id }
        persistState()
        await reloadConfig()
    }

    // MARK: - AppFlow Per-App Routing

    public func addAppFlowRule(_ app: MacAppDescriptor, targetProxy: String) async {
        if let idx = appFlowRules.firstIndex(where: { $0.executablePath == app.executablePath }) {
            appFlowRules[idx].targetProxy = targetProxy
            appFlowRules[idx].enabled = true
        } else {
            appFlowRules.append(
                AppFlowRuleSpec(
                    appName: app.name,
                    bundlePath: app.bundlePath,
                    executablePath: app.executablePath,
                    targetProxy: targetProxy,
                    includeChildren: true,
                    enabled: true
                )
            )
        }
        persistState()
        await syncAppFlowRules()
    }

    public func updateAppFlowRule(_ rule: AppFlowRuleSpec) async {
        if let idx = appFlowRules.firstIndex(where: { $0.sessionId == rule.sessionId }) {
            appFlowRules[idx] = rule
            persistState()
            await syncAppFlowRules()
        }
    }

    public func removeAppFlowRule(sessionId: String) async {
        appFlowRules.removeAll { $0.sessionId == sessionId }
        appFlowStatuses.removeValue(forKey: sessionId)
        persistState()
        await syncAppFlowRules()
    }

    public func stopAllAppFlowRules() async {
        for i in appFlowRules.indices {
            appFlowRules[i].enabled = false
        }
        persistState()
        await syncAppFlowRules()
        showToast("已停用全部应用分流规则")
    }

    public func syncAppFlowRules() async {
        guard coreStatus == .connected else { return }
        do {
            struct Payload: Encodable { let rules: [AppFlowRuleSpec] }
            let raw = try JSONEncoder().encode(Payload(rules: appFlowRules))
            let obj = try JSONSerialization.jsonObject(with: raw)
            let snap = try await client.invokeDecodable(
                AppFlowRulesSnapshot.self,
                method: .setAppFlowRules,
                data: obj
            )
            applyAppFlowSnapshot(snap)
        } catch {
            // Core may be inactive during transition.
        }
    }

    public func refreshAppFlowStatuses() async {
        guard coreStatus == .connected else { return }
        if let snap = try? await client.invokeDecodable(AppFlowRulesSnapshot.self, method: .getAppFlowRules) {
            applyAppFlowSnapshot(snap)
        }
    }

    private func applyAppFlowSnapshot(_ snap: AppFlowRulesSnapshot) {
        appFlowCoreActive = snap.coreActive
        var dict: [String: AppFlowRuleStatus] = [:]
        for item in snap.rules {
            dict[item.sessionId] = item
        }
        appFlowStatuses = dict
    }

    // MARK: - Profiles Management

    public func importProfileFromURL(name: String, urlString: String) async {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            showToast("订阅链接格式无效", isError: true)
            return
        }
        isImportingProfile = true
        defer { isImportingProfile = false }

        do {
            var request = URLRequest(url: url, timeoutInterval: 20)
            request.setValue("clash-verge/v2.0 QuanClash/0.2.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw CoreClientError.coreError("下载失败，HTTP 状态码异常")
            }
            let yaml = String(decoding: data, as: UTF8.self)
            let subInfo = SubscriptionInfo.parseHeader(http.value(forHTTPHeaderField: "subscription-userinfo"))

            let finalName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? (url.host ?? "远程订阅")
                : name.trimmingCharacters(in: .whitespacesAndNewlines)

            let id = UUID().uuidString
            let fileName = "\(id).yaml"
            try yaml.write(
                to: profilesDirectory.appendingPathComponent(fileName),
                atomically: true,
                encoding: .utf8
            )

            let profile = ProfileItem(
                id: id,
                name: finalName,
                url: url.absoluteString,
                fileName: fileName,
                updatedAt: Date(),
                subscriptionInfo: subInfo
            )
            profiles.insert(profile, at: 0)
            activeProfileID = profile.id
            persistState()

            if coreStatus == .connected {
                await reloadConfig()
            }
            showToast("已导入订阅：\(finalName)")
        } catch {
            showToast("导入订阅失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func importProfileFromFile(_ fileURL: URL) async {
        do {
            let yaml = try String(contentsOf: fileURL, encoding: .utf8)
            let id = UUID().uuidString
            let fileName = "\(id).yaml"
            try yaml.write(
                to: profilesDirectory.appendingPathComponent(fileName),
                atomically: true,
                encoding: .utf8
            )
            let title = fileURL.deletingPathExtension().lastPathComponent
            let item = ProfileItem(id: id, name: title, url: nil, fileName: fileName)
            profiles.insert(item, at: 0)
            activeProfileID = item.id
            persistState()
            if coreStatus == .connected {
                await reloadConfig()
            }
            showToast("已导入本地配置：\(title)")
        } catch {
            showToast("读取 YAML 失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func refreshProfile(_ profile: ProfileItem) async {
        guard let urlStr = profile.url, let url = URL(string: urlStr) else { return }
        isImportingProfile = true
        defer { isImportingProfile = false }

        do {
            var request = URLRequest(url: url, timeoutInterval: 20)
            request.setValue("clash-verge/v2.0 QuanClash/0.2.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw CoreClientError.coreError("订阅更新失败")
            }
            let yaml = String(decoding: data, as: UTF8.self)
            try yaml.write(
                to: profilesDirectory.appendingPathComponent(profile.fileName),
                atomically: true,
                encoding: .utf8
            )
            if let idx = profiles.firstIndex(where: { $0.id == profile.id }) {
                profiles[idx].updatedAt = Date()
                if let sub = SubscriptionInfo.parseHeader(http.value(forHTTPHeaderField: "subscription-userinfo")) {
                    profiles[idx].subscriptionInfo = sub
                }
            }
            persistState()
            if activeProfileID == profile.id && coreStatus == .connected {
                await reloadConfig()
            }
            showToast("已更新订阅：\(profile.name)")
        } catch {
            showToast("更新失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func selectProfile(_ profile: ProfileItem) async {
        activeProfileID = profile.id
        persistState()
        if coreStatus == .connected {
            await reloadConfig()
        }
    }

    public func deleteProfile(_ profile: ProfileItem) async {
        let url = profilesDirectory.appendingPathComponent(profile.fileName)
        try? fm.removeItem(at: url)
        profiles.removeAll { $0.id == profile.id }
        if activeProfileID == profile.id {
            activeProfileID = profiles.first?.id
        }
        persistState()
        if coreStatus == .connected {
            await reloadConfig()
        }
    }

    public func readProfileYAML(_ profile: ProfileItem) -> String {
        let url = profilesDirectory.appendingPathComponent(profile.fileName)
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ConfigYamlAssembler.starterProfileYAML
    }

    public func saveProfileYAML(_ profile: ProfileItem, content: String) async -> String? {
        let url = profilesDirectory.appendingPathComponent(profile.fileName)
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            if coreStatus == .connected {
                let err = try await client.invokeString(method: .validateConfig, data: url.path)
                if !err.isEmpty {
                    return err
                }
            }
            if let idx = profiles.firstIndex(where: { $0.id == profile.id }) {
                profiles[idx].updatedAt = Date()
            }
            persistState()
            if activeProfileID == profile.id && coreStatus == .connected {
                await reloadConfig()
            }
            showToast("配置已保存")
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: - Connections, GeoData & Network Detection

    public func refreshConnections() async {
        guard coreStatus == .connected else { return }
        if let snap = try? await client.invokeDecodable(ConnectionsSnapshot.self, method: .getConnections) {
            connections = snap.connections ?? []
        }
    }

    public func closeConnection(_ id: String) async {
        guard coreStatus == .connected else { return }
        _ = try? await client.invoke(method: .closeConnection, data: id)
        connections.removeAll { $0.id == id }
    }

    public func closeAllConnections() async {
        guard coreStatus == .connected else { return }
        _ = try? await client.invoke(method: .closeConnections)
        connections.removeAll()
        showToast("已断开全部活跃连接")
    }

    public func updateGeoData(_ type: String) async {
        guard coreStatus == .connected else {
            showToast("请先启动代理核心", isError: true)
            return
        }
        _ = try? await client.invoke(method: .updateGeoData, data: type)
        showToast("已触发 \(type) 数据库更新")
    }

    public func detectPublicNetwork() async {
        guard !isDetectingNetwork else { return }
        isDetectingNetwork = true
        defer { isDetectingNetwork = false }

        guard let url = URL(string: "https://speed.cloudflare.com/meta") else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                detectedPublicIP = (obj["clientIp"] as? String) ?? "—"
                let country = (obj["country"] as? String) ?? ""
                let colo = (obj["colo"] as? String) ?? ""
                detectedPublicCountry = [country, colo].filter { !$0.isEmpty }.joined(separator: " · ")
            }
        } catch {
            detectedPublicIP = "检测失败"
            detectedPublicCountry = ""
        }
    }

    // MARK: - Background Polling & Push Events

    private func startPollingLoop() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            var tickCount = 0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self, self.coreStatus == .connected else { break }
                tickCount += 1
                self.runSeconds += 1
                await self.pollTraffic()
                if tickCount % 3 == 0 {
                    await self.refreshMemory()
                }
                if tickCount % 2 == 0 && self.selectedDestination == .connections {
                    await self.refreshConnections()
                }
                if tickCount % 2 == 0 && self.selectedDestination == .appFlow {
                    await self.refreshAppFlowStatuses()
                }
            }
        }
    }

    private func pollTraffic() async {
        if let speed = try? await client.invokeDecodable(TrafficPair.self, method: .getTraffic, data: false) {
            currentSpeed = speed
            speedHistory.append(TrafficSample(up: speed.up, down: speed.down))
            if speedHistory.count > 45 {
                speedHistory.removeFirst(speedHistory.count - 45)
            }
        }
        if let total = try? await client.invokeDecodable(TrafficPair.self, method: .getTotalTraffic, data: false) {
            totalTraffic = total
        }
    }

    private func refreshMemory() async {
        if let str = try? await client.invokeString(method: .getMemory), let bytes = UInt64(str) {
            memoryBytes = bytes
        }
    }

    private func handleCoreEvent(_ event: CorePushEvent) {
        switch event {
        case .log(let level, let payload):
            guard !logsPaused else { return }
            logs.insert(LogEntry(level: level, payload: payload), at: 0)
            if logs.count > 500 {
                logs.removeLast(logs.count - 500)
            }
        case .delay(let result):
            delays[result.name] = result.value
        case .request(let tracker):
            requests.insert(tracker, at: 0)
            if requests.count > 300 {
                requests.removeLast(requests.count - 300)
            }
        case .providerLoaded:
            Task { await refreshProxies() }
        case .geoUpdate(let type, let updating, let error):
            if let error, !error.isEmpty {
                showToast("\(type) 更新失败：\(error)", isError: true)
            } else if !updating {
                showToast("\(type) 数据库更新完成")
            }
        case .disconnected(let reason):
            if coreStatus == .connected {
                coreStatus = .disconnected
                tickTask?.cancel()
                showToast("内核连接断开：\(reason)", isError: true)
            }
        }
    }

    // MARK: - Persistence

    private struct PersistedState: Codable {
        var preferences: AppPreferences
        var profiles: [ProfileItem]
        var activeProfileID: String?
        var selectedMap: [String: String]
        var proxyChains: [ProxyChainConfig]
        var appFlowRules: [AppFlowRuleSpec]
    }

    private func loadPersistedState() {
        guard let data = try? Data(contentsOf: stateFileURL),
              let state = try? JSONDecoder().decode(PersistedState.self, from: data) else {
            return
        }
        preferences = state.preferences
        profiles = state.profiles
        activeProfileID = state.activeProfileID
        selectedMap = state.selectedMap
        proxyChains = state.proxyChains
        appFlowRules = state.appFlowRules
    }

    public func persistState() {
        let state = PersistedState(
            preferences: preferences,
            profiles: profiles,
            activeProfileID: activeProfileID,
            selectedMap: selectedMap,
            proxyChains: proxyChains,
            appFlowRules: appFlowRules
        )
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: stateFileURL, options: .atomic)
        }
    }

    private func ensureStarterProfile() {
        guard profiles.isEmpty else { return }
        let id = UUID().uuidString
        let fileName = "\(id).yaml"
        let url = profilesDirectory.appendingPathComponent(fileName)
        try? ConfigYamlAssembler.starterProfileYAML.write(to: url, atomically: true, encoding: .utf8)
        let starter = ProfileItem(id: id, name: "默认本地配置", url: nil, fileName: fileName)
        profiles = [starter]
        activeProfileID = starter.id
        persistState()
    }
}
