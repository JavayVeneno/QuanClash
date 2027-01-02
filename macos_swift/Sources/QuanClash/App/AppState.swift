import AppKit
import Foundation
import Observation
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

@MainActor
@Observable
final class AppState {
    static let appVersion: String = {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.1.2"
    }()

    // MARK: - Navigation & Chrome
    var currentPage: NavPage = .dashboard
    var settingsSubPage: SettingsSubPage = .appearance
    var isSettingsExpanded: Bool = true
    var showCommandPalette: Bool = false
    var isMainWindowVisible: Bool = true
    var isMenuPopoverOpen: Bool = false
    var toastMessage: String? = nil
    var toastIsError: Bool = false

    // MARK: - Theme & General Preferences
    var themeMode: AppThemeMode = .light { didSet { persistPreferences() } }
    var accentPreset: AccentPreset = .indigo {
        didSet {
            persistPreferences()
            if !isLoadingPreferences {
                DynamicBrandIconRenderer.syncDockIcon(accentHex: effectiveAccentHex, immediate: true)
            }
        }
    }
    var customAccentHex: String? = nil {
        didSet {
            persistPreferences()
            if !isLoadingPreferences {
                DynamicBrandIconRenderer.syncDockIcon(accentHex: effectiveAccentHex, immediate: customAccentHex == nil)
            }
        }
    }
    var enableVisionProDepth: Bool = true { didSet { persistPreferences() } }
    var launchAtLogin: Bool = false { didSet { updateLaunchAtLogin(launchAtLogin) } }
    var silentLaunch: Bool = false { didSet { persistPreferences() } }
    var minimizeToMenuBarOnClose: Bool = true { didSet { persistPreferences() } }
    var autoCheckUpdate: Bool = true { didSet { persistPreferences() } }

    var effectiveAccentHex: String {
        if let custom = customAccentHex, let norm = ColorHexCodec.normalizeHex(custom) {
            return norm
        }
        return accentPreset.rawValue
    }

    var effectiveAccentColor: Color {
        Color(hex: effectiveAccentHex)
    }

    var palette: ThemePalette {
        ThemePalette(
            mode: themeMode,
            accent: effectiveAccentColor,
            accentHex: effectiveAccentHex,
            spatialDepth: enableVisionProDepth
        )
    }

    // MARK: - Persistence & Core Engine
    let storage: ProfileStorage
    let ipc = CoreIPCClient()
    var coreEngine: CoreEngineKind = .mihomo
    var customCorePaths: [String: String] = [:]
    var coreConnected: Bool = false
    var coreHasActiveConfig: Bool = false
    var isBootingCore: Bool = false
    var isTogglingTun: Bool = false
    var coreBinaryPath: String? = nil
    var coreVersion: String = "—"
    var coreErrorMessage: String? = nil
    var memoryMB: Double = 0
    var isServiceRunning: Bool = false
    var uptimeSeconds: Int = 0

    var isCoreAuthorizedForVIF: Bool {
        guard let path = coreBinaryPath, !path.isEmpty else { return false }
        return CorePrivilegeManager.isCoreAuthorized(binaryPath: path)
    }

    var isSelectedCoreBinaryInstalled: Bool {
        CoreIPCClient.discoverCoreBinary(
            engine: coreEngine,
            customPath: customCorePaths[coreEngine.rawValue] ?? (coreEngine == .mihomo ? coreBinaryPath : nil),
            preferCustomPath: false
        ) != nil
    }

    // MARK: - Network Controls
    var systemProxyEnabled: Bool = false
    var tunEnabled: Bool = false
    var mixedPort: Int = 7890
    var bypassDomains: [String] = SystemProxyManager.defaultBypassDomains
    var tunStack: TunStackMode = .mixed
    var autoManageDNS: Bool = true
    var dnsSecurityMode: DNSSecurityMode = .proxyOnly
    var outboundMode: OutboundMode = .rule

    // MARK: - Dashboard Real Telemetry
    var intranetIP: String = "—"
    var networkProbeLatencyMs: Int? = nil
    var isProbingNetwork: Bool = false
    var networkProbeFailed: Bool = false
    var isRunningNodeSpeedTest: Bool = false
    var nodeSpeedMeasurement: NodeSpeedMeasurement? = nil
    var nodeSpeedError: String? = nil
    var isCheckingNodeQuality: Bool = false
    var nodeEgressIPs: [String: String] = [:]
    var nodeIsResidential: [String: Bool] = [:]
    var isCheckingAppUpdate: Bool = false
    var appUpdateStatusLabel: String? = nil

    var currentDownloadBps: Double = 0
    var currentUploadBps: Double = 0
    var sessionDownloadBytes: Int64 = 0
    var sessionUploadBytes: Int64 = 0
    var speedSamples: [SpeedSample] = []

    // MARK: - Real Profiles State
    var profiles: [ProfileSubscription] = []
    var activeProfileId: UUID? = nil
    var isLoadingProfiles: Bool = false
    var updatingProfileIds: Set<UUID> = []
    var profileErrorMessage: String? = nil

    // MARK: - Real Proxy Groups & Nodes State (derived from active profile YAML + Core IPC)
    var baseNodes: [ProxyNodeItem] = []
    var proxyGroups: [ProxyGroupItem] = []
    var allNodesByName: [String: ProxyNodeItem] = [:]
    var matchRuleTargetGroupName: String? = nil
    var dialerProxyGroupNames: Set<String> = []
    var selectedGroupName: String = ""
    var proxiesGroupMode: ProxiesGroupMode = .region
    var proxiesLayoutMode: ProxiesLayoutMode = .card
    var proxiesSortType: ProxiesSortType = .none
    var proxiesSortAscending: Bool = true
    var proxiesSearchQuery: String = ""
    var nodeDelays: [String: Int] = [:] // >0: ms, 0: testing, -1: timeout/failed
    var nodeRiskScores: [String: Int] = [:]
    var nodeRiskSampledAt: [String: Date] = [:]
    var recentNodeNames: [String] = []
    var testingGroupName: String? = nil
    var testingPoolDelay: Bool = false
    var isTestingBatchPurity: Bool = false
    var purityCompletedCount: Int = 0
    var purityTotalCount: Int = 0
    private var batchPurityTask: Task<Void, Never>? = nil
    var locateNodeRequestId: UUID = UUID()

    // MARK: - Real Proxy Chains Workbench State
    var allChains: [ProxyChainModel] = []
    var chainDrafts: [UUID: ProxyChainModel] = [:]
    var selectedChainId: UUID? = nil
    var discoveredSubscriptionChains: [DiscoveredSubscriptionChain] = []
    var selectedDiscoveredChainId: String? = nil
    var isApplyingChain: Bool = false

    // MARK: - Smart Routing State (Official GitHub + Community High-Star + Auto-Discovery)
    var activeRoutingPackId: String = followSubscriptionRoutingPackId
    var officialRoutingPacks: [RoutingPack] = []
    var communityRoutingPacks: [RoutingPack] = []
    var customRoutingPacks: [RoutingPack] = []
    var autoDiscoveredRoutingPacks: [RoutingPack] = []
    var routingManifestUrls: [String] = []
    var isSyncingRoutingManifest: Bool = false
    var smartRoutingError: String? = nil

    // MARK: - Local MCP Server State
    var mcpConfig: McpConfig = McpConfig.makeDefault()
    var mcpRunning: Bool = false
    var mcpBoundPort: Int = 0
    var mcpLastError: String? = nil
    var mcpAuditLogs: [McpAuditEntry] = []
    private let mcpServer = QuanClashMcpServer()

    // MARK: - Connections & AppFlow
    var connectionFilter: String = "全部"
    var connectionSearch: String = ""
    var selectedConnectionID: String? = nil
    var connections: [ActiveConnectionItem] = []

    var selectedAppIndex: Int = 0
    var appFlowEntries: [AppFlowEntry] = []

    // MARK: - Cloud Sync & Backup Preferences
    var syncProfiles: Bool = true
    var syncChains: Bool = true
    var syncAppFlow: Bool = true
    var restoreStrategy: BackupRestoreStrategy = .merge { didSet { persistPreferences() } }
    var webDAVURL: String = ""
    var webDAVUsername: String = ""
    var webDAVPassword: String = ""
    var isSyncingWebDAV: Bool = false
    var lastSyncLabel: String = "未配置 WebDAV"

    // MARK: - Private Internals
    private var telemetryTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?
    private var activeConfigApplyTask: Task<Void, Never>?
    private var configApplyGeneration: Int = 0
    private var savedAppFlowRules: [String: SavedAppFlowRule] = [:]
    private var telemetryTick: Int = 0
    private var serviceStartedAt: Date? = nil
    private var isLoadingPreferences: Bool = false
    private let defaults: UserDefaults
    private let telemetryDecoder = JSONDecoder()
    private let telemetryTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    // MARK: - Computed Properties

    var activeProfile: ProfileSubscription? {
        guard let activeProfileId else { return nil }
        return profiles.first(where: { $0.id == activeProfileId })
    }

    var chainsForActiveProfile: [ProxyChainModel] {
        guard let activeProfileId else { return [] }
        return allChains.filter { $0.profileId == activeProfileId }
    }

    var chainsEnabledForActiveProfile: Bool {
        activeProfile?.chainsEnabled ?? true
    }

    var currentGroup: ProxyGroupItem? {
        if let match = proxyGroups.first(where: { $0.name == selectedGroupName }) {
            return match
        }
        return proxyGroups.first
    }

    var primarySelectorGroup: ProxyGroupItem? {
        if outboundMode == .global,
           let global = proxyGroups.first(where: { $0.name == "GLOBAL" }) {
            return global
        }
        if let matchTarget = matchRuleTargetGroupName,
           matchTarget != "GLOBAL",
           matchTarget != chainAggregateGroupName,
           let matchGroup = proxyGroups.first(where: { $0.name == matchTarget && $0.type == .selector }) {
            return matchGroup
        }
        if let preferred = activeProfile?.currentGroupName,
           preferred != chainAggregateGroupName,
           !dialerProxyGroupNames.contains(preferred),
           let g = proxyGroups.first(where: { $0.name == preferred && $0.type == .selector }) {
            return g
        }
        if let sel = proxyGroups.first(where: {
            $0.type == .selector
                && $0.name != "GLOBAL"
                && $0.name != chainAggregateGroupName
                && !dialerProxyGroupNames.contains($0.name)
        }) {
            return sel
        }
        if let sel = proxyGroups.first(where: { $0.type == .selector && $0.name != "GLOBAL" && $0.name != chainAggregateGroupName }) {
            return sel
        }
        return proxyGroups.first(where: { $0.name != chainAggregateGroupName }) ?? proxyGroups.first
    }

    var affectedTargetGroupName: String {
        if let primary = primarySelectorGroup {
            return "\(primary.name) · \(chainAggregateGroupName)"
        }
        return chainAggregateGroupName
    }

    var availableNodeNames: Set<String> {
        var names = Set<String>()
        for node in baseNodes where !ProxyRegionMatcher.isBuiltinPolicy(node.name) && !node.isChain {
            names.insert(node.name)
        }
        return names
    }

    var coveredRegionCount: Int {
        var ids = Set<String>()
        for name in availableNodeNames {
            if let region = ProxyRegionMatcher.match(name: name) {
                ids.insert(region.id)
            }
        }
        return ids.count
    }

    var currentActiveNodeName: String {
        guard let group = primarySelectorGroup else { return "" }
        let selected = selectedNodeName(inGroup: group.name) ?? group.now ?? ""
        return resolveRealNodeName(from: selected)
    }

    var currentActiveChain: ProxyChainModel? {
        guard chainsEnabledForActiveProfile else { return nil }
        let directSelected = primarySelectorGroup.flatMap { selectedNodeName(inGroup: $0.name) ?? $0.now } ?? ""
        let resolved = currentActiveNodeName
        if directSelected == chainAggregateGroupName {
            if let aggNow = selectedNodeName(inGroup: chainAggregateGroupName) {
                return chainsForActiveProfile.first(where: { $0.groupName == aggNow })
            }
        }
        return chainsForActiveProfile.first { ch in
            ch.groupName == directSelected
                || ch.groupName == resolved
                || ch.exitNodes.contains {
                    ch.exitCopyName(for: $0) == resolved || ch.exitDirectCopyName(for: $0) == resolved
                }
        }
    }

    var currentActiveNodeDelayMs: Int? {
        let name = currentActiveNodeName
        guard !name.isEmpty else { return nil }
        if let d = nodeDelays[name], d > 0 { return d }
        if let chain = currentActiveChain {
            return estimatedChainDelayMs(for: chain)
        }
        return nil
    }

    var formattedUptime: String {
        guard isServiceRunning else { return "--:--:--" }
        let h = uptimeSeconds / 3600
        let m = (uptimeSeconds % 3600) / 60
        let s = uptimeSeconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    var menuBarSpeedText: String {
        guard isServiceRunning else { return "待机" }
        return "↑\(ByteFormatter.speed(bytesPerSec: currentUploadBps)) ↓\(ByteFormatter.speed(bytesPerSec: currentDownloadBps))"
    }

    var sessionTotalBytes: Int64 {
        sessionDownloadBytes + sessionUploadBytes
    }

    // MARK: - Init

    init(
        storage: ProfileStorage = .shared,
        startBackgroundTasks: Bool = true,
        userDefaults: UserDefaults = .standard
    ) {
        self.storage = storage
        self.defaults = userDefaults
        loadPreferences()
        loadStoreFromDisk()
        loadSmartRoutingAndMcp()
        intranetIP = NetworkDiagnostics.intranetIPv4() ?? "未连接局域网"
        memoryMB = NetworkDiagnostics.currentProcessMemoryMB()

        if startBackgroundTasks {
            systemProxyEnabled = SystemProxyManager.isSystemProxyEnabled(port: mixedPort)
            loadRealMacAppsAsync()
            bootCoreIfAvailable()
            startTelemetryLoop()
            if mcpConfig.enabled {
                startMcpServerIfEnabled()
            }
            if autoCheckUpdate {
                scheduleSilentUpdateCheck()
            }
        }
    }

    private func scheduleSilentUpdateCheck() {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard let self, self.autoCheckUpdate else { return }
            let activePort: Int? = (self.coreConnected && self.coreHasActiveConfig && self.isServiceRunning) ? self.mixedPort : nil
            let res = await NetworkDiagnostics.checkLatestRelease(proxyPort: activePort)
            if let tag = res.tag, !tag.isEmpty {
                self.appUpdateStatusLabel = "最新 \(tag)"
            }
        }
    }

    func selectPresetAccent(_ preset: AccentPreset) {
        customAccentHex = nil
        accentPreset = preset
    }

    func setCustomAccentHex(_ rawHex: String) {
        guard let norm = ColorHexCodec.normalizeHex(rawHex) else { return }
        customAccentHex = norm
    }

    func resetCustomAccent() {
        customAccentHex = nil
    }

    func coreLogSnapshot() -> String {
        ipc.recentLogsSnapshot()
    }

    func clearCoreLogs() {
        ipc.clearLogBuffer()
        showToast("已清空内核日志")
    }

    // MARK: - Toast Feedback

    func showToast(_ message: String, isError: Bool = false) {
        toastTask?.cancel()
        toastIsError = isError
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            toastMessage = message
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.2)) {
                    self?.toastMessage = nil
                }
            }
        }
    }

    // MARK: - Persistence & Profile Parsing

    func loadStoreFromDisk() {
        let snap = storage.loadSnapshot()
        profiles = snap.profiles
        allChains = snap.chains
        savedAppFlowRules = Dictionary(uniqueKeysWithValues: snap.appFlowRules.map { ($0.bundlePath, $0) })
        if let savedActive = snap.activeProfileId, profiles.contains(where: { $0.id == savedActive }) {
            activeProfileId = savedActive
        } else {
            activeProfileId = profiles.first?.id
        }
        rebuildActiveProfileGraph()
    }

    func saveStoreToDisk() {
        let persistedRules = Array(savedAppFlowRules.values).sorted { $0.bundlePath < $1.bundlePath }
        storage.saveSnapshot(PersistedStoreSnapshot(
            profiles: profiles,
            activeProfileId: activeProfileId,
            chains: allChains,
            appFlowRules: persistedRules
        ))
    }

    /// Re-parses the active profile's real YAML file and injects enabled ProxyChains into
    /// `proxyGroups` & `allNodesByName`, preserving user's `selectedMap`.
    func rebuildActiveProfileGraph(preferSmartRoutingTab: Bool = false) {
        guard let activeIdx = profiles.firstIndex(where: { $0.id == activeProfileId }) else {
            baseNodes = []
            proxyGroups = []
            allNodesByName = [:]
            matchRuleTargetGroupName = nil
            dialerProxyGroupNames = []
            selectedGroupName = ""
            selectedChainId = nil
            return
        }

        let profile = profiles[activeIdx]
        guard let yaml = storage.readYAML(for: profile) else {
            baseNodes = []
            proxyGroups = []
            allNodesByName = [:]
            matchRuleTargetGroupName = nil
            dialerProxyGroupNames = []
            profileErrorMessage = "无法读取配置文件：\(profile.localFileName)"
            return
        }

        profileErrorMessage = nil
        let rawParsed = ClashConfigParser.parse(yaml: yaml)
        let rawTopology = SubscriptionTopologyAnalyzer.analyze(parsed: rawParsed)
        refreshAutoDiscoveredRoutingPacks()

        let activePack = allRoutingPacks.first(where: { $0.id == activeRoutingPackId })
        let routed = SmartRoutingEngine.apply(baseYAML: yaml, pack: activePack)
        let effectiveParsed = (routed.appliedPackId == followSubscriptionRoutingPackId)
            ? rawParsed
            : ClashConfigParser.parse(yaml: routed.yaml)
        let effectiveTopology = SubscriptionTopologyAnalyzer.analyze(parsed: effectiveParsed)
        discoveredSubscriptionChains = rawTopology.chains.map { ch in
            let liveDualExitCount = effectiveParsed.rawRules.reduce(into: 0) { count, rawRule in
                if SubscriptionTopologyAnalyzer.extractRuleTarget(from: rawRule) == ch.entryGroupName {
                    count += 1
                }
            }
            return DiscoveredSubscriptionChain(
                id: ch.id,
                name: ch.name,
                entryGroupName: ch.entryGroupName,
                exitGroupName: ch.exitGroupName,
                entryMemberCount: ch.entryMemberCount,
                exitMemberCount: ch.exitMemberCount,
                dialedExitCount: ch.dialedExitCount,
                exitRequiresDialer: ch.exitRequiresDialer,
                dualExitRuleCount: liveDualExitCount,
                matchTarget: effectiveTopology.matchTarget ?? ch.matchTarget
            )
        }
        if let curDisc = selectedDiscoveredChainId, !discoveredSubscriptionChains.contains(where: { $0.id == curDisc }) {
            selectedDiscoveredChainId = nil
        }

        baseNodes = rawParsed.nodes
        matchRuleTargetGroupName = effectiveParsed.matchRuleTarget
        dialerProxyGroupNames = Set(rawParsed.nodes.compactMap { $0.existingDialer?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty })

        var nodeMap: [String: ProxyNodeItem] = [:]
        for node in rawParsed.nodes {
            nodeMap[node.name] = node
        }
        // Add builtin policies so selector groups referencing DIRECT/REJECT render cleanly
        for builtin in ["DIRECT", "REJECT"] {
            nodeMap[builtin] = ProxyNodeItem(
                name: builtin,
                protocolName: builtin == "DIRECT" ? "Direct" : "Reject",
                server: nil,
                port: nil,
                supportsUdp: true,
                existingDialer: nil,
                regionId: "other",
                regionLabel: "内置策略",
                regionFlag: nil
            )
        }

        var groups: [ProxyGroupItem]
        if !routed.addedGroupNames.isEmpty {
            let addedSet = Set(routed.addedGroupNames)
            let byName = Dictionary(uniqueKeysWithValues: effectiveParsed.groups.map { ($0.name, $0) })
            let smartGroups = routed.addedGroupNames.compactMap { byName[$0] }
            let baseGroups = effectiveParsed.groups.filter { !addedSet.contains($0.name) }
            groups = smartGroups + baseGroups
        } else {
            groups = effectiveParsed.groups
        }
        let profileChains = allChains.filter { $0.profileId == profile.id && $0.enabled }
        let validChains = profile.chainsEnabled
            ? profileChains.filter { !$0.entryNodes.isEmpty && !$0.exitNodes.isEmpty }
            : []

        if !validChains.isEmpty {
            // 1. Register chain exit nodes & chain group entries in nodeMap
            var excludedSelectGroupsByChain: [String: Set<String>] = [:]
            for chain in validChains {
                var upstreamEntryTargets = Set<String>()
                for entryName in chain.entryNodes {
                    var visited = Set<String>([entryName])
                    var cursor = nodeMap[entryName]?.existingDialer
                    while let next = cursor, !next.isEmpty {
                        upstreamEntryTargets.insert(next)
                        guard visited.insert(next).inserted else { break }
                        cursor = nodeMap[next]?.existingDialer
                    }
                }
                if !upstreamEntryTargets.isEmpty {
                    excludedSelectGroupsByChain[chain.groupName] = upstreamEntryTargets
                }

                let chainMetaNode = ProxyNodeItem(
                    name: chain.groupName,
                    protocolName: "ProxyChain · \(chain.entryNodes.count)→\(chain.exitNodes.count)",
                    server: nil,
                    port: nil,
                    supportsUdp: true,
                    existingDialer: chain.entryGroupName,
                    regionId: "chain",
                    regionLabel: "链式代理",
                    regionFlag: nil,
                    isProvider: false,
                    isChain: true
                )
                nodeMap[chain.groupName] = chainMetaNode

                for exitName in chain.exitNodes {
                    let copyName = chain.exitCopyName(for: exitName)
                    let src = nodeMap[exitName]
                    let isDirectChainName = (copyName == chain.groupName)
                    nodeMap[copyName] = ProxyNodeItem(
                        name: copyName,
                        protocolName: isDirectChainName
                            ? "ProxyChain · \(chain.entryNodes.count)→\(chain.exitNodes.count)"
                            : (src?.protocolName ?? "ChainExit"),
                        server: src?.server,
                        port: src?.port,
                        supportsUdp: src?.supportsUdp ?? true,
                        existingDialer: chain.entryGroupName,
                        regionId: "chain",
                        regionLabel: "链式代理",
                        regionFlag: nil,
                        isProvider: false,
                        isChain: true
                    )
                    if chain.failurePolicy == .directFallback,
                       let prevDialer = src?.existingDialer, !prevDialer.isEmpty {
                        let directName = chain.exitDirectCopyName(for: exitName)
                        nodeMap[directName] = ProxyNodeItem(
                            name: directName,
                            protocolName: src?.protocolName ?? "ChainExit",
                            server: src?.server,
                            port: src?.port,
                            supportsUdp: src?.supportsUdp ?? true,
                            existingDialer: nil,
                            regionId: "chain",
                            regionLabel: "链式代理",
                            regionFlag: nil,
                            isProvider: false,
                            isChain: true
                        )
                    }
                }
            }

            // 2. Prepend aggregate `链式代理` group so users can select chains directly from Proxies page
            let chainNames = validChains.map(\.groupName)
            let aggExcludedGroups = excludedSelectGroupsByChain.values.reduce(into: Set<String>()) { $0.formUnion($1) }
            let aggSelected = profile.selectedMap[chainAggregateGroupName] ?? chainNames.first
            let aggGroup = ProxyGroupItem(
                name: chainAggregateGroupName,
                type: .selector,
                memberNames: chainNames,
                now: aggSelected,
                testUrl: "https://www.gstatic.com/generate_204"
            )
            groups.removeAll { $0.name == chainAggregateGroupName }
            groups.append(aggGroup)

            // 3. Append `链式代理` & chains to primary Selector groups (NEVER prepend at index 0
            // so creating a chain never silently hijacks the default selection of AI/Telegram/Apple groups,
            // never inject a chain into a selector group used as an upstream dialer of its entry,
            // and never inject chains into dialer-only relay groups like `前置-机场` that are not MATCH).
            let dialerOnlyGroups = dialerProxyGroupNames.filter { $0 != matchRuleTargetGroupName }
            for idx in groups.indices {
                if groups[idx].type == .selector && groups[idx].name != chainAggregateGroupName {
                    let gName = groups[idx].name
                    if dialerOnlyGroups.contains(gName) {
                        continue
                    }
                    for chName in chainNames {
                        if !(excludedSelectGroupsByChain[chName]?.contains(gName) ?? false),
                           !groups[idx].memberNames.contains(chName) {
                            groups[idx].memberNames.append(chName)
                        }
                    }
                    if !aggExcludedGroups.contains(gName),
                       !groups[idx].memberNames.contains(chainAggregateGroupName) {
                        groups[idx].memberNames.append(chainAggregateGroupName)
                    }
                }
            }
        }

        // Also register proxy groups as selectable targets inside parent selector groups
        for g in groups where nodeMap[g.name] == nil {
            let isChainAgg = (g.name == chainAggregateGroupName)
            nodeMap[g.name] = ProxyNodeItem(
                name: g.name,
                protocolName: g.type.rawValue,
                server: nil,
                port: nil,
                supportsUdp: true,
                existingDialer: nil,
                regionId: isChainAgg ? "chain" : "other",
                regionLabel: isChainAgg ? "链式代理" : "策略组",
                regionFlag: nil,
                isChain: isChainAgg
            )
        }

        // Restore persisted selection per group (and prune stale selections removed from group members)
        for idx in groups.indices {
            let gName = groups[idx].name
            if let saved = profiles[activeIdx].selectedMap[gName] {
                if groups[idx].memberNames.contains(saved) {
                    groups[idx].now = saved
                } else {
                    profiles[activeIdx].selectedMap.removeValue(forKey: gName)
                    groups[idx].now = groups[idx].memberNames.first
                }
            } else if groups[idx].now == nil {
                groups[idx].now = groups[idx].memberNames.first
            }
        }

        allNodesByName = nodeMap
        proxyGroups = groups

        // Seed recentNodeNames from currently selected node on first run so `最近使用` is populated
        if recentNodeNames.isEmpty {
            let active = currentActiveNodeName
            if !active.isEmpty && !ProxyRegionMatcher.isBuiltinPolicy(active) {
                recentNodeNames = [active]
            }
        }

        // Update profile's real node/group counts
        profiles[activeIdx].nodeCount = rawParsed.nodes.count
        profiles[activeIdx].groupCount = groups.count

        if preferSmartRoutingTab, let firstSmart = routed.addedGroupNames.first,
           groups.contains(where: { $0.name == firstSmart }) {
            selectedGroupName = firstSmart
            profiles[activeIdx].currentGroupName = firstSmart
        } else if let savedGroup = profile.currentGroupName, groups.contains(where: { $0.name == savedGroup }) {
            selectedGroupName = savedGroup
        } else if !groups.contains(where: { $0.name == selectedGroupName }) {
            selectedGroupName = groups.first?.name ?? ""
        }

        // Reconcile selectedChainId
        let profileChainList = chainsForActiveProfile
        if let curChain = selectedChainId, profileChainList.contains(where: { $0.id == curChain }) {
            // keep selection
        } else {
            selectedChainId = profileChainList.first?.id
        }

        // Write merged config.yaml for Core (Smart Routing already applied once; never double-apply!)
        let mergedYAML = ProxyChainYAMLGenerator.prepareRuntimeYAML(
            baseYAML: routed.yaml,
            chains: validChains,
            mixedPort: mixedPort,
            outboundMode: outboundMode,
            enableDefaultDNS: true,
            dnsSecurityMode: dnsSecurityMode
        )
        storage.writeActiveCoreConfig(mergedYAML)
        saveStoreToDisk()

        if coreConnected {
            let selectedSnapshot = profiles[activeIdx].selectedMap
            activeConfigApplyTask?.cancel()
            configApplyGeneration += 1
            let generation = configApplyGeneration
            activeConfigApplyTask = Task {
                await applyActiveProfileToCore(selectedMap: selectedSnapshot, generation: generation)
            }
        }
    }

    private func buildMergedYAML(baseYAML: String, chains: [ProxyChainModel]) -> String {
        let activePack = allRoutingPacks.first(where: { $0.id == activeRoutingPackId })
        let routed = SmartRoutingEngine.apply(baseYAML: baseYAML, pack: activePack)
        return ProxyChainYAMLGenerator.prepareRuntimeYAML(
            baseYAML: routed.yaml,
            chains: chains,
            mixedPort: mixedPort,
            outboundMode: outboundMode,
            enableDefaultDNS: true,
            dnsSecurityMode: dnsSecurityMode
        )
    }

    // MARK: - Profile Operations (All Real Actions)

    @discardableResult
    func addSubscriptionProfile(label: String, url: String, autoUpdate: Bool, autoUpdateHours: Int) async -> Bool {
        let trimmedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else {
            showToast("请输入订阅链接", isError: true)
            return false
        }

        isLoadingProfiles = true
        profileErrorMessage = nil
        defer { isLoadingProfiles = false }

        do {
            let fetched = try await NetworkDiagnostics.fetchSubscription(urlString: trimmedURL)
            let parsed = ClashConfigParser.parse(yaml: fetched.yaml)
            let id = UUID()
            let finalLabel = label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? (fetched.suggestedName ?? "新订阅")
                : label.trimmingCharacters(in: .whitespacesAndNewlines)

            let profile = ProfileSubscription(
                id: id,
                label: finalLabel,
                sourceType: .url,
                url: trimmedURL,
                localFileName: "\(id.uuidString).yaml",
                originalFilePath: nil,
                autoUpdate: autoUpdate,
                autoUpdateHours: autoUpdateHours,
                lastUpdateDate: Date(),
                subscriptionInfo: fetched.userInfo,
                nodeCount: parsed.nodes.count,
                groupCount: parsed.groups.count,
                chainsEnabled: true,
                currentGroupName: parsed.groups.first?.name,
                selectedMap: [:]
            )
            try storage.saveYAML(fetched.yaml, for: profile)
            profiles.append(profile)
            if activeProfileId == nil {
                activeProfileId = profile.id
            }
            saveStoreToDisk()
            rebuildActiveProfileGraph()
            showToast("已添加订阅「\(profile.displayName)」（\(parsed.nodes.count) 个节点）")
            return true
        } catch {
            profileErrorMessage = error.localizedDescription
            showToast("添加订阅失败：\(error.localizedDescription)", isError: true)
            return false
        }
    }

    @discardableResult
    func importLocalYAMLFile(from fileURL: URL, customLabel: String? = nil) -> Bool {
        do {
            let rawContent = try String(contentsOf: fileURL, encoding: .utf8)
            guard let content = ClashConfigParser.normalizeSubscriptionPayload(rawContent) else {
                showToast("文件未包含有效的 Clash / Mihomo 配置或节点列表", isError: true)
                return false
            }
            let parsed = ClashConfigParser.parse(yaml: content)

            let id = UUID()
            let name = (customLabel?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
                ? customLabel!.trimmingCharacters(in: .whitespacesAndNewlines)
                : fileURL.deletingPathExtension().lastPathComponent

            let profile = ProfileSubscription(
                id: id,
                label: name,
                sourceType: .file,
                url: "",
                localFileName: "\(id.uuidString).yaml",
                originalFilePath: fileURL.path,
                autoUpdate: false,
                autoUpdateHours: 24,
                lastUpdateDate: Date(),
                subscriptionInfo: nil,
                nodeCount: parsed.nodes.count,
                groupCount: parsed.groups.count,
                chainsEnabled: true,
                currentGroupName: parsed.groups.first?.name,
                selectedMap: [:]
            )
            try storage.saveYAML(content, for: profile)
            profiles.append(profile)
            if activeProfileId == nil {
                activeProfileId = profile.id
            }
            saveStoreToDisk()
            rebuildActiveProfileGraph()
            showToast("已导入本地配置「\(profile.displayName)」（\(parsed.nodes.count) 个节点）")
            return true
        } catch {
            showToast("读取本地 YAML 失败：\(error.localizedDescription)", isError: true)
            return false
        }
    }

    func importLocalYAMLPanel() -> UUID? {
        let panel = NSOpenPanel()
        panel.title = "导入本地 Clash / Mihomo YAML 配置"
        panel.allowedContentTypes = [.yaml, .plainText]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            if importLocalYAMLFile(from: url) {
                return profiles.last?.id
            }
        }
        return nil
    }

    func replaceLocalYAMLPanel(for profileId: UUID) {
        guard let idx = profiles.firstIndex(where: { $0.id == profileId }) else { return }
        let panel = NSOpenPanel()
        panel.title = "替换「\(profiles[idx].displayName)」的 YAML 文件"
        panel.allowedContentTypes = [.yaml, .plainText]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let rawContent = try String(contentsOf: url, encoding: .utf8)
                guard let content = ClashConfigParser.normalizeSubscriptionPayload(rawContent) else {
                    showToast("目标文件未包含有效的代理配置", isError: true)
                    return
                }
                let parsed = ClashConfigParser.parse(yaml: content)
                try storage.saveYAML(content, for: profiles[idx])
                profiles[idx].originalFilePath = url.path
                profiles[idx].lastUpdateDate = Date()
                profiles[idx].nodeCount = parsed.nodes.count
                profiles[idx].groupCount = parsed.groups.count
                saveStoreToDisk()
                if activeProfileId == profileId {
                    rebuildActiveProfileGraph()
                }
                showToast("已替换配置文件（\(parsed.nodes.count) 个节点）")
            } catch {
                showToast("替换失败：\(error.localizedDescription)", isError: true)
            }
        }
    }

    @discardableResult
    func updateRemoteProfile(_ id: UUID) async -> Bool {
        guard let idx = profiles.firstIndex(where: { $0.id == id }) else { return false }
        let profile = profiles[idx]
        guard profile.sourceType == .url else {
            showToast("本地配置文件请使用「替换文件」更新")
            return false
        }
        updatingProfileIds.insert(id)
        defer { updatingProfileIds.remove(id) }

        do {
            let fetched = try await NetworkDiagnostics.fetchSubscription(urlString: profile.url)
            let parsed = ClashConfigParser.parse(yaml: fetched.yaml)
            try storage.saveYAML(fetched.yaml, for: profile)
            if let curIdx = profiles.firstIndex(where: { $0.id == id }) {
                profiles[curIdx].lastUpdateDate = Date()
                if let info = fetched.userInfo {
                    profiles[curIdx].subscriptionInfo = info
                }
                profiles[curIdx].nodeCount = parsed.nodes.count
                profiles[curIdx].groupCount = parsed.groups.count
            }
            saveStoreToDisk()
            if activeProfileId == id {
                rebuildActiveProfileGraph()
            }
            showToast("已刷新「\(profile.displayName)」（\(parsed.nodes.count) 个节点）")
            return true
        } catch {
            showToast("刷新失败：\(error.localizedDescription)", isError: true)
            return false
        }
    }

    func refreshAllRemoteProfiles() async {
        let remotes = profiles.filter { $0.sourceType == .url }
        guard !remotes.isEmpty else {
            showToast("当前没有可刷新的远程订阅")
            return
        }
        var okCount = 0
        for p in remotes {
            if await updateRemoteProfile(p.id) { okCount += 1 }
        }
        showToast("已刷新 \(okCount) / \(remotes.count) 份远程订阅", isError: okCount == 0)
    }

    func activateProfile(_ id: UUID) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        activeProfileId = id
        nodeDelays.removeAll()
        nodeSpeedMeasurement = nil
        rebuildActiveProfileGraph()
        if let name = activeProfile?.displayName {
            showToast("已启用配置「\(name)」")
        }
    }

    @discardableResult
    func updateProfileMetadata(
        id: UUID,
        label: String,
        url: String,
        autoUpdate: Bool,
        autoUpdateHours: Int
    ) async -> Bool {
        guard let idx = profiles.firstIndex(where: { $0.id == id }) else { return false }
        let oldURL = profiles[idx].url
        let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedLabel.isEmpty else {
            showToast("配置名称不能为空", isError: true)
            return false
        }

        profiles[idx].label = trimmedLabel
        profiles[idx].autoUpdate = autoUpdate
        profiles[idx].autoUpdateHours = autoUpdateHours
        if profiles[idx].sourceType == .url {
            profiles[idx].url = trimmedURL
        }
        saveStoreToDisk()

        if profiles[idx].sourceType == .url && trimmedURL != oldURL && !trimmedURL.isEmpty {
            return await updateRemoteProfile(id)
        }
        showToast("已保存配置「\(trimmedLabel)」的修改")
        return true
    }

    func readProfileYAML(_ profile: ProfileSubscription) -> String {
        storage.readYAML(for: profile) ?? "# 未找到本地配置文件：\(profile.localFileName)"
    }

    @discardableResult
    func saveEditedProfileYAML(_ profile: ProfileSubscription, content: String) -> Bool {
        let parsed = ClashConfigParser.parse(yaml: content)
        guard !parsed.nodes.isEmpty || !parsed.groups.isEmpty else {
            showToast("保存失败：YAML 未包含有效的代理节点或代理组", isError: true)
            return false
        }
        do {
            try storage.saveYAML(content, for: profile)
            if let idx = profiles.firstIndex(where: { $0.id == profile.id }) {
                profiles[idx].lastUpdateDate = Date()
                profiles[idx].nodeCount = parsed.nodes.count
                profiles[idx].groupCount = parsed.groups.count
            }
            saveStoreToDisk()
            if activeProfileId == profile.id {
                rebuildActiveProfileGraph()
            }
            showToast("已保存 YAML 并重新加载（\(parsed.nodes.count) 个节点）")
            return true
        } catch {
            showToast("写入文件失败：\(error.localizedDescription)", isError: true)
            return false
        }
    }

    func deleteProfile(_ id: UUID) {
        guard let idx = profiles.firstIndex(where: { $0.id == id }) else { return }
        let removed = profiles.remove(at: idx)
        storage.deleteYAML(for: removed)
        allChains.removeAll { $0.profileId == id }
        chainDrafts = chainDrafts.filter { $0.value.profileId != id }
        if activeProfileId == id {
            activeProfileId = profiles.first?.id
        }
        saveStoreToDisk()
        rebuildActiveProfileGraph()
        showToast("已删除配置「\(removed.displayName)」")
    }

    // MARK: - Proxies Operations (Group-Centric)

    func selectGroup(_ groupName: String) {
        selectedGroupName = groupName
        if let idx = profiles.firstIndex(where: { $0.id == activeProfileId }) {
            profiles[idx].currentGroupName = groupName
            saveStoreToDisk()
        }
    }

    func selectedNodeName(inGroup groupName: String) -> String? {
        if let saved = activeProfile?.selectedMap[groupName], !saved.isEmpty {
            return saved
        }
        return proxyGroups.first(where: { $0.name == groupName })?.now
    }

    func resolveRealNodeName(from name: String, depth: Int = 0) -> String {
        guard depth < 6 else { return name }
        if let group = proxyGroups.first(where: { $0.name == name }) {
            let next = selectedNodeName(inGroup: group.name) ?? group.now ?? ""
            if next.isEmpty || next == name { return name }
            return resolveRealNodeName(from: next, depth: depth + 1)
        }
        return name
    }

    func selectProxy(groupName: String, nodeName: String) {
        guard let gIdx = proxyGroups.firstIndex(where: { $0.name == groupName }) else { return }
        let group = proxyGroups[gIdx]
        if group.type != .selector && !group.type.isComputedSelected {
            showToast("当前策略组「\(groupName)」不支持手动指定节点", isError: true)
            return
        }

        proxyGroups[gIdx].now = nodeName
        recordRecentNode(nodeName)
        if let pIdx = profiles.firstIndex(where: { $0.id == activeProfileId }) {
            profiles[pIdx].selectedMap[groupName] = nodeName
            saveStoreToDisk()
        }

        if coreConnected {
            let syncGlobalTarget: String? = {
                if groupName == primarySelectorGroup?.name {
                    return groupName
                }
                if outboundMode == .global && groupName != "GLOBAL" && !dialerProxyGroupNames.contains(groupName) {
                    return nodeName
                }
                return nil
            }()
            let pendingApply = activeConfigApplyTask
            let selectedSnapshot = activeProfile?.selectedMap ?? [:]
            Task {
                await pendingApply?.value
                if !coreHasActiveConfig {
                    await applyActiveProfileToCore(selectedMap: selectedSnapshot)
                    guard coreHasActiveConfig else {
                        return
                    }
                }
                do {
                    let raw = try await ipc.invokeJSONString(
                        method: .changeProxy,
                        encodable: CoreChangeProxyParams(groupName: groupName, proxyName: nodeName)
                    )
                    if let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
                       let errMsg = outer["data"] as? String, !errMsg.isEmpty {
                        showToast("内核切换节点失败：\(errMsg)", isError: true)
                        return
                    }
                    if let globalTarget = syncGlobalTarget {
                        _ = try? await ipc.invokeJSONString(
                            method: .changeProxy,
                            encodable: CoreChangeProxyParams(groupName: "GLOBAL", proxyName: globalTarget)
                        )
                    }
                    // Close stale keep-alive connections so browser/app egress switches to the new node immediately.
                    _ = try? await ipc.invoke(method: .closeConnections)
                } catch {
                    showToast("内核切换节点异常：\(error.localizedDescription)", isError: true)
                }
            }
        }
        showToast("\(groupName) → \(nodeName)")
    }

    func recordRecentNode(_ nodeName: String) {
        let trimmed = nodeName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !ProxyRegionMatcher.isBuiltinPolicy(trimmed),
              !ProxyRegionMatcher.isProviderInfoNode(trimmed),
              trimmed != chainAggregateGroupName,
              !proxyGroups.contains(where: { $0.name == trimmed }) else {
            return
        }
        recentNodeNames.removeAll { $0 == trimmed }
        recentNodeNames.insert(trimmed, at: 0)
        if recentNodeNames.count > 8 {
            recentNodeNames = Array(recentNodeNames.prefix(8))
        }
        persistPreferences()
    }

    func triggerLocateSelectedNode() {
        locateNodeRequestId = UUID()
    }

    // MARK: - Node Share / Copy / Paste

    func resolveProxyConfigEntry(forNodeName rawName: String) -> ProxyConfigEntry? {
        let resolvedName = resolveRealNodeName(from: rawName)
        guard !resolvedName.isEmpty, !ProxyShareCodec.isBuiltinPolicy(resolvedName) else {
            return nil
        }

        var candidateYAMLs: [String] = []
        if let profile = activeProfile, let profileYAML = storage.readYAML(for: profile) {
            candidateYAMLs.append(profileYAML)
            // Also include any local proxy-providers files referenced by the active profile.
            for rawPath in ProxyShareCodec.parseProviderPaths(from: profileYAML) {
                let expanded = NSString(string: rawPath).expandingTildeInPath
                let url: URL
                if expanded.hasPrefix("/") {
                    url = URL(fileURLWithPath: expanded)
                } else {
                    url = storage.baseDirectory.appendingPathComponent(expanded)
                }
                if let content = try? String(contentsOf: url, encoding: .utf8) {
                    candidateYAMLs.append(content)
                }
            }
        }

        let runtimeConfigURL = storage.baseDirectory.appendingPathComponent("config.yaml")
        if let runtimeYAML = try? String(contentsOf: runtimeConfigURL, encoding: .utf8) {
            candidateYAMLs.append(runtimeYAML)
        }

        for yaml in candidateYAMLs {
            let entries = ProxyShareCodec.parseFullProxies(from: yaml)
            if let hit = entries.first(where: { $0.name == resolvedName }) {
                return hit
            }
        }
        return nil
    }

    func copyNodeShareLink(_ nodeName: String) {
        guard let entry = resolveProxyConfigEntry(forNodeName: nodeName) else {
            showToast("无法获取该节点的详细配置", isError: true)
            return
        }
        guard let uri = entry.shareURI else {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(entry.formattedYAML, forType: .string)
            showToast("该协议暂不支持标准分享链接，已复制 YAML 配置")
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(uri, forType: .string)
        showToast("已复制节点分享链接")
    }

    func copyNodeYAML(_ nodeName: String) {
        guard let entry = resolveProxyConfigEntry(forNodeName: nodeName) else {
            showToast("无法获取该节点的详细配置", isError: true)
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(entry.formattedYAML, forType: .string)
        showToast("已复制节点 YAML 配置")
    }

    func copyNodeName(_ nodeName: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(nodeName, forType: .string)
        showToast("已复制节点名称")
    }

    @discardableResult
    func pasteNodesFromClipboard(intoGroup groupName: String? = nil) -> Int {
        guard let clipText = NSPasteboard.general.string(forType: .string) else {
            showToast("剪贴板为空", isError: true)
            return 0
        }
        return pasteNodes(from: clipText, intoGroup: groupName)
    }

    @discardableResult
    func pasteNodes(from rawText: String, intoGroup groupName: String? = nil) -> Int {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showToast("剪贴板为空", isError: true)
            return 0
        }
        guard let profile = activeProfile else {
            showToast("当前没有已启用的配置文件，请先添加配置", isError: true)
            return 0
        }
        let parsed = ProxyShareCodec.parseClipboardNodes(trimmed)
        guard !parsed.isEmpty else {
            showToast("剪贴板未识别到有效的节点链接或 Clash YAML 配置", isError: true)
            return 0
        }
        let baseYAML = storage.readYAML(for: profile) ?? ""
        let targetGroup = groupName ?? (selectedGroupName.isEmpty ? nil : selectedGroupName)
        let result = ProxyShareCodec.insertNodes(parsed, intoYAML: baseYAML, targetGroupName: targetGroup)
        guard !result.insertedNames.isEmpty else {
            showToast("未能导入任何节点", isError: true)
            return 0
        }
        let ok = saveEditedProfileYAML(profile, content: result.yaml)
        guard ok else { return 0 }
        let preview = result.insertedNames.prefix(2).joined(separator: "、")
        let suffix = result.insertedNames.count > 2 ? " 等 \(result.insertedNames.count) 个节点" : ""
        showToast("已导入节点：\(preview)\(suffix)")
        return result.insertedNames.count
    }

    func delayTestSingleNode(_ nodeName: String) {
        Task {
            await measureNodeDelay(nodeName)
        }
    }

    static let nodeQualityFreshnessSeconds: TimeInterval = 600

    func toggleProxiesViewMode() {
        proxiesGroupMode = proxiesGroupMode == .region ? .all : .region
    }

    func toggleProxiesLayoutMode() {
        proxiesLayoutMode = proxiesLayoutMode == .card ? .list : .card
    }

    func handleProxiesSortLeftClick() {
        if proxiesSortType == .none {
            proxiesSortType = .delay
            proxiesSortAscending = true
        } else {
            proxiesSortAscending.toggle()
        }
    }

    func selectProxiesSortType(_ type: ProxiesSortType) {
        proxiesSortType = type
    }

    func toggleProxiesSortDirection() {
        if proxiesSortType == .none {
            proxiesSortType = .delay
        }
        proxiesSortAscending.toggle()
    }

    func freshRiskScore(for name: String, now: Date = Date()) -> Int? {
        guard let score = nodeRiskScores[name] else { return nil }
        if let sampled = nodeRiskSampledAt[name],
           now.timeIntervalSince(sampled) > Self.nodeQualityFreshnessSeconds {
            return nil
        }
        return score
    }

    nonisolated static func resolveBatchPurityTargets(
        memberNames: [String],
        groupNames: Set<String>,
        existingScores: [String: Int],
        existingSampledAt: [String: Date],
        now: Date = Date(),
        freshness: TimeInterval = nodeQualityFreshnessSeconds
    ) -> [String] {
        var seen = Set<String>()
        var candidates: [String] = []
        for name in memberNames {
            guard !name.isEmpty,
                  seen.insert(name).inserted,
                  !ProxyRegionMatcher.isBuiltinPolicy(name),
                  !groupNames.contains(name),
                  !ProxyRegionMatcher.isProviderInfoNode(name) else {
                continue
            }
            candidates.append(name)
        }
        let pending = candidates.filter { name in
            guard existingScores[name] != nil else { return true }
            if let sampled = existingSampledAt[name] {
                return now.timeIntervalSince(sampled) > freshness
            }
            return false
        }
        return pending.isEmpty ? candidates : pending
    }

    func sortedNodes(_ nodes: [ProxyNodeItem], now: Date = Date()) -> [ProxyNodeItem] {
        Self.sortNodes(
            nodes,
            sortType: proxiesSortType,
            ascending: proxiesSortAscending,
            delays: nodeDelays,
            chainDelays: Dictionary(
                chainsForActiveProfile.compactMap { ch in
                    estimatedChainDelayMs(for: ch).map { (ch.groupName, $0) }
                },
                uniquingKeysWith: { first, _ in first }
            ),
            riskScores: nodeRiskScores,
            riskSampledAt: nodeRiskSampledAt,
            now: now
        )
    }

    nonisolated static func sortNodes(
        _ nodes: [ProxyNodeItem],
        sortType: ProxiesSortType,
        ascending: Bool,
        delays: [String: Int],
        chainDelays: [String: Int] = [:],
        riskScores: [String: Int],
        riskSampledAt: [String: Date] = [:],
        now: Date = Date(),
        freshness: TimeInterval = nodeQualityFreshnessSeconds
    ) -> [ProxyNodeItem] {
        guard sortType != .none else { return nodes }
        let indexed = Array(nodes.enumerated())

        func resolvedDelay(_ node: ProxyNodeItem) -> Int? {
            if let d = delays[node.name] { return d }
            if node.isChain { return chainDelays[node.name] }
            return nil
        }

        func delayPriority(_ delay: Int?) -> Int {
            guard let delay else { return 1 }
            if delay > 0 { return 0 }
            if delay == 0 { return 1 }
            return 2
        }

        func resolvedRisk(_ name: String) -> Int? {
            guard let score = riskScores[name] else { return nil }
            if let sampled = riskSampledAt[name],
               now.timeIntervalSince(sampled) > freshness {
                return nil
            }
            return score
        }

        return indexed.sorted { lhs, rhs in
            switch sortType {
            case .none:
                return lhs.offset < rhs.offset
            case .delay:
                let ld = resolvedDelay(lhs.element)
                let rd = resolvedDelay(rhs.element)
                let lp = delayPriority(ld)
                let rp = delayPriority(rd)
                if lp != rp { return lp < rp }
                if lp == 0, let lv = ld, let rv = rd, lv != rv {
                    return ascending ? lv < rv : lv > rv
                }
                return lhs.offset < rhs.offset
            case .name:
                let cmp = lhs.element.name.localizedStandardCompare(rhs.element.name)
                if cmp != .orderedSame {
                    return ascending ? cmp == .orderedAscending : cmp == .orderedDescending
                }
                return lhs.offset < rhs.offset
            case .purity:
                let lr = resolvedRisk(lhs.element.name)
                let rr = resolvedRisk(rhs.element.name)
                if lr != nil && rr == nil { return true }
                if lr == nil && rr != nil { return false }
                if let lv = lr, let rv = rr, lv != rv {
                    return ascending ? lv < rv : lv > rv
                }
                return lhs.offset < rhs.offset
            }
        }.map(\.element)
    }

    private nonisolated static func fetchPurityOnly(
        ipc: CoreIPCClient,
        proxyName: String
    ) async throws -> CoreNodeQualityResult? {
        let req = CoreNodeQualityRequest(proxyName: proxyName, providers: ["ippure"])
        let raw = try await ipc.invokeJSONString(
            method: .testNodeQuality,
            encodable: req,
            timeoutSeconds: 12.0
        )
        guard let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              let dataObj = outer["data"],
              JSONSerialization.isValidJSONObject(dataObj),
              let dataBytes = try? JSONSerialization.data(withJSONObject: dataObj),
              let result = try? JSONDecoder().decode(CoreNodeQualityResult.self, from: dataBytes) else {
            return nil
        }
        return result
    }

    /// Runs purity-only IPPure checks (`providers: ["ippure"]`, no Cloudflare or custom API)
    /// across the current group with concurrency capped at 2 to match `nodeQualitySlots`.
    func batchPurityTestCurrentGroup() {
        if isTestingBatchPurity {
            batchPurityTask?.cancel()
            batchPurityTask = nil
            return
        }
        guard coreConnected, coreHasActiveConfig else {
            showToast("请先启动内核并加载配置后再检测纯净度", isError: true)
            return
        }
        guard let group = currentGroup else {
            showToast("当前无可用代理组", isError: true)
            return
        }
        let groupNames = Set(proxyGroups.map(\.name))
        let targets = Self.resolveBatchPurityTargets(
            memberNames: group.memberNames,
            groupNames: groupNames,
            existingScores: nodeRiskScores,
            existingSampledAt: nodeRiskSampledAt
        )
        guard !targets.isEmpty else {
            showToast("当前分组没有可检测的节点", isError: true)
            return
        }
        isTestingBatchPurity = true
        purityCompletedCount = 0
        purityTotalCount = targets.count

        batchPurityTask = Task { [weak self] in
            guard let self else { return }
            var completed = 0
            var succeeded = 0
            let ipcClient = self.ipc

            await withTaskGroup(of: (String, CoreNodeQualityResult?).self) { taskGroup in
                var nextIndex = 0
                let workerCount = min(2, targets.count)

                func enqueueNext() {
                    guard !Task.isCancelled, nextIndex < targets.count else { return }
                    let target = targets[nextIndex]
                    nextIndex += 1
                    taskGroup.addTask {
                        do {
                            var result = try await Self.fetchPurityOnly(ipc: ipcClient, proxyName: target)
                            if result?.quality?.reason == "busy", !Task.isCancelled {
                                try? await Task.sleep(nanoseconds: 600_000_000)
                                if !Task.isCancelled {
                                    result = try await Self.fetchPurityOnly(ipc: ipcClient, proxyName: target)
                                }
                            }
                            return (target, result)
                        } catch {
                            return (target, nil)
                        }
                    }
                }

                for _ in 0..<workerCount {
                    enqueueNext()
                }

                for await (name, result) in taskGroup {
                    completed += 1
                    self.purityCompletedCount = completed
                    if let result,
                       result.quality?.status == "ok",
                       let score = result.quality?.riskScore {
                        succeeded += 1
                        self.nodeRiskScores[name] = score
                        self.nodeRiskSampledAt[name] = Date()
                        if let ip = result.quality?.egressIp, !ip.isEmpty {
                            self.nodeEgressIPs[name] = ip
                        }
                        if let res = result.quality?.isResidential {
                            self.nodeIsResidential[name] = res
                        }
                    }
                    enqueueNext()
                }
            }

            let wasCancelled = Task.isCancelled
            self.isTestingBatchPurity = false
            self.batchPurityTask = nil
            if wasCancelled {
                self.showToast("已取消纯净测试（已评分 \(succeeded)/\(completed)）")
            } else {
                self.showToast("纯净测试完成：\(succeeded)/\(targets.count) 个节点获得评分")
            }
        }
    }

    func delayTestCurrentGroup() {
        guard let group = currentGroup else {
            showToast("当前无可用代理组", isError: true)
            return
        }
        guard testingGroupName == nil else { return }
        testingGroupName = group.name
        let targets = group.memberNames.filter { !ProxyRegionMatcher.isBuiltinPolicy($0) }

        Task {
            defer { testingGroupName = nil }
            let okCount = await measureBatchDelays(targets)
            showToast("「\(group.name)」测速完成：\(okCount) / \(targets.count) 个节点可达")
        }
    }

    func delayTestPoolNodes(_ names: [String]) {
        guard !testingPoolDelay else { return }
        guard !names.isEmpty else {
            showToast("当前节点池为空", isError: true)
            return
        }
        testingPoolDelay = true
        Task {
            defer { testingPoolDelay = false }
            let okCount = await measureBatchDelays(names)
            showToast("节点池测速完成：\(okCount) / \(names.count) 个节点可达")
        }
    }

    private func measureBatchDelays(_ names: [String]) async -> Int {
        if coreConnected && !coreHasActiveConfig, let active = activeProfile {
            await applyActiveProfileToCore(selectedMap: active.selectedMap)
        }
        if coreConnected && !coreHasActiveConfig {
            let reason = coreErrorMessage ?? "内核尚未成功加载当前配置"
            showToast("测速失败：\(reason)", isError: true)
            return 0
        }

        for name in names {
            nodeDelays[name] = 0
        }
        var reachable = 0
        await withTaskGroup(of: (String, Int).self) { group in
            for name in names {
                let node = allNodesByName[name]
                let useCore = coreConnected && coreHasActiveConfig
                let ipcClient = ipc
                group.addTask {
                    if useCore {
                        if let raw = try? await ipcClient.invokeJSONString(
                            method: .asyncTestDelay,
                            encodable: CoreTestDelayParams(
                                proxyName: name,
                                testUrl: "https://www.gstatic.com/generate_204",
                                timeout: 5000
                            ),
                            timeoutSeconds: 8.0
                        ),
                           let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
                           let str = outer["data"] as? String,
                           let d = str.data(using: .utf8),
                           let ev = try? JSONDecoder().decode(CoreDelayEvent.self, from: d) {
                            return (name, Int(ev.value))
                        }
                        return (name, -1)
                    } else if let host = node?.server, let port = node?.port, !host.isEmpty {
                        let ms = await NetworkDiagnostics.tcpConnectLatencyMs(host: host, port: port, timeoutMs: 2500)
                        return (name, ms)
                    } else {
                        return (name, -1)
                    }
                }
            }
            for await (name, ms) in group {
                nodeDelays[name] = ms
                if ms > 0 { reachable += 1 }
            }
        }
        return reachable
    }

    private func measureNodeDelay(_ name: String) async {
        _ = await measureBatchDelays([name])
        if let ms = nodeDelays[name] {
            if ms > 0 {
                showToast("\(name)：\(ms) ms")
            } else {
                showToast("\(name)：超时或不可达", isError: true)
            }
        }
    }

    // MARK: - Proxy Chains Workbench Operations (Drafts, DnD, Reorder, Undo, Apply)

    func appliedChain(for id: UUID) -> ProxyChainModel? {
        allChains.first(where: { $0.id == id })
    }

    func workingChain(for id: UUID) -> ProxyChainModel? {
        chainDrafts[id] ?? appliedChain(for: id)
    }

    func isChainDirty(_ id: UUID) -> Bool {
        guard let draft = chainDrafts[id], let applied = appliedChain(for: id) else {
            return false
        }
        return draft != applied
    }

    func estimatedChainDelayMs(for chain: ProxyChainModel) -> Int? {
        let entryDelays = chain.entryNodes.compactMap { nodeDelays[$0] }.filter { $0 > 0 }
        let exitDelays = chain.exitNodes.compactMap { nodeDelays[$0] }.filter { $0 > 0 }
        guard let eMin = entryDelays.min(), let xMin = exitDelays.min() else { return nil }
        return eMin + xMin
    }

    @discardableResult
    func createNewChain() -> ProxyChainModel? {
        guard let profileId = activeProfileId else {
            showToast("请先在「配置」中导入并启用一个配置文件", isError: true)
            return nil
        }
        let existingNames = Set(chainsForActiveProfile.map(\.name))
        var seq = chainsForActiveProfile.count + 1
        var candidate = "新建链 \(seq)"
        while existingNames.contains(candidate) {
            seq += 1
            candidate = "新建链 \(seq)"
        }
        let chain = ProxyChainModel(
            id: UUID(),
            profileId: profileId,
            name: candidate,
            enabled: true,
            entryStrategy: .fallback,
            exitStrategy: .fallback,
            entryNodes: [],
            exitNodes: [],
            failurePolicy: .block
        )
        allChains.append(chain)
        selectedChainId = chain.id
        saveStoreToDisk()
        showToast("已新建链式代理「\(candidate)」")
        return chain
    }

    func updateChainDraft(id: UUID, _ mutate: (inout ProxyChainModel) -> Void) {
        guard var current = workingChain(for: id) else { return }
        mutate(&current)
        if current == appliedChain(for: id) {
            chainDrafts.removeValue(forKey: id)
        } else {
            chainDrafts[id] = current
        }
    }

    /// Unified handler for Drag-and-Drop (Pool → Entry/Exit, Entry ↔ Exit, or internal Reorder)
    /// and button clicks.
    @discardableResult
    func addOrMoveChainNode(
        chainId: UUID,
        nodeName: String,
        to target: ChainDragSource,
        from source: ChainDragSource,
        insertBefore targetNode: String? = nil
    ) -> Bool {
        guard target == .entry || target == .exit else { return false }
        guard let current = workingChain(for: chainId) else { return false }

        // Prevent duplicate across Entry & Exit when dropping from pool
        if source == .pool {
            let otherList = target == .entry ? current.exitNodes : current.entryNodes
            if otherList.contains(nodeName) {
                showToast("节点「\(nodeName)」已在另一侧使用，请直接从另一侧拖过来移动", isError: true)
                return false
            }
        }

        updateChainDraft(id: chainId) { chain in
            // Remove from source side if moving between sides or reordering within same side
            if source == .entry {
                chain.entryNodes.removeAll { $0 == nodeName }
            } else if source == .exit {
                chain.exitNodes.removeAll { $0 == nodeName }
            }

            if target == .entry {
                chain.entryNodes.removeAll { $0 == nodeName }
                if let before = targetNode, let idx = chain.entryNodes.firstIndex(of: before) {
                    chain.entryNodes.insert(nodeName, at: idx)
                } else {
                    chain.entryNodes.append(nodeName)
                }
            } else {
                chain.exitNodes.removeAll { $0 == nodeName }
                if let before = targetNode, let idx = chain.exitNodes.firstIndex(of: before) {
                    chain.exitNodes.insert(nodeName, at: idx)
                } else {
                    chain.exitNodes.append(nodeName)
                }
            }
        }
        return true
    }

    func reorderChainNode(chainId: UUID, isEntry: Bool, from oldIndex: Int, to newIndex: Int) {
        updateChainDraft(id: chainId) { chain in
            var list = isEntry ? chain.entryNodes : chain.exitNodes
            guard list.indices.contains(oldIndex), list.indices.contains(newIndex), oldIndex != newIndex else { return }
            let moved = list.remove(at: oldIndex)
            list.insert(moved, at: newIndex)
            if isEntry { chain.entryNodes = list } else { chain.exitNodes = list }
        }
    }

    func removeChainNode(chainId: UUID, isEntry: Bool, nodeName: String) {
        updateChainDraft(id: chainId) { chain in
            if isEntry {
                chain.entryNodes.removeAll { $0 == nodeName }
            } else {
                chain.exitNodes.removeAll { $0 == nodeName }
            }
        }
    }

    func discardChainDraft(id: UUID) {
        guard chainDrafts.removeValue(forKey: id) != nil else { return }
        showToast("已放弃未保存的草稿修改")
    }

    @discardableResult
    func applyChainDraft(id: UUID) -> Bool {
        guard let working = workingChain(for: id) else { return false }
        let issues = ProxyChainYAMLGenerator.validate(
            chain: working,
            knownNodes: allNodesByName,
            strictDNS: dnsSecurityMode == .proxyOnly || autoManageDNS
        )
        if let firstError = issues.first(where: \.isError) {
            showToast(firstError.message, isError: true)
            return false
        }

        isApplyingChain = true
        defer { isApplyingChain = false }

        if let idx = allChains.firstIndex(where: { $0.id == id }) {
            allChains[idx] = working
        } else {
            allChains.append(working)
        }
        chainDrafts.removeValue(forKey: id)
        saveStoreToDisk()
        rebuildActiveProfileGraph()
        showToast("已应用链式代理「\(working.groupName)」，已同步至 \(affectedTargetGroupName)")
        return true
    }

    @discardableResult
    func setChainAsCurrentEgress(id: UUID) -> Bool {
        let wasDirty = isChainDirty(id)
        if wasDirty {
            guard applyChainDraft(id: id) else { return false }
        }
        guard let chain = appliedChain(for: id) else { return false }
        guard !chain.entryNodes.isEmpty && !chain.exitNodes.isEmpty else {
            showToast("请先补全入口与落地节点后再设为当前出口", isError: true)
            return false
        }

        // Persist target selections immediately so both `setupConfig` (if reloading) and `changeProxy` apply them.
        if let pIdx = profiles.firstIndex(where: { $0.id == activeProfileId }) {
            if proxyGroups.contains(where: { $0.name == chainAggregateGroupName }) {
                profiles[pIdx].selectedMap[chainAggregateGroupName] = chain.groupName
            }
            if let primary = primarySelectorGroup, primary.type == .selector {
                let targetSelection = primary.memberNames.contains(chain.groupName) ? chain.groupName : chainAggregateGroupName
                profiles[pIdx].selectedMap[primary.name] = targetSelection
            }
            saveStoreToDisk()
        }

        if wasDirty {
            // Re-sync with updated selectedMap cleanly (avoids race where changeProxy fires before setupConfig finishes).
            rebuildActiveProfileGraph()
            if let primary = primarySelectorGroup {
                showToast("已应用并将「\(primary.name)」切换至链式出口「\(chain.groupName)」")
            }
            return true
        }

        if proxyGroups.contains(where: { $0.name == chainAggregateGroupName }) {
            selectProxy(groupName: chainAggregateGroupName, nodeName: chain.groupName)
        }
        if let primary = primarySelectorGroup, primary.type == .selector {
            let targetSelection = primary.memberNames.contains(chain.groupName) ? chain.groupName : chainAggregateGroupName
            selectProxy(groupName: primary.name, nodeName: targetSelection)
            showToast("已将「\(primary.name)」切换至链式出口「\(chain.groupName)」")
        }
        return true
    }

    func deleteChain(id: UUID) {
        guard let idx = allChains.firstIndex(where: { $0.id == id }) else { return }
        let removed = allChains.remove(at: idx)
        chainDrafts.removeValue(forKey: id)
        if selectedChainId == id {
            selectedChainId = chainsForActiveProfile.first?.id
        }
        saveStoreToDisk()
        rebuildActiveProfileGraph()
        showToast("已删除链式代理「\(removed.groupName)」")
    }

    func toggleProfileChainsEnabled() {
        guard let idx = profiles.firstIndex(where: { $0.id == activeProfileId }) else { return }
        profiles[idx].chainsEnabled.toggle()
        let enabled = profiles[idx].chainsEnabled
        saveStoreToDisk()
        rebuildActiveProfileGraph()
        showToast("当前配置的链式代理已\(enabled ? "启用" : "停用")")
    }

    // MARK: - Core Lifecycle & System Controls

    private func configureIPCCallbacks() {
        ipc.onConnectionStateChanged = { [weak self] connected, reason in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if !connected {
                    // Ignore delayed disconnect notifications if a newer session is already connected.
                    guard !self.ipc.isConnected else { return }
                    self.coreConnected = false
                    self.isServiceRunning = false
                    self.coreHasActiveConfig = false
                    self.tunEnabled = false
                    self.currentDownloadBps = 0
                    self.currentUploadBps = 0
                    self.connections = []
                    if let reason {
                        self.coreErrorMessage = reason
                    }
                } else {
                    self.coreConnected = true
                }
            }
        }
    }

    func bootCoreIfAvailable(customPath: String? = nil, preferCustomPath: Bool = false) {
        configureIPCCallbacks()

        let engineCustom = customPath ?? customCorePaths[coreEngine.rawValue] ?? (coreEngine == .mihomo ? coreBinaryPath : nil)
        guard let binaryURL = CoreIPCClient.discoverCoreBinary(
            engine: coreEngine,
            customPath: engineCustom,
            preferCustomPath: preferCustomPath
        ) else {
            coreBinaryPath = nil
            coreConnected = false
            coreHasActiveConfig = false
            isServiceRunning = false
            coreVersion = "—"
            coreErrorMessage = "未检测到 \(coreEngine.title) 内核二进制"
            return
        }

        coreBinaryPath = binaryURL.path
        persistPreferences()
        coreErrorMessage = nil
        Task {
            await startAndInitializeCore(binaryURL: binaryURL)
        }
    }

    func selectCoreEngine(_ engine: CoreEngineKind) {
        guard engine != coreEngine || !coreConnected else { return }
        let previousEngine = coreEngine
        coreEngine = engine
        persistPreferences()

        let engineCustom = customCorePaths[engine.rawValue]
        guard let binaryURL = CoreIPCClient.discoverCoreBinary(
            engine: engine,
            customPath: engineCustom,
            preferCustomPath: engineCustom != nil
        ) else {
            // Keep existing state clean if the selected core binary is not yet installed.
            if previousEngine != engine {
                if tunEnabled {
                    SystemDNSManager.apply(enabled: false)
                }
                ipc.stop()
                coreConnected = false
                coreHasActiveConfig = false
                isServiceRunning = false
                tunEnabled = false
                coreVersion = "—"
            }
            coreBinaryPath = nil
            coreErrorMessage = "未检测到 \(engine.title) 内核，请点击「选择内核…」指定可执行文件"
            showToast("未检测到 \(engine.title) 内核二进制", isError: true)
            return
        }

        coreBinaryPath = binaryURL.path
        coreErrorMessage = nil
        showToast("正在切换至 \(engine.title) 内核…")
        Task {
            let ok = await startAndInitializeCore(binaryURL: binaryURL)
            if ok {
                showToast("已切换至 \(engine.title)（\(coreVersion)）")
            }
        }
    }

    func reconnectBundledCore() {
        guard !isBootingCore else { return }
        configureIPCCallbacks()
        let engineCustom = customCorePaths[coreEngine.rawValue]
        guard let binaryURL = CoreIPCClient.discoverCoreBinary(
            engine: coreEngine,
            customPath: engineCustom,
            preferCustomPath: false
        ) else {
            coreBinaryPath = nil
            coreConnected = false
            coreHasActiveConfig = false
            isServiceRunning = false
            coreErrorMessage = "未检测到 \(coreEngine.title) 内核，请点击「选择内核…」手动指定"
            showToast("未检测到 \(coreEngine.title) 内核", isError: true)
            return
        }

        coreBinaryPath = binaryURL.path
        persistPreferences()
        coreErrorMessage = nil
        showToast("正在重新连接 \(coreEngine.title) 内核…")
        Task {
            let ok = await startAndInitializeCore(binaryURL: binaryURL)
            if ok && coreHasActiveConfig {
                showToast("已连接 \(coreEngine.title) (\(coreVersion))")
            }
        }
    }

    @discardableResult
    private func startAndInitializeCore(binaryURL: URL, deferTunActivation: Bool = false) async -> Bool {
        configureIPCCallbacks()
        isBootingCore = true
        defer { isBootingCore = false }

        do {
            // Ensure bundled GeoIP / GeoSite / ASN databases exist in homeDir before mihomo starts
            storage.installBundledGeoFilesIfNeeded()
            try await ipc.start(coreBinaryURL: binaryURL)
            _ = try await ipc.invokeJSONString(
                method: .initClash,
                encodable: CoreInitParams(homeDir: storage.baseDirectory.path, version: 1)
            )
            if let verData = try? await ipc.invoke(method: .getVersion),
               let obj = try? JSONSerialization.jsonObject(with: verData) as? [String: Any],
               let ver = obj["data"] as? String, !ver.isEmpty {
                coreVersion = ver
            }
            if coreEngine == .seraph {
                _ = try? await ipc.invoke(method: .startLog)
            }
            coreConnected = true
            coreErrorMessage = nil
            uptimeSeconds = 0

            // Only restore persisted VIF/TUN automatically when the core binary already holds SUID-root
            // and the caller isn't managing TUN activation explicitly right after this restart.
            if deferTunActivation {
                tunEnabled = false
            } else if tunEnabled && !CorePrivilegeManager.isCoreAuthorized(binaryPath: binaryURL.path) {
                tunEnabled = false
                SystemDNSManager.apply(enabled: false)
                persistPreferences()
            }

            if let active = activeProfile {
                if let yaml = storage.readYAML(for: active) {
                    let validChains = active.chainsEnabled
                        ? allChains.filter { $0.profileId == active.id && $0.enabled && !$0.entryNodes.isEmpty && !$0.exitNodes.isEmpty }
                        : []
                    storage.writeActiveCoreConfig(buildMergedYAML(baseYAML: yaml, chains: validChains))
                }
                await applyActiveProfileToCore(selectedMap: active.selectedMap)
                if tunEnabled && autoManageDNS && isServiceRunning {
                    SystemDNSManager.apply(enabled: true)
                }
            } else {
                isServiceRunning = false
                showToast("已连接 \(coreEngine.title) (\(coreVersion))，请先导入配置")
            }
            return true
        } catch {
            coreConnected = false
            coreHasActiveConfig = false
            isServiceRunning = false
            coreErrorMessage = error.localizedDescription
            showToast(error.localizedDescription, isError: true)
            return false
        }
    }

    func reloadActiveCoreConfig() {
        // If core disconnected or previous setupConfig timed out (possibly holding Go's runLock),
        // restart QuanClashCore cleanly and re-verify bundled Geo databases before reapplying config.
        if !coreConnected || !coreHasActiveConfig {
            bootCoreIfAvailable()
            return
        }
        rebuildActiveProfileGraph()
    }

    /// Builds the `selected-map` passed to Mihomo's `setupConfig`, ensuring the synthesized
    /// `GLOBAL` group points to the active primary selector group (e.g. `🌐 默认代理`) instead
    /// of Mihomo's default `DIRECT` so Global mode always routes traffic through the selected node.
    func effectiveSelectedMapForCore(_ selectedMap: [String: String]) -> [String: String] {
        var effective = selectedMap
        if effective["GLOBAL"] == nil, let target = preferredGlobalTarget() {
            effective["GLOBAL"] = target
        }
        return effective
    }

    func preferredGlobalTarget() -> String? {
        if let matchTarget = matchRuleTargetGroupName,
           matchTarget != "GLOBAL",
           matchTarget != chainAggregateGroupName,
           let matchGroup = proxyGroups.first(where: { $0.name == matchTarget && $0.type == .selector }) {
            return matchGroup.name
        }
        if let primary = proxyGroups.first(where: {
            $0.type == .selector
                && $0.name != "GLOBAL"
                && $0.name != chainAggregateGroupName
                && !dialerProxyGroupNames.contains($0.name)
        }) {
            return primary.name
        }
        if let primary = proxyGroups.first(where: { $0.type == .selector && $0.name != "GLOBAL" && $0.name != chainAggregateGroupName }) {
            return primary.name
        }
        if let firstGroup = proxyGroups.first(where: { $0.name != "GLOBAL" }) {
            return firstGroup.name
        }
        if !currentActiveNodeName.isEmpty {
            return currentActiveNodeName
        }
        return nil
    }

    /// Synchronously applies the active profile's `config.yaml` via `setupConfig`, checks Go's
    /// returned error string, syncs runtime `updateConfig` (ports/mode/TUN), ensures proxy
    /// listeners are actually started (`startListener`), then syncs AppFlow & live selections.
    private func applyActiveProfileToCore(selectedMap: [String: String], generation: Int? = nil) async {
        guard coreConnected else { return }
        storage.installBundledGeoFilesIfNeeded()
        let effectiveMap = effectiveSelectedMapForCore(selectedMap)
        let params = CoreSetupParams(
            selectedMap: effectiveMap,
            testURL: ProxyChainYAMLGenerator.defaultTestURL
        )
        do {
            let raw = try await ipc.invokeJSONString(method: .setupConfig, encodable: params, timeoutSeconds: 20.0)
            if let gen = generation, gen != configApplyGeneration { return }
            if let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
               let errMsg = outer["data"] as? String, !errMsg.isEmpty {
                coreHasActiveConfig = false
                isServiceRunning = false
                coreErrorMessage = "配置加载失败：\(errMsg)"
                showToast("内核配置解析失败：\(errMsg)", isError: true)
                return
            }
            coreHasActiveConfig = true
            coreErrorMessage = nil
            if let globalTarget = effectiveMap["GLOBAL"] {
                _ = try? await ipc.invokeJSONString(
                    method: .changeProxy,
                    encodable: CoreChangeProxyParams(groupName: "GLOBAL", proxyName: globalTarget)
                )
            }
            _ = await pushCoreUpdateConfigAsync()
            if let gen = generation, gen != configApplyGeneration { return }
            let started = await startCoreListeners()
            if let gen = generation, gen != configApplyGeneration { return }
            isServiceRunning = started
            syncAppFlowRulesToCore()
            await syncLiveProxySelectionsFromCore()
        } catch {
            if let gen = generation, gen != configApplyGeneration { return }
            coreHasActiveConfig = false
            isServiceRunning = false
            let logHint = ipc.latestLogLine()
            let detail = logHint.isEmpty ? error.localizedDescription : "\(error.localizedDescription)（\(logHint)）"
            coreErrorMessage = detail
            showToast("同步配置到内核失败：\(detail)", isError: true)
        }
    }

    @discardableResult
    private func startCoreListeners() async -> Bool {
        guard coreConnected, coreHasActiveConfig else { return false }
        if let raw = try? await ipc.invoke(method: .startListener, timeoutSeconds: 8.0),
           let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
           let ok = outer["data"] as? Bool {
            if !ok {
                coreErrorMessage = "代理监听端口 \(mixedPort) 启动失败（可能被其他进程占用或权限不足）"
            }
            return ok
        }
        return false
    }

    private func syncLiveProxySelectionsFromCore() async {
        guard coreConnected else { return }
        guard let raw = try? await ipc.invoke(method: .getProxies, timeoutSeconds: 6.0),
              let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              let dataObj = outer["data"] as? [String: Any],
              let proxiesMap = dataObj["proxies"] as? [String: Any] else {
            return
        }
        for idx in proxyGroups.indices {
            let gName = proxyGroups[idx].name
            if let info = proxiesMap[gName] as? [String: Any],
               let now = info["now"] as? String, !now.isEmpty {
                proxyGroups[idx].now = now
            }
        }
    }

    func prepareForTermination() {
        telemetryTask?.cancel()
        SystemDNSManager.restoreSync()
        if systemProxyEnabled {
            SystemProxyManager.applySync(enabled: false, port: mixedPort)
            systemProxyEnabled = false
        }
        mcpServer.stop()
        ipc.stop()
    }

    func handleIncomingURL(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(),
              scheme == "clash" || scheme == "clashmeta" || scheme == "quanclash" else {
            return
        }
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        let items = comps.queryItems ?? []
        guard let subURL = items.first(where: { $0.name.lowercased() == "url" })?.value,
              !subURL.isEmpty else {
            showToast("URL 链接缺少订阅参数 url", isError: true)
            return
        }
        let subName = items.first(where: { $0.name.lowercased() == "name" })?.value ?? ""
        currentPage = .profiles
        Task {
            await addSubscriptionProfile(label: subName, url: subURL, autoUpdate: true, autoUpdateHours: 24)
        }
    }

    func updateGeoDatabase() {
        guard coreConnected else {
            showToast("请先连接 \(coreEngine.title) 内核后再更新 GEO 数据库", isError: true)
            return
        }
        showToast("已请求内核后台更新 GeoIP / GeoSite / MMDB…")
        Task {
            _ = try? await ipc.invoke(method: .updateGeoData, data: "GEOIP")
            _ = try? await ipc.invoke(method: .updateGeoData, data: "GEOSITE")
            _ = try? await ipc.invoke(method: .updateGeoData, data: "MMDB")
        }
    }

    func setAutoManageDNS(_ enabled: Bool) {
        autoManageDNS = enabled
        persistPreferences()
        pushCoreUpdateConfig()
        if tunEnabled {
            SystemDNSManager.apply(enabled: enabled)
        } else if !enabled {
            SystemDNSManager.apply(enabled: false)
        }
        showToast("自动接管系统 DNS 已\(enabled ? "开启" : "关闭")")
    }

    func setDNSSecurityMode(_ mode: DNSSecurityMode) {
        dnsSecurityMode = mode
        persistPreferences()
        rebuildActiveProfileGraph()
        showToast("DNS 策略 → \(mode.title)（已重新加载内核配置）")
    }

    /// Resolves a user-picked URL in `NSOpenPanel` to a runnable `QuanClashCore` executable.
    /// Supports both direct Unix executables (`QuanClashCore`) and `.app` bundles (automatically
    /// locating `Contents/MacOS/QuanClashCore` or `Contents/Resources/QuanClashCore`).
    static func resolveCoreBinarySelection(_ url: URL, engine: CoreEngineKind = .mihomo) -> URL? {
        let fm = FileManager.default
        let resolved = url.resolvingSymlinksInPath().standardizedFileURL

        if resolved.pathExtension.lowercased() == "app" {
            var bundleCandidates: [URL] = []
            for name in engine.binaryNames {
                bundleCandidates.append(resolved.appendingPathComponent("Contents/MacOS/\(name)"))
                bundleCandidates.append(resolved.appendingPathComponent("Contents/Resources/\(name)"))
            }
            for candidate in bundleCandidates {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: candidate.path, isDirectory: &isDir),
                   !isDir.boolValue,
                   fm.isExecutableFile(atPath: candidate.path) {
                    return candidate
                }
            }
            return nil
        }

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: resolved.path, isDirectory: &isDir),
              !isDir.boolValue,
              fm.isExecutableFile(atPath: resolved.path) else {
            return nil
        }
        return resolved
    }

    func chooseCoreBinaryPanel() {
        let panel = NSOpenPanel()
        panel.title = "选择 \(coreEngine.title) 内核二进制"
        panel.message = "请选择可执行的 \(coreEngine.title) 内核文件"
        panel.prompt = "选择内核"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        // Allow browsing inside `.app` packages and selecting extensionless Mach-O executables.
        panel.treatsFilePackagesAsDirectories = true
        panel.allowedContentTypes = []

        if let currentPath = customCorePaths[coreEngine.rawValue] ?? coreBinaryPath, !currentPath.isEmpty {
            let dir = URL(fileURLWithPath: currentPath).deletingLastPathComponent()
            if FileManager.default.fileExists(atPath: dir.path) {
                panel.directoryURL = dir
            }
        } else if let bundleDir = Bundle.main.executableURL?.deletingLastPathComponent() {
            panel.directoryURL = bundleDir
        }

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let pickedURL = panel.url else { return }
        guard let resolvedURL = Self.resolveCoreBinarySelection(pickedURL, engine: coreEngine) else {
            showToast("所选文件不是可执行的内核二进制", isError: true)
            return
        }
        customCorePaths[coreEngine.rawValue] = resolvedURL.path
        coreBinaryPath = resolvedURL.path
        persistPreferences()
        bootCoreIfAvailable(customPath: resolvedURL.path, preferCustomPath: true)
    }

    func resetCustomCoreBinary() {
        customCorePaths.removeValue(forKey: coreEngine.rawValue)
        persistPreferences()
        reconnectBundledCore()
    }

    /// Extracts any TUN startup error message emitted by Mihomo (`ReCreateTun`) or Seraph (`[TUN]`).
    static func extractTunStartupError(from logs: String) -> String? {
        for rawLine in logs.split(whereSeparator: \.isNewline).reversed() {
            let line = String(rawLine)
            if let range = line.range(of: "Start TUN listening error:") {
                let tail = line[range.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
                return tail.isEmpty ? "TUN 监听启动失败" : tail
            }
            if line.contains("[TUN] open_macos_utun") || line.contains("[TUN] failed to start utun pump") {
                if let range = line.range(of: "[TUN] ") {
                    let tail = line[range.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
                    return tail.isEmpty ? "TUN 监听启动失败" : tail
                }
                return line.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return nil
    }

    func toggleServiceRunning() {
        guard coreConnected else {
            if isSelectedCoreBinaryInstalled {
                reconnectBundledCore()
            } else {
                showToast("未检测到 \(coreEngine.title) 内核，请在「设置 → 内核与 DNS」选择内核", isError: true)
            }
            return
        }
        guard coreHasActiveConfig else {
            if let active = activeProfile {
                Task { await applyActiveProfileToCore(selectedMap: active.selectedMap) }
            } else {
                showToast("请先在「配置」中导入订阅或本地 YAML 配置文件", isError: true)
            }
            return
        }
        let targetRunning = !isServiceRunning
        Task {
            if targetRunning {
                let ok = await startCoreListeners()
                isServiceRunning = ok
                if ok {
                    uptimeSeconds = 0
                    showToast("代理服务已启动（端口 \(mixedPort)）")
                } else {
                    showToast("代理服务启动失败，请检查端口 \(mixedPort) 或配置状态", isError: true)
                }
            } else {
                _ = try? await ipc.invoke(method: .stopListener)
                isServiceRunning = false
                currentDownloadBps = 0
                currentUploadBps = 0
                showToast("代理服务已暂停")
            }
        }
    }

    func setSystemProxy(_ enabled: Bool) {
        if enabled && (!coreConnected || !coreHasActiveConfig) {
            systemProxyEnabled = false
            showToast("请先导入并成功加载配置文件后再开启系统代理", isError: true)
            return
        }
        systemProxyEnabled = enabled
        let port = mixedPort
        let bypass = bypassDomains
        if enabled && !isServiceRunning {
            Task {
                isServiceRunning = await startCoreListeners()
            }
        }
        SystemProxyManager.apply(enabled: enabled, port: port, bypassDomains: bypass) { [weak self] ok, services in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if ok {
                    let svcLabel = services.prefix(2).joined(separator: " / ")
                    self.showToast("系统代理已\(enabled ? "开启" : "关闭")（\(svcLabel) · 端口 \(port)）")
                } else {
                    if enabled { self.systemProxyEnabled = false }
                    self.showToast("设置 macOS 系统代理失败，请检查网络服务权限", isError: true)
                }
            }
        }
    }

    @discardableResult
    func updateMixedPort(_ newPort: Int) -> Bool {
        guard (1024...65535).contains(newPort) else {
            showToast("端口号需在 1024 – 65535 之间", isError: true)
            return false
        }
        guard newPort != mixedPort else { return true }
        mixedPort = newPort
        persistPreferences()

        if let active = activeProfile, let yaml = storage.readYAML(for: active) {
            let validChains = active.chainsEnabled
                ? allChains.filter { $0.profileId == active.id && $0.enabled && !$0.entryNodes.isEmpty && !$0.exitNodes.isEmpty }
                : []
            storage.writeActiveCoreConfig(buildMergedYAML(baseYAML: yaml, chains: validChains))
        }

        if coreConnected && coreHasActiveConfig {
            Task {
                _ = await pushCoreUpdateConfigAsync()
                isServiceRunning = await startCoreListeners()
                if systemProxyEnabled {
                    SystemProxyManager.apply(enabled: true, port: newPort, bypassDomains: bypassDomains)
                }
            }
        } else if systemProxyEnabled {
            SystemProxyManager.apply(enabled: true, port: newPort, bypassDomains: bypassDomains)
        }
        showToast("代理端口已更新为 \(newPort)")
        return true
    }

    func updateBypassDomains(_ domains: [String]) {
        var seen = Set<String>()
        var cleaned: [String] = []
        for raw in domains {
            let item = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !item.isEmpty else { continue }
            let key = item.lowercased()
            if seen.insert(key).inserted {
                cleaned.append(item)
            }
        }
        bypassDomains = cleaned.isEmpty ? SystemProxyManager.defaultBypassDomains : cleaned
        persistPreferences()

        if systemProxyEnabled {
            let port = mixedPort
            let bypass = bypassDomains
            SystemProxyManager.apply(enabled: true, port: port, bypassDomains: bypass)
        }
        showToast("已保存 \(bypassDomains.count) 条绕过域名规则")
    }

    func resetBypassDomains() {
        updateBypassDomains(SystemProxyManager.defaultBypassDomains)
    }

    func setTunEnabled(_ enabled: Bool) {
        guard !isTogglingTun else { return }

        if !enabled {
            tunEnabled = false
            persistPreferences()
            SystemDNSManager.apply(enabled: false)
            Task {
                _ = await pushCoreUpdateConfigAsync()
                showToast("虚拟网卡 VIF 已关闭")
            }
            return
        }

        // Keep UI switch off until authorization, core restart, and utun binding all succeed.
        tunEnabled = false
        isTogglingTun = true

        Task {
            defer { isTogglingTun = false }

            // 1. If core is currently disconnected, automatically reconnect selected core first.
            if !coreConnected {
                let engineCustom = customCorePaths[coreEngine.rawValue]
                guard let discovered = CoreIPCClient.discoverCoreBinary(
                    engine: coreEngine,
                    customPath: engineCustom ?? coreBinaryPath,
                    preferCustomPath: false
                ) else {
                    showToast("未检测到 \(coreEngine.title) 内核，请前往「设置 → 内核与 DNS」检查内核", isError: true)
                    return
                }
                coreBinaryPath = discovered.path
                persistPreferences()
                showToast("正在连接 \(coreEngine.title) 内核…")
                let booted = await startAndInitializeCore(binaryURL: discovered, deferTunActivation: true)
                guard booted, coreConnected else {
                    showToast("开启虚拟网卡 VIF 失败：\(coreErrorMessage ?? "无法连接 \(coreEngine.title) 内核")", isError: true)
                    return
                }
            }

            // 2. Ensure active profile is loaded into core.
            if !coreHasActiveConfig {
                if let active = activeProfile {
                    await applyActiveProfileToCore(selectedMap: active.selectedMap)
                }
                guard coreHasActiveConfig else {
                    showToast("请先导入并成功加载配置后再开启虚拟网卡 VIF", isError: true)
                    return
                }
            }

            // 3. Check macOS root SUID bit on QuanClashCore; prompt native admin auth if needed.
            if let path = coreBinaryPath, !CorePrivilegeManager.isCoreAuthorized(binaryPath: path) {
                showToast("正在请求 macOS 管理员授权以启用虚拟网卡 VIF…")
                let auth = await CorePrivilegeManager.authorizeCore(binaryPath: path)
                guard auth.ok else {
                    tunEnabled = false
                    persistPreferences()
                    showToast("启用 VIF 需要管理员授权：\(auth.error ?? "已取消")", isError: true)
                    return
                }
                // Restart QuanClashCore cleanly so SUID-root elevation takes effect.
                let restarted = await startAndInitializeCore(
                    binaryURL: URL(fileURLWithPath: path),
                    deferTunActivation: true
                )
                guard restarted, coreConnected, coreHasActiveConfig else {
                    tunEnabled = false
                    persistPreferences()
                    let reason = coreErrorMessage ?? "请重试"
                    showToast("授权后重启内核失败：\(reason)", isError: true)
                    return
                }
            }

            // 4. Enable TUN and verify Mihomo actually brought up a utun interface without errors.
            let utunsBefore = NetworkDiagnostics.activeUtunInterfaces()
            let existingFakeIPConflict = utunsBefore.first(where: { $0.value == "198.18.0.1" })?.key
            ipc.clearLogBuffer()

            tunEnabled = true
            let rpcErr = await pushCoreUpdateConfigAsync()
            if rpcErr == nil {
                isServiceRunning = await startCoreListeners()
            }

            // Wait briefly for sing-tun to allocate utun / emit any ReCreateTun log errors.
            try? await Task.sleep(nanoseconds: 280_000_000)
            var tunLogErr = Self.extractTunStartupError(from: ipc.recentLogsSnapshot())
            var utunsAfter = NetworkDiagnostics.activeUtunInterfaces()
            var newUtuns = utunsAfter.keys.filter { utunsBefore[$0] == nil }.sorted()

            if rpcErr == nil && tunLogErr == nil && newUtuns.isEmpty {
                try? await Task.sleep(nanoseconds: 320_000_000)
                tunLogErr = Self.extractTunStartupError(from: ipc.recentLogsSnapshot())
                utunsAfter = NetworkDiagnostics.activeUtunInterfaces()
                newUtuns = utunsAfter.keys.filter { utunsBefore[$0] == nil }.sorted()
            }

            let rawFailure = rpcErr ?? tunLogErr ?? (newUtuns.isEmpty ? "内核未能创建 utun 虚拟网卡" : nil)
            if let rawFailure {
                tunEnabled = false
                persistPreferences()
                SystemDNSManager.apply(enabled: false)
                // Restore non-TUN listeners so system proxy continues working.
                _ = await pushCoreUpdateConfigAsync()
                isServiceRunning = await startCoreListeners()

                let friendlyError: String
                if let conflict = existingFakeIPConflict {
                    friendlyError = "\(rawFailure)（检测到 \(conflict) 已被其他代理占用 198.18.0.1，请先关闭其他代理的 TUN/增强模式）"
                } else {
                    friendlyError = rawFailure
                }
                coreErrorMessage = "虚拟网卡 VIF 启动失败：\(friendlyError)"
                showToast("虚拟网卡 VIF 启动失败：\(friendlyError)", isError: true)
            } else {
                coreErrorMessage = nil
                persistPreferences()
                if autoManageDNS {
                    SystemDNSManager.apply(enabled: true)
                }
                let ifaceName = newUtuns.first ?? "utun"
                if let conflict = existingFakeIPConflict {
                    showToast("虚拟网卡 VIF 已开启（\(ifaceName) · 注意 \(conflict) 同占 198.18.0.1，如有异常请关闭其他代理 TUN）")
                } else {
                    showToast("虚拟网卡 VIF 已开启（\(ifaceName) · \(tunStack.rawValue)）")
                }
            }
        }
    }

    func setOutboundMode(_ mode: OutboundMode) {
        outboundMode = mode
        persistPreferences()
        let globalTarget = (mode == .global) ? preferredGlobalTarget() : nil
        Task {
            _ = await pushCoreUpdateConfigAsync()
            if coreConnected {
                if let target = globalTarget {
                    _ = try? await ipc.invokeJSONString(
                        method: .changeProxy,
                        encodable: CoreChangeProxyParams(groupName: "GLOBAL", proxyName: target)
                    )
                }
                _ = try? await ipc.invoke(method: .closeConnections)
            }
        }
        showToast("出站模式 → \(mode.title)")
    }

    func setTunStack(_ stack: TunStackMode) {
        tunStack = stack
        persistPreferences()
        pushCoreUpdateConfig()
        showToast("VIF 协议栈 → \(stack.rawValue)")
    }

    // MARK: - Dashboard Probes

    func runNetworkProbe() {
        guard !isProbingNetwork else { return }
        isProbingNetwork = true
        networkProbeFailed = false
        let activePort: Int? = (coreConnected && coreHasActiveConfig && isServiceRunning) ? mixedPort : nil
        Task {
            let ms = await NetworkDiagnostics.probeNetworkLatencyMs(proxyPort: activePort)
            isProbingNetwork = false
            if let ms {
                networkProbeLatencyMs = ms
                networkProbeFailed = false
                let viaLabel = activePort != nil ? "经代理" : "直连"
                showToast("网络检测完成（\(viaLabel)）：\(ms) ms")
            } else {
                networkProbeLatencyMs = nil
                networkProbeFailed = true
                showToast("网络检测失败：无法访问探测地址", isError: true)
            }
        }
    }

    func runCurrentNodeSpeedTest() {
        let name = currentActiveNodeName
        guard !name.isEmpty, !ProxyRegionMatcher.isBuiltinPolicy(name) else {
            showToast("请先选择有效的代理节点后再测速", isError: true)
            return
        }
        guard !isRunningNodeSpeedTest else { return }
        isRunningNodeSpeedTest = true
        nodeSpeedError = nil
        let proxyPort: Int? = (coreConnected && coreHasActiveConfig && isServiceRunning) ? mixedPort : nil

        Task {
            defer { isRunningNodeSpeedTest = false }
            _ = await measureBatchDelays([name])
            if let ms = nodeDelays[name], ms > 0 {
                let mbps: Double? = if let port = proxyPort {
                    await NetworkDiagnostics.measureProxyDownloadMbps(proxyPort: port)
                } else {
                    nil
                }
                nodeSpeedMeasurement = NodeSpeedMeasurement(
                    nodeName: name,
                    latencyMs: ms,
                    downloadMbps: mbps,
                    measuredAt: Date()
                )
                if let mbps {
                    showToast("节点「\(name)」延迟 \(ms) ms · 下载 \(String(format: "%.1f", mbps)) Mbps")
                } else {
                    showToast("节点「\(name)」连通延迟 \(ms) ms")
                }
            } else {
                nodeSpeedError = "测速超时或不可达"
                showToast("节点「\(name)」测速超时或不可达", isError: true)
            }
        }
    }

    /// Runs Mihomo's real `testNodeQuality` IPC probe (Cloudflare + IPPure) on the current active node
    /// to obtain real egress IP, residential status, and 0-100 risk score.
    func runCurrentNodeQualityCheck() {
        let name = currentActiveNodeName
        guard coreConnected, coreHasActiveConfig else {
            showToast("请先启动内核并加载配置后再检测风险指数", isError: true)
            return
        }
        guard !name.isEmpty, !ProxyRegionMatcher.isBuiltinPolicy(name) else {
            showToast("请先选择有效的代理节点", isError: true)
            return
        }
        guard !isCheckingNodeQuality else { return }
        isCheckingNodeQuality = true

        Task {
            defer { isCheckingNodeQuality = false }
            let req = CoreNodeQualityRequest(proxyName: name, providers: ["cloudflare", "ippure"])
            do {
                let raw = try await ipc.invokeJSONString(method: .testNodeQuality, encodable: req, timeoutSeconds: 12.0)
                if let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
                   let dataObj = outer["data"],
                   JSONSerialization.isValidJSONObject(dataObj),
                   let dataBytes = try? JSONSerialization.data(withJSONObject: dataObj),
                   let result = try? JSONDecoder().decode(CoreNodeQualityResult.self, from: dataBytes) {
                    if let ip = result.network?.egressIp ?? result.quality?.egressIp, !ip.isEmpty {
                        nodeEgressIPs[name] = ip
                    }
                    if let res = result.quality?.isResidential {
                        nodeIsResidential[name] = res
                    }
                    if let score = result.quality?.riskScore {
                        nodeRiskScores[name] = score
                        nodeRiskSampledAt[name] = Date()
                        let ipTag = nodeEgressIPs[name].map { " · \($0)" } ?? ""
                        showToast("「\(name)」风险指数 \(score)/100\(ipTag)")
                    } else if let ip = nodeEgressIPs[name] {
                        showToast("「\(name)」出口 IP：\(ip)（风险分暂未返回）")
                    } else {
                        showToast("「\(name)」质量探测未返回结果，请稍后重试", isError: true)
                    }
                } else {
                    showToast("风险指数解析失败，请稍后重试", isError: true)
                }
            } catch {
                showToast("风险指数检测失败：\(error.localizedDescription)", isError: true)
            }
        }
    }

    func refreshConnectionsNow() {
        guard coreConnected else { return }
        Task { await pollRealConnections() }
    }

    func refreshAppFlowNow() {
        guard coreConnected else { return }
        Task { await pollRealAppFlowStats() }
    }

    func checkForAppUpdates() {
        guard !isCheckingAppUpdate else { return }
        isCheckingAppUpdate = true
        let activePort: Int? = (coreConnected && coreHasActiveConfig && isServiceRunning) ? mixedPort : nil
        Task {
            defer { isCheckingAppUpdate = false }
            let res = await NetworkDiagnostics.checkLatestRelease(proxyPort: activePort)
            if let tag = res.tag {
                appUpdateStatusLabel = "最新 \(tag)"
                showToast("当前版本 v\(Self.appVersion)（仓库最新：\(tag)）")
            } else {
                showToast("检查更新失败：\(res.error ?? "网络异常")", isError: true)
            }
        }
    }

    func saveWebDAVConfig(url: String, username: String, password: String) {
        webDAVURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        webDAVUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        webDAVPassword = password
        lastSyncLabel = webDAVURL.isEmpty ? "未配置 WebDAV" : "已配置 · 待同步"
        persistPreferences()
        showToast(webDAVURL.isEmpty ? "已清除 WebDAV 配置" : "已保存 WebDAV 配置")
    }

    func testWebDAVConnection() async -> Bool {
        guard !webDAVURL.isEmpty else {
            showToast("请先输入 WebDAV 地址", isError: true)
            return false
        }
        isSyncingWebDAV = true
        defer { isSyncingWebDAV = false }
        let activePort: Int? = (coreConnected && coreHasActiveConfig && isServiceRunning) ? mixedPort : nil
        let res = await NetworkDiagnostics.webDAVRequest(
            method: "PROPFIND",
            urlString: webDAVURL,
            username: webDAVUsername,
            password: webDAVPassword,
            proxyPort: activePort
        )
        if let code = res.statusCode, (200...299).contains(code) || code == 207 {
            lastSyncLabel = "连接正常"
            persistPreferences()
            showToast("WebDAV 连接测试成功（HTTP \(code)）")
            return true
        }
        showToast("WebDAV 连接失败：\(res.error ?? "HTTP \(res.statusCode ?? 0)")", isError: true)
        return false
    }

    func buildBackupBundleData() -> Data? {
        var yamls: [String: String] = [:]
        if syncProfiles {
            for profile in profiles {
                if let content = storage.readYAML(for: profile) {
                    yamls[profile.localFileName] = content
                }
            }
        }
        let bundle = AppBackupBundle(
            profiles: syncProfiles ? profiles : [],
            activeProfileId: activeProfileId,
            chains: syncChains ? allChains : [],
            appFlowRules: syncAppFlow ? Array(savedAppFlowRules.values).sorted { $0.bundlePath < $1.bundlePath } : [],
            profileYAMLs: yamls
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(bundle)
    }

    @discardableResult
    func restoreBackupData(_ data: Data, strategy: BackupRestoreStrategy) -> Bool {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let bundle: AppBackupBundle
        if let decoded = try? decoder.decode(AppBackupBundle.self, from: data) {
            bundle = decoded
        } else if let legacy = try? decoder.decode(PersistedStoreSnapshot.self, from: data) {
            bundle = AppBackupBundle(
                version: 1,
                exportedAt: Date(),
                profiles: legacy.profiles,
                activeProfileId: legacy.activeProfileId,
                chains: legacy.chains,
                appFlowRules: legacy.appFlowRules,
                profileYAMLs: [:]
            )
        } else {
            showToast("备份文件格式无效，无法解析", isError: true)
            return false
        }

        switch strategy {
        case .overwrite:
            if syncProfiles && !bundle.profiles.isEmpty {
                for existing in profiles {
                    storage.deleteYAML(for: existing)
                }
                profiles = bundle.profiles
                for profile in profiles {
                    if let yaml = bundle.profileYAMLs[profile.localFileName] {
                        try? storage.saveYAML(yaml, for: profile)
                    }
                }
                if let activeId = bundle.activeProfileId, profiles.contains(where: { $0.id == activeId }) {
                    activeProfileId = activeId
                } else {
                    activeProfileId = profiles.first?.id
                }
            }
            if syncChains {
                allChains = bundle.chains
                chainDrafts.removeAll()
            }
            if syncAppFlow {
                savedAppFlowRules = Dictionary(uniqueKeysWithValues: bundle.appFlowRules.map { ($0.bundlePath, $0) })
                applySavedAppFlowRulesToEntries()
            }

        case .merge:
            if syncProfiles {
                var existingIds = Set(profiles.map(\.id))
                var existingURLs = Set(profiles.filter { $0.sourceType == .url && !$0.url.isEmpty }.map(\.url))
                for incoming in bundle.profiles {
                    let dupURL = incoming.sourceType == .url && !incoming.url.isEmpty && existingURLs.contains(incoming.url)
                    if existingIds.contains(incoming.id) || dupURL {
                        if let yaml = bundle.profileYAMLs[incoming.localFileName],
                           storage.readYAML(for: incoming) == nil {
                            try? storage.saveYAML(yaml, for: incoming)
                        }
                        continue
                    }
                    profiles.append(incoming)
                    existingIds.insert(incoming.id)
                    if incoming.sourceType == .url && !incoming.url.isEmpty {
                        existingURLs.insert(incoming.url)
                    }
                    if let yaml = bundle.profileYAMLs[incoming.localFileName] {
                        try? storage.saveYAML(yaml, for: incoming)
                    }
                }
                if activeProfileId == nil {
                    activeProfileId = bundle.activeProfileId ?? profiles.first?.id
                }
            }
            if syncChains {
                var existingChainIds = Set(allChains.map(\.id))
                for ch in bundle.chains where !existingChainIds.contains(ch.id) {
                    allChains.append(ch)
                    existingChainIds.insert(ch.id)
                }
            }
            if syncAppFlow {
                for rule in bundle.appFlowRules {
                    savedAppFlowRules[rule.bundlePath] = rule
                }
                applySavedAppFlowRulesToEntries()
            }
        }

        saveStoreToDisk()
        rebuildActiveProfileGraph()
        syncAppFlowRulesToCore()
        return true
    }

    private func applySavedAppFlowRulesToEntries() {
        for idx in appFlowEntries.indices {
            let path = appFlowEntries[idx].bundlePath
            if let saved = savedAppFlowRules[path] {
                appFlowEntries[idx].targetEgress = saved.targetEgress
                appFlowEntries[idx].isEnabled = saved.isEnabled
            } else {
                appFlowEntries[idx].isEnabled = false
            }
        }
    }

    func exportLocalBackupPanel() {
        guard let data = buildBackupBundleData() else {
            showToast("序列化备份数据失败", isError: true)
            return
        }
        let panel = NSSavePanel()
        panel.title = "导出 QuanClash 本地备份"
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd-HHmm"
        panel.nameFieldStringValue = "QuanClash-Backup-\(fmt.string(from: Date())).json"
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            showToast("已导出本地备份：\(url.lastPathComponent)")
        } catch {
            showToast("导出备份失败：\(error.localizedDescription)", isError: true)
        }
    }

    func importLocalBackupPanel() {
        let panel = NSOpenPanel()
        panel.title = "导入 QuanClash 本地备份"
        panel.allowedContentTypes = [.json]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let data = try Data(contentsOf: url)
            if restoreBackupData(data, strategy: restoreStrategy) {
                showToast("已按「\(restoreStrategy.title)」模式恢复本地备份")
            }
        } catch {
            showToast("读取备份文件失败：\(error.localizedDescription)", isError: true)
        }
    }

    func syncWebDAVUpload() async -> Bool {
        guard !webDAVURL.isEmpty else {
            showToast("请先配置 WebDAV 地址", isError: true)
            return false
        }
        isSyncingWebDAV = true
        defer { isSyncingWebDAV = false }
        guard let body = buildBackupBundleData() else {
            showToast("序列化同步数据失败", isError: true)
            return false
        }
        let targetURL = webDAVURL.hasSuffix("/") ? "\(webDAVURL)quanclash-sync.json" : "\(webDAVURL)/quanclash-sync.json"
        let activePort: Int? = (coreConnected && coreHasActiveConfig && isServiceRunning) ? mixedPort : nil
        let res = await NetworkDiagnostics.webDAVRequest(
            method: "PUT",
            urlString: targetURL,
            username: webDAVUsername,
            password: webDAVPassword,
            body: body,
            proxyPort: activePort
        )
        if let code = res.statusCode, (200...299).contains(code) {
            let fmt = DateFormatter()
            fmt.dateFormat = "MM-dd HH:mm"
            lastSyncLabel = "已上传 \(fmt.string(from: Date()))"
            persistPreferences()
            showToast("已成功上传配置快照至 WebDAV")
            return true
        }
        showToast("上传失败：\(res.error ?? "HTTP \(res.statusCode ?? 0)")", isError: true)
        return false
    }

    func syncWebDAVDownload() async -> Bool {
        guard !webDAVURL.isEmpty else {
            showToast("请先配置 WebDAV 地址", isError: true)
            return false
        }
        isSyncingWebDAV = true
        defer { isSyncingWebDAV = false }
        let targetURL = webDAVURL.hasSuffix("/") ? "\(webDAVURL)quanclash-sync.json" : "\(webDAVURL)/quanclash-sync.json"
        let activePort: Int? = (coreConnected && coreHasActiveConfig && isServiceRunning) ? mixedPort : nil
        let res = await NetworkDiagnostics.webDAVRequest(
            method: "GET",
            urlString: targetURL,
            username: webDAVUsername,
            password: webDAVPassword,
            proxyPort: activePort
        )
        if let code = res.statusCode, (200...299).contains(code), let data = res.data, !data.isEmpty {
            if restoreBackupData(data, strategy: restoreStrategy) {
                let fmt = DateFormatter()
                fmt.dateFormat = "MM-dd HH:mm"
                lastSyncLabel = "已恢复 \(fmt.string(from: Date()))"
                persistPreferences()
                showToast("已从 WebDAV 按「\(restoreStrategy.title)」模式恢复")
                return true
            }
            return false
        }
        showToast("拉取失败：\(res.error ?? "HTTP \(res.statusCode ?? 0)")", isError: true)
        return false
    }

    func refreshIntranetIPAndCopy() {
        intranetIP = NetworkDiagnostics.intranetIPv4() ?? "未连接局域网"
        if intranetIP != "未连接局域网" {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(intranetIP, forType: .string)
            showToast("已复制内网 IP：\(intranetIP)")
        } else {
            showToast("未检测到活跃局域网接口", isError: true)
        }
    }

    // MARK: - Connections & AppFlow

    func closeConnection(id: String) {
        if let removed = connections.first(where: { $0.id == id }) {
            connections.removeAll { $0.id == id }
            if selectedConnectionID == id {
                selectedConnectionID = connections.first?.id
            }
            if coreConnected {
                Task { _ = try? await ipc.invoke(method: .closeConnection, data: id) }
            }
            showToast("已断开 \(removed.host)")
        }
    }

    func closeAllIdleConnections() {
        if coreConnected {
            Task { _ = try? await ipc.invoke(method: .closeConnections) }
        }
        connections.removeAll()
        selectedConnectionID = nil
        showToast("已清理活跃连接")
    }

    func bindAppFlow(appIndex: Int, target: String) {
        guard appFlowEntries.indices.contains(appIndex) else { return }
        appFlowEntries[appIndex].targetEgress = target
        appFlowEntries[appIndex].isEnabled = true
        persistAppFlowEntry(appFlowEntries[appIndex])
        syncAppFlowRulesToCore()
        showToast("\(appFlowEntries[appIndex].name) → \(target)")
    }

    func toggleAppFlow(appIndex: Int) {
        guard appFlowEntries.indices.contains(appIndex) else { return }
        appFlowEntries[appIndex].isEnabled.toggle()
        persistAppFlowEntry(appFlowEntries[appIndex])
        syncAppFlowRulesToCore()
        let entry = appFlowEntries[appIndex]
        showToast("\(entry.name) 分流已\(entry.isEnabled ? "启用" : "暂停")")
    }

    private func persistAppFlowEntry(_ entry: AppFlowEntry) {
        savedAppFlowRules[entry.bundlePath] = SavedAppFlowRule(
            bundlePath: entry.bundlePath,
            targetEgress: entry.targetEgress,
            isEnabled: entry.isEnabled
        )
        saveStoreToDisk()
    }

    // MARK: - Private Core Sync & Loops

    private func pushCoreUpdateConfig() {
        Task {
            _ = await pushCoreUpdateConfigAsync()
        }
    }

    /// Pushes runtime overrides (`tun`, `mixed-port`, `mode`, `unified-delay`) to `QuanClashCore`
    /// and returns any Go error string if the core rejected the update.
    @discardableResult
    private func pushCoreUpdateConfigAsync() async -> String? {
        // `core/common.go:updateConfig` dereferences `currentConfig.General`, so only call after `setupConfig`.
        guard coreConnected, coreHasActiveConfig else { return nil }
        let params = CoreUpdateParams(
            tun: CoreTunSchema(
                enable: tunEnabled,
                device: "",
                stack: tunStack.rawValue,
                dnsHijack: autoManageDNS ? ["any:53", "tcp://any:53"] : [],
                autoRoute: true,
                routeAddress: []
            ),
            allowLan: false,
            mixedPort: mixedPort,
            mode: outboundMode.rawValue,
            unifiedDelay: true
        )
        do {
            let raw = try await ipc.invokeJSONString(method: .updateConfig, encodable: params, timeoutSeconds: 10.0)
            if let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
               let errMsg = outer["data"] as? String, !errMsg.isEmpty {
                coreErrorMessage = errMsg
                return errMsg
            }
            return nil
        } catch {
            coreErrorMessage = error.localizedDescription
            return error.localizedDescription
        }
    }

    private func syncAppFlowRulesToCore() {
        guard coreConnected, coreHasActiveConfig else { return }
        let enabledEntries = appFlowEntries.filter { $0.isEnabled }
        let specs = enabledEntries.map { entry in
            CoreAppFlowRuleSpec(
                sessionId: entry.id,
                appName: entry.name,
                bundlePath: entry.bundlePath,
                executablePath: entry.executablePath,
                targetProxy: entry.targetEgress,
                includeChildren: true,
                enabled: entry.isEnabled
            )
        }
        let req = CoreSetAppFlowRulesRequest(rules: specs)
        Task {
            if let data = try? JSONEncoder().encode(req),
               let obj = try? JSONSerialization.jsonObject(with: data) {
                _ = try? await ipc.invoke(method: .setAppFlowRules, data: obj)
            }
        }
    }

    private func loadRealMacAppsAsync() {
        Task.detached(priority: .utility) {
            let discovered = MacAppDiscovery.shared.discoverInstalledApps(limit: 28)
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.appFlowEntries = discovered.map { entry in
                    var merged = entry
                    if let saved = self.savedAppFlowRules[entry.bundlePath] {
                        merged.targetEgress = saved.targetEgress
                        merged.isEnabled = saved.isEnabled
                    }
                    return merged
                }
                self.syncAppFlowRulesToCore()
            }
        }
    }

    func setMainWindowVisible(_ visible: Bool) {
        guard isMainWindowVisible != visible else { return }
        isMainWindowVisible = visible
        if visible && coreConnected && isServiceRunning {
            if let startedAt = serviceStartedAt {
                uptimeSeconds = max(uptimeSeconds, Int(Date().timeIntervalSince(startedAt)))
            }
            Task { [weak self] in
                guard let self else { return }
                await self.pollRealCoreMetrics(fullDetail: true)
            }
        }
    }

    func setMenuPopoverOpen(_ open: Bool) {
        guard isMenuPopoverOpen != open else { return }
        isMenuPopoverOpen = open
        if open && coreConnected && isServiceRunning {
            Task { [weak self] in
                guard let self else { return }
                await self.pollRealCoreMetrics(fullDetail: false)
            }
        }
    }

    private func startTelemetryLoop() {
        telemetryTask?.cancel()
        telemetryTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard let self else { return }
                if self.coreConnected && self.isServiceRunning {
                    if self.serviceStartedAt == nil {
                        self.serviceStartedAt = Date().addingTimeInterval(-TimeInterval(self.uptimeSeconds))
                    }
                    let uiActive = self.isMainWindowVisible || self.isMenuPopoverOpen
                    if self.isMainWindowVisible, let startedAt = self.serviceStartedAt {
                        self.uptimeSeconds = max(0, Int(Date().timeIntervalSince(startedAt)))
                    }
                    self.telemetryTick += 1
                    await self.pollRealCoreMetrics(fullDetail: uiActive)
                } else {
                    self.serviceStartedAt = nil
                    if self.isMainWindowVisible {
                        let nextMem = NetworkDiagnostics.currentProcessMemoryMB()
                        if nextMem != self.memoryMB {
                            self.memoryMB = nextMem
                        }
                    }
                }
            }
        }
    }

    private func pollRealCoreMetrics(fullDetail: Bool) async {
        if let raw = try? await ipc.invoke(method: .getTraffic, data: false),
           let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
           let str = outer["data"] as? String,
           let strData = str.data(using: .utf8),
           let reading = try? telemetryDecoder.decode(CoreTrafficReading.self, from: strData) {
            let nextDown = Double(max(0, reading.down))
            let nextUp = Double(max(0, reading.up))
            if nextDown != currentDownloadBps {
                currentDownloadBps = nextDown
            }
            if nextUp != currentUploadBps {
                currentUploadBps = nextUp
            }
            if isMainWindowVisible {
                var next = speedSamples
                next.append(SpeedSample(
                    timestamp: telemetryTimeFormatter.string(from: Date()),
                    downloadBytesPerSec: nextDown,
                    uploadBytesPerSec: nextUp
                ))
                if next.count > 24 { next.removeFirst() }
                speedSamples = next
            }
        }

        guard fullDetail else { return }

        if isMainWindowVisible,
           let rawTotal = try? await ipc.invoke(method: .getTotalTraffic, data: false),
           let outer = try? JSONSerialization.jsonObject(with: rawTotal) as? [String: Any],
           let str = outer["data"] as? String,
           let strData = str.data(using: .utf8),
           let total = try? telemetryDecoder.decode(CoreTrafficReading.self, from: strData) {
            let nextDl = max(0, total.down)
            let nextUl = max(0, total.up)
            if nextDl != sessionDownloadBytes { sessionDownloadBytes = nextDl }
            if nextUl != sessionUploadBytes { sessionUploadBytes = nextUl }
        }
        if isMainWindowVisible && (telemetryTick % 2 == 0 || memoryMB == 0),
           let rawMem = try? await ipc.invoke(method: .getMemory),
           let outer = try? JSONSerialization.jsonObject(with: rawMem) as? [String: Any],
           let memStr = outer["data"] as? String,
           let bytes = Double(memStr) {
            let nextMem = ((bytes / (1024.0 * 1024.0)) * 10).rounded() / 10
            if nextMem != memoryMB {
                memoryMB = nextMem
            }
        }

        if isMainWindowVisible {
            if currentPage == .connections {
                await pollRealConnections()
            } else if currentPage == .appflow && telemetryTick % 2 == 0 {
                await pollRealAppFlowStats()
            }
        }
    }

    private func pollRealConnections() async {
        guard let raw = try? await ipc.invoke(method: .getConnections, timeoutSeconds: 4.0),
              let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              let str = outer["data"] as? String,
              let strData = str.data(using: .utf8),
              let snap = try? JSONDecoder().decode(CoreConnectionsSnapshot.self, from: strData) else {
            return
        }

        let palette = ["#6C5CE7", "#007AFF", "#0EA5E9", "#10B981", "#F97316", "#EC4899"]
        let chainNames = Set(chainsForActiveProfile.map(\.groupName))
        let chainExitNames = Set(chainsForActiveProfile.flatMap { ch in
            ch.exitNodes.flatMap { [ch.exitCopyName(for: $0), ch.exitDirectCopyName(for: $0)] }
        })

        let mapped: [ActiveConnectionItem] = (snap.connections ?? []).map { rec in
            let meta = rec.metadata
            let host: String = {
                if let h = meta?.host, !h.isEmpty { return h }
                if let s = meta?.sniffHost, !s.isEmpty { return s }
                if let ip = meta?.destinationIP, !ip.isEmpty { return ip }
                return "unknown"
            }()
            let procName: String = {
                if let p = meta?.process, !p.isEmpty { return p }
                if let path = meta?.processPath, !path.isEmpty {
                    return URL(fileURLWithPath: path).lastPathComponent
                }
                return meta?.type ?? "System"
            }()
            let ruleStr: String = {
                let r = rec.rule ?? "MATCH"
                if let payload = rec.rulePayload, !payload.isEmpty {
                    return "\(r)(\(payload))"
                }
                return r
            }()
            let chains = rec.chains ?? []
            let egress = chains.first ?? "DIRECT"
            let isChain = chains.contains { chainNames.contains($0) || chainExitNames.contains($0) || $0 == chainAggregateGroupName }
            let dstIP = meta?.destinationIP ?? ""
            let dstPort = meta?.destinationPort ?? ""
            let remoteAddr = dstIP.isEmpty ? (meta?.remoteDestination ?? host) : (dstPort.isEmpty ? dstIP : "\(dstIP):\(dstPort)")
            let netProto = [meta?.network?.uppercased(), meta?.type].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")

            return ActiveConnectionItem(
                id: rec.id,
                host: host,
                processName: procName,
                monogram: String(procName.prefix(2)),
                accentHex: palette[abs(procName.hashValue) % palette.count],
                matchedRule: ruleStr,
                egress: egress,
                isChain: isChain,
                downloadLabel: ByteFormatter.string(bytes: rec.download ?? 0),
                uploadLabel: ByteFormatter.string(bytes: rec.upload ?? 0),
                latencyMs: nil,
                remoteAddress: remoteAddr,
                protocolLabel: netProto.isEmpty ? "TCP" : netProto
            )
        }
        connections = mapped
    }

    private func pollRealAppFlowStats() async {
        guard let raw = try? await ipc.invoke(method: .getAppFlowRules, timeoutSeconds: 4.0),
              let outer = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              let dataObj = outer["data"] as? [String: Any],
              let dataBytes = try? JSONSerialization.data(withJSONObject: dataObj),
              let snap = try? JSONDecoder().decode(CoreAppFlowRulesSnapshot.self, from: dataBytes),
              let rules = snap.rules else {
            return
        }
        let statsById = Dictionary(uniqueKeysWithValues: rules.map { ($0.sessionId, $0) })
        for idx in appFlowEntries.indices {
            if let st = statsById[appFlowEntries[idx].id] {
                let total = Int(st.matchedTcpCount + st.matchedUdpCount)
                appFlowEntries[idx].activeConnections = total
                appFlowEntries[idx].trafficLabel = "\(total) 连接"
            }
        }
    }

    private func updateLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {}
        }
    }

    private func persistPreferences() {
        guard !isLoadingPreferences else { return }
        defaults.set(themeMode.rawValue, forKey: "qc.themeMode")
        defaults.set(accentPreset.rawValue, forKey: "qc.accentPreset")
        if let customAccentHex {
            defaults.set(customAccentHex, forKey: "qc.customAccentHex")
        } else {
            defaults.removeObject(forKey: "qc.customAccentHex")
        }
        defaults.set(enableVisionProDepth, forKey: "qc.vpDepth")
        defaults.set(silentLaunch, forKey: "qc.silentLaunch")
        defaults.set(minimizeToMenuBarOnClose, forKey: "qc.minimizeToMenuBarOnClose")
        defaults.set(autoCheckUpdate, forKey: "qc.autoCheckUpdate")
        defaults.set(mixedPort, forKey: "qc.mixedPort")
        defaults.set(bypassDomains, forKey: "qc.bypassDomains")
        defaults.set(outboundMode.rawValue, forKey: "qc.outboundMode")
        defaults.set(tunEnabled, forKey: "qc.tunEnabled")
        defaults.set(tunStack.rawValue, forKey: "qc.tunStack")
        defaults.set(autoManageDNS, forKey: "qc.autoManageDNS")
        defaults.set(dnsSecurityMode.rawValue, forKey: "qc.dnsSecurityMode")
        defaults.set(restoreStrategy.rawValue, forKey: "qc.restoreStrategy")
        defaults.set(coreEngine.rawValue, forKey: "qc.coreEngine")
        defaults.set(customCorePaths, forKey: "qc.customCorePaths")
        defaults.set(webDAVURL, forKey: "qc.webDAVURL")
        defaults.set(webDAVUsername, forKey: "qc.webDAVUsername")
        defaults.set(webDAVPassword, forKey: "qc.webDAVPassword")
        defaults.set(lastSyncLabel, forKey: "qc.lastSyncLabel")
        defaults.set(recentNodeNames, forKey: "qc.recentNodeNames")
        if let coreBinaryPath {
            defaults.set(coreBinaryPath, forKey: "qc.coreBinaryPath")
        }
    }

    private func loadPreferences() {
        isLoadingPreferences = true
        defer { isLoadingPreferences = false }

        if let raw = defaults.string(forKey: "qc.themeMode"), let m = AppThemeMode(rawValue: raw) {
            themeMode = m
        }
        if let raw = defaults.string(forKey: "qc.accentPreset"), let a = AccentPreset(rawValue: raw) {
            accentPreset = a
        }
        if let savedHex = defaults.string(forKey: "qc.customAccentHex"),
           let norm = ColorHexCodec.normalizeHex(savedHex) {
            customAccentHex = norm
        }
        if defaults.object(forKey: "qc.vpDepth") != nil {
            enableVisionProDepth = defaults.bool(forKey: "qc.vpDepth")
        }
        if defaults.object(forKey: "qc.silentLaunch") != nil {
            silentLaunch = defaults.bool(forKey: "qc.silentLaunch")
        }
        if defaults.object(forKey: "qc.minimizeToMenuBarOnClose") != nil {
            minimizeToMenuBarOnClose = defaults.bool(forKey: "qc.minimizeToMenuBarOnClose")
        }
        if defaults.object(forKey: "qc.autoCheckUpdate") != nil {
            autoCheckUpdate = defaults.bool(forKey: "qc.autoCheckUpdate")
        }
        let savedPort = defaults.integer(forKey: "qc.mixedPort")
        if savedPort >= 1024 && savedPort <= 65535 {
            mixedPort = savedPort
        }
        if let savedBypass = defaults.stringArray(forKey: "qc.bypassDomains"), !savedBypass.isEmpty {
            bypassDomains = savedBypass
        }
        if let raw = defaults.string(forKey: "qc.outboundMode"), let mode = OutboundMode(rawValue: raw) {
            outboundMode = mode
        }
        if defaults.object(forKey: "qc.tunEnabled") != nil {
            tunEnabled = defaults.bool(forKey: "qc.tunEnabled")
        }
        if let raw = defaults.string(forKey: "qc.tunStack"), let st = TunStackMode(rawValue: raw) {
            tunStack = st
        }
        if defaults.object(forKey: "qc.autoManageDNS") != nil {
            autoManageDNS = defaults.bool(forKey: "qc.autoManageDNS")
        }
        if let raw = defaults.string(forKey: "qc.dnsSecurityMode"), let dns = DNSSecurityMode(rawValue: raw) {
            dnsSecurityMode = dns
        }
        if let raw = defaults.string(forKey: "qc.restoreStrategy"), let strat = BackupRestoreStrategy(rawValue: raw) {
            restoreStrategy = strat
        }
        if CoreEngineKind.showExperimentalEngineSwitcher,
           let raw = defaults.string(forKey: "qc.coreEngine"),
           let eng = CoreEngineKind(persistedRawValue: raw) {
            coreEngine = eng
        } else {
            coreEngine = .mihomo
        }
        if let savedMap = defaults.dictionary(forKey: "qc.customCorePaths") as? [String: String] {
            customCorePaths = savedMap
        }
        if let savedDAV = defaults.string(forKey: "qc.webDAVURL") {
            webDAVURL = savedDAV
        }
        if let savedUser = defaults.string(forKey: "qc.webDAVUsername") {
            webDAVUsername = savedUser
        }
        if let savedPass = defaults.string(forKey: "qc.webDAVPassword") {
            webDAVPassword = savedPass
        }
        if let savedSync = defaults.string(forKey: "qc.lastSyncLabel"), !savedSync.isEmpty {
            lastSyncLabel = savedSync
        }
        if let savedRecent = defaults.stringArray(forKey: "qc.recentNodeNames") {
            recentNodeNames = savedRecent
        }
        coreBinaryPath = defaults.string(forKey: "qc.coreBinaryPath")
    }

    // MARK: - Smart Routing Management

    var allRoutingPacks: [RoutingPack] {
        officialRoutingPacks + communityRoutingPacks + customRoutingPacks + autoDiscoveredRoutingPacks
    }

    var activeRoutingPack: RoutingPack? {
        allRoutingPacks.first(where: { $0.id == activeRoutingPackId })
    }

    var activeRoutingPackDisplayName: String {
        if activeRoutingPackId == followSubscriptionRoutingPackId {
            return "跟随订阅原规则"
        }
        return activeRoutingPack?.name ?? activeRoutingPackId
    }

    private func loadSmartRoutingAndMcp() {
        if let manifest = SmartRoutingEngine.loadBundledManifest() {
            officialRoutingPacks = manifest.officialPacks
            communityRoutingPacks = manifest.communityPacks
            routingManifestUrls = manifest.manifestUrls
        }
        if let data = defaults.data(forKey: "qc.smartRouting"),
           let saved = try? JSONDecoder().decode(PersistedSmartRoutingState.self, from: data) {
            activeRoutingPackId = saved.activePackId
            customRoutingPacks = saved.customPacks
        }
        if let data = defaults.data(forKey: "qc.mcpConfig"),
           let saved = try? JSONDecoder().decode(McpConfig.self, from: data) {
            mcpConfig = saved
        }
        mcpServer.onAudit = { [weak self] entry in
            Task { @MainActor in
                guard let self else { return }
                self.mcpAuditLogs.insert(entry, at: 0)
                if self.mcpAuditLogs.count > 100 {
                    self.mcpAuditLogs.removeLast(self.mcpAuditLogs.count - 100)
                }
            }
        }
        mcpServer.toolHandler = { [weak self] name, args in
            guard let self else {
                return .failure(.init(message: "AppState unavailable", status: "error"))
            }
            return self.handleMcpToolCall(name: name, args: args)
        }
    }

    private func persistSmartRouting() {
        let payload = PersistedSmartRoutingState(
            activePackId: activeRoutingPackId,
            customPacks: customRoutingPacks,
            lastSyncedAt: Date()
        )
        if let data = try? JSONEncoder().encode(payload) {
            defaults.set(data, forKey: "qc.smartRouting")
        }
    }

    func refreshAutoDiscoveredRoutingPacks() {
        var found: [RoutingPack] = []
        for prof in profiles {
            guard let yaml = storage.readYAML(for: prof) else { continue }
            let parsed = ClashConfigParser.parse(yaml: yaml)
            if let pack = SmartRoutingEngine.discoverPack(profileId: prof.id, label: prof.displayName, parsed: parsed) {
                found.append(pack)
            }
        }
        autoDiscoveredRoutingPacks = found
    }

    func activateRoutingPack(_ packId: String) {
        activeRoutingPackId = packId
        smartRoutingError = nil
        persistSmartRouting()
        rebuildActiveProfileGraph(preferSmartRoutingTab: packId != followSubscriptionRoutingPackId)
        let name = packId == followSubscriptionRoutingPackId
            ? "跟随当前订阅原规则"
            : (allRoutingPacks.first(where: { $0.id == packId })?.name ?? packId)
        showToast("已启用路由方案：\(name)")
    }

    @discardableResult
    func forkRoutingPack(_ source: RoutingPack, customName: String? = nil) -> RoutingPack {
        let forked = SmartRoutingEngine.fork(source, customName: customName)
        customRoutingPacks.append(forked)
        persistSmartRouting()
        return forked
    }

    func saveCustomRoutingPack(_ pack: RoutingPack) {
        if let idx = customRoutingPacks.firstIndex(where: { $0.id == pack.id }) {
            customRoutingPacks[idx] = pack
        } else {
            customRoutingPacks.append(pack)
        }
        persistSmartRouting()
        if activeRoutingPackId == pack.id {
            rebuildActiveProfileGraph()
        }
        showToast("已保存：\(pack.name)")
    }

    func deleteCustomRoutingPack(_ packId: String) {
        customRoutingPacks.removeAll { $0.id == packId }
        if activeRoutingPackId == packId {
            activeRoutingPackId = followSubscriptionRoutingPackId
            rebuildActiveProfileGraph()
        }
        persistSmartRouting()
    }

    func syncRoutingManifestFromGitHub() async {
        guard !isSyncingRoutingManifest else { return }
        isSyncingRoutingManifest = true
        smartRoutingError = nil
        defer { isSyncingRoutingManifest = false }
        for rawURL in routingManifestUrls {
            guard let url = URL(string: rawURL) else { continue }
            var req = URLRequest(url: url, timeoutInterval: 12)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            if let (data, resp) = try? await URLSession.shared.data(for: req),
               let http = resp as? HTTPURLResponse, http.statusCode == 200,
               let manifest = try? JSONDecoder().decode(RoutingManifest.self, from: data) {
                officialRoutingPacks = manifest.officialPacks
                communityRoutingPacks = manifest.communityPacks
                if !manifest.manifestUrls.isEmpty {
                    routingManifestUrls = manifest.manifestUrls
                }
                refreshAutoDiscoveredRoutingPacks()
                persistSmartRouting()
                showToast("已从 GitHub 同步最新规则目录")
                return
            }
        }
        refreshAutoDiscoveredRoutingPacks()
        smartRoutingError = "无法连接 GitHub 规则目录，已保留本地离线快照"
    }

    func addGitHubRoutingPack(name: String, url: String) async {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var rules: [String] = []
        if let parsedURL = URL(string: trimmed),
           let (data, resp) = try? await URLSession.shared.data(from: parsedURL),
           let http = resp as? HTTPURLResponse, http.statusCode == 200,
           let text = String(data: data, encoding: .utf8) {
            rules = SmartRoutingEngine.extractRulesFromText(text)
        }
        let pack = RoutingPack(
            id: "gh-\(UUID().uuidString)",
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "GitHub 规则订阅" : name.trimmingCharacters(in: .whitespacesAndNewlines),
            description: rules.isEmpty ? "外部规则订阅 · 待同步或 Geo 兜底" : "外部规则订阅 · \(rules.count) 条规则",
            source: .githubUrl,
            tier: "custom",
            upstreamUrl: trimmed,
            bypassLocalLoopback: true,
            fallbackRole: .autoCleanExit,
            rawRules: rules
        )
        customRoutingPacks.append(pack)
        persistSmartRouting()
        showToast("已添加：\(pack.name)")
    }

    // MARK: - Local MCP Server Management

    private func persistMcpConfig() {
        if let data = try? JSONEncoder().encode(mcpConfig) {
            defaults.set(data, forKey: "qc.mcpConfig")
        }
    }

    func setMcpEnabled(_ enabled: Bool) {
        mcpConfig.enabled = enabled
        persistMcpConfig()
        if enabled {
            startMcpServerIfEnabled()
        } else {
            mcpServer.stop()
            mcpRunning = false
            mcpBoundPort = 0
            mcpLastError = nil
        }
    }

    func setMcpAllowWrite(_ allow: Bool) {
        mcpConfig.allowWrite = allow
        persistMcpConfig()
        mcpServer.updateSecurity(token: mcpConfig.token, allowWrite: allow)
    }

    func regenerateMcpToken() {
        mcpConfig.token = McpConfig.generateToken()
        persistMcpConfig()
        mcpServer.updateSecurity(token: mcpConfig.token, allowWrite: mcpConfig.allowWrite)
        showToast("已重置 MCP Bearer Token")
    }

    func copyMcpClientConfig() {
        let port = mcpRunning ? mcpBoundPort : mcpConfig.port
        let json = mcpConfig.clientConfigJSON(activePort: port)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(json, forType: .string)
        showToast("已复制 MCP 接入配置 JSON")
    }

    private func startMcpServerIfEnabled() {
        guard mcpConfig.enabled else { return }
        do {
            try mcpServer.start(port: mcpConfig.port, token: mcpConfig.token, allowWrite: mcpConfig.allowWrite)
            mcpRunning = true
            mcpBoundPort = mcpServer.boundPort
            mcpLastError = nil
        } catch {
            mcpRunning = false
            mcpBoundPort = 0
            mcpLastError = error.localizedDescription
        }
    }

    private func handleMcpToolCall(name: String, args: [String: Any]) -> Result<[String: Any], QuanClashMcpServer.McpToolCallError> {
        switch name {
        case "quanclash_get_status":
            return .success([
                "engine": coreEngine.rawValue,
                "version": coreVersion,
                "connected": coreConnected,
                "mode": outboundMode.rawValue,
                "mixedPort": mixedPort,
                "tunEnabled": tunEnabled,
                "memoryMB": memoryMB,
                "activeProfileName": activeProfile?.displayName ?? "",
                "activeRoutingPackId": activeRoutingPackId
            ])

        case "quanclash_list_proxies":
            let items: [[String: Any]] = proxyGroups.map { g in
                let cur = g.now ?? ""
                return [
                    "name": g.name,
                    "type": g.type.rawValue,
                    "now": cur,
                    "memberCount": g.memberNames.count,
                    "delayMs": nodeDelays[cur] ?? -1
                ]
            }
            return .success(["groups": items])

        case "quanclash_list_chains":
            let autoItems: [[String: Any]] = discoveredSubscriptionChains.map { c in
                [
                    "id": c.id,
                    "name": c.name,
                    "entryGroup": c.entryGroupName,
                    "exitGroup": c.exitGroupName,
                    "entryCount": c.entryMemberCount,
                    "exitCount": c.exitMemberCount,
                    "exitRequiresDialer": c.exitRequiresDialer,
                    "dualExitRuleCount": c.dualExitRuleCount
                ]
            }
            let customItems: [[String: Any]] = chainsForActiveProfile.map { c in
                [
                    "id": c.id.uuidString,
                    "name": c.groupName,
                    "enabled": c.enabled,
                    "entryMembers": c.entryNodes,
                    "exitMembers": c.exitNodes,
                    "failurePolicy": c.failurePolicy.rawValue
                ]
            }
            return .success([
                "discoveredSubscriptionChains": autoItems,
                "customChains": customItems
            ])

        case "quanclash_list_routing_packs":
            return .success([
                "activePackId": activeRoutingPackId,
                "official": officialRoutingPacks.map { ["id": $0.id, "name": $0.name, "tier": $0.tier] },
                "community": communityRoutingPacks.map { ["id": $0.id, "name": $0.name, "tier": $0.tier, "repo": $0.repo ?? ""] },
                "custom": customRoutingPacks.map { ["id": $0.id, "name": $0.name, "source": $0.source.rawValue] },
                "autoDiscovered": autoDiscoveredRoutingPacks.map {
                    ["id": $0.id, "name": $0.name, "hasDualExitWarning": $0.hasDualExitWarning, "dualExitCount": $0.dualExitCount]
                }
            ])

        case "quanclash_get_diagnostics":
            let maxSplit = discoveredSubscriptionChains.map(\.dualExitRuleCount).max() ?? 0
            return .success([
                "dnsSecurityMode": dnsSecurityMode.rawValue,
                "dualExitRuleCount": maxSplit,
                "coreConnected": coreConnected,
                "coreError": coreErrorMessage ?? ""
            ])

        case "quanclash_list_connections":
            let q = ((args["query"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let limit = max(1, min(100, (args["limit"] as? Int) ?? 50))
            let filtered = connections.filter { c in
                if q.isEmpty { return true }
                return c.host.lowercased().contains(q) || c.processName.lowercased().contains(q)
            }.prefix(limit)
            return .success([
                "count": connections.count,
                "connections": filtered.map {
                    [
                        "host": $0.host,
                        "process": $0.processName,
                        "protocol": $0.protocolLabel,
                        "rule": $0.matchedRule,
                        "egress": $0.egress,
                        "isChain": $0.isChain
                    ]
                }
            ])

        case "quanclash_test_delay":
            guard let proxyName = (args["proxyName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !proxyName.isEmpty else {
                return .failure(.init(message: "proxyName is required", status: "error"))
            }
            DispatchQueue.main.async { [weak self] in
                self?.delayTestSingleNode(proxyName)
            }
            return .success(["proxyName": proxyName, "delayMs": nodeDelays[proxyName] ?? 0, "status": "triggered"])

        case "quanclash_switch_proxy":
            guard let groupName = (args["groupName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let proxyName = (args["proxyName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !groupName.isEmpty, !proxyName.isEmpty else {
                return .failure(.init(message: "groupName and proxyName are required", status: "error"))
            }
            DispatchQueue.main.async { [weak self] in
                self?.selectProxy(groupName: groupName, nodeName: proxyName)
            }
            return .success(["ok": true, "groupName": groupName, "proxyName": proxyName])

        case "quanclash_switch_mode":
            guard let rawMode = (args["mode"] as? String)?.lowercased(),
                  let mode = OutboundMode(rawValue: rawMode) else {
                return .failure(.init(message: "mode must be rule, global, or direct", status: "error"))
            }
            DispatchQueue.main.async { [weak self] in
                self?.setOutboundMode(mode)
            }
            return .success(["ok": true, "mode": rawMode])

        case "quanclash_activate_routing_pack":
            guard let packId = (args["packId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !packId.isEmpty else {
                return .failure(.init(message: "packId is required", status: "error"))
            }
            DispatchQueue.main.async { [weak self] in
                self?.activateRoutingPack(packId)
            }
            return .success(["ok": true, "activePackId": packId])

        case "quanclash_add_custom_rule":
            guard let rule = (args["rule"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !rule.isEmpty, rule.contains(",") else {
                return .failure(.init(message: "valid rule string is required", status: "error"))
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if let idx = self.customRoutingPacks.firstIndex(where: { $0.id == self.activeRoutingPackId }) {
                    self.customRoutingPacks[idx].rawRules.insert(rule, at: 0)
                    self.persistSmartRouting()
                    self.rebuildActiveProfileGraph()
                } else {
                    let base = self.allRoutingPacks.first(where: { $0.id == self.activeRoutingPackId })
                        ?? self.officialRoutingPacks.first
                        ?? RoutingPack(id: "mcp-base", name: "MCP 自定义规则", source: .custom)
                    var forked = SmartRoutingEngine.fork(base, customName: "\(base.name)（MCP）")
                    forked.rawRules.insert(rule, at: 0)
                    self.customRoutingPacks.append(forked)
                    self.activeRoutingPackId = forked.id
                    self.persistSmartRouting()
                    self.rebuildActiveProfileGraph()
                }
            }
            return .success(["ok": true, "rule": rule])

        case "quanclash_switch_core":
            guard let raw = (args["engine"] as? String)?.lowercased(),
                  let engine = CoreEngineKind(persistedRawValue: raw) else {
                return .failure(.init(message: "engine must be mihomo or seraph", status: "error"))
            }
            DispatchQueue.main.async { [weak self] in
                self?.selectCoreEngine(engine)
            }
            return .success(["ok": true, "engine": engine.rawValue])

        default:
            return .failure(.init(message: "Unknown tool", status: "error"))
        }
    }
}
