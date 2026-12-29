import AppKit
import Foundation
import SwiftUI
@testable import QuanClash

#if canImport(Testing)
import Testing

@MainActor
@Test func renderPreviewSnapshots() throws {
    guard let outDir = ProcessInfo.processInfo.environment["QUANCLASH_RENDER_PREVIEW_DIR"],
          !outDir.isEmpty else {
        return
    }

    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)

    let outURL = URL(fileURLWithPath: outDir, isDirectory: true)
    try FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)

    let tempStoreURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("quanclash-preview-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: tempStoreURL, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempStoreURL) }

    let storage = ProfileStorage(customBaseDirectory: tempStoreURL)
    let state = AppState(storage: storage, startBackgroundTasks: false)
    populateMockState(state)

    // 1. Dashboard (Light, Indigo)
    state.themeMode = .light
    state.accentPreset = .indigo
    state.customAccentHex = nil
    state.enableVisionProDepth = true
    state.currentPage = .dashboard
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: false,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_dashboard.png")
    )

    // 2. Dual-Hop Proxy Chains Workbench
    state.currentPage = .chains
    state.selectedChainId = state.chainsForActiveProfile.first?.id
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: false,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_chains.png")
    )

    // 3. Frosted Folder Subscriptions (Light, Dark, OLED)
    state.currentPage = .profiles
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: false,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_profiles.png")
    )

    state.themeMode = .dark
    state.accentPreset = .indigo
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: true,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_profiles_dark.png")
    )

    state.themeMode = .oled
    state.accentPreset = .rose
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: true,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_profiles_oled.png")
    )

    // Popped-Out Zoomed Profile Edit Card preview (Light, Indigo)
    state.themeMode = .light
    state.accentPreset = .indigo
    try renderWindow(
        ProfilesView(state: state, initialPopoutProfileId: state.activeProfileId)
            .background(SpatialAmbientCanvas(palette: state.palette)),
        size: NSSize(width: 992, height: 708),
        isDark: false,
        drawTrafficLights: false,
        to: outURL.appendingPathComponent("macos_profiles_edit_popout.png")
    )

    // Fanned + Hovered Middle Card Draw ("选卡被抽取的感觉") preview
    try renderWindow(
        ProfilesView(state: state, initialPreviewHoverSlot: 1)
            .background(SpatialAmbientCanvas(palette: state.palette)),
        size: NSSize(width: 992, height: 708),
        isDark: false,
        drawTrafficLights: false,
        to: outURL.appendingPathComponent("macos_profiles_hover_draw.png")
    )

    // Fanned + Hovered Back Card Draw ("左后卡被抽取") preview
    try renderWindow(
        ProfilesView(state: state, initialPreviewHoverSlot: 0)
            .background(SpatialAmbientCanvas(palette: state.palette)),
        size: NSSize(width: 992, height: 708),
        isDark: false,
        drawTrafficLights: false,
        to: outURL.appendingPathComponent("macos_profiles_hover_back.png")
    )

    // 4. Settings — Light + Indigo
    state.currentPage = .settings
    state.isSettingsExpanded = true
    state.settingsSubPage = .appearance
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: false,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_settings_light.png")
    )

    // 5. Settings — Light + Ocean Blue
    state.accentPreset = .ocean
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: false,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_settings_blue.png")
    )

    // 6. Settings — Dark + Emerald
    state.themeMode = .dark
    state.accentPreset = .emerald
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: true,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_settings_dark.png")
    )

    // 7. Settings — OLED + Rose Pink
    state.themeMode = .oled
    state.accentPreset = .rose
    try renderWindow(
        MainShellView(state: state, onToggleMenuPopover: {}),
        size: NSSize(width: 1220, height: 760),
        isDark: true,
        drawTrafficLights: true,
        to: outURL.appendingPathComponent("macos_settings_oled.png")
    )

    // 8. Menu Bar Popover (Light, Indigo)
    state.themeMode = .light
    state.accentPreset = .indigo
    try renderWindow(
        MenuBarPopoverView(state: state, onOpenMainWindow: {}, onQuit: {})
            .background(Color(hex: "#F6F7FB")),
        size: NSSize(width: 340, height: 420),
        isDark: false,
        drawTrafficLights: false,
        to: outURL.appendingPathComponent("macos_menubar.png")
    )
}

@MainActor
@Test func heroFrostedFolderHitTestingIsPixelAccurate() {
    let palette = ThemePalette(
        mode: .light,
        accent: Color(hex: "#6C5CE7"),
        accentHex: "#6C5CE7",
        spatialDepth: true
    )
    let cards: [FolderProfileCardItem] = [
        FolderProfileCardItem(
            id: "cy2",
            profileId: UUID(),
            title: "cy2",
            rightTag: "剩 78.3% · 187 天",
            leftSubline: "sub",
            progressFraction: 0.22,
            isActive: false,
            isFront: false,
            isUpdating: false,
            tone: ProfileCardTone.tone(at: 1, palette: palette, isActive: false)
        ),
        FolderProfileCardItem(
            id: "fslgy",
            profileId: UUID(),
            title: "fslgy",
            rightTag: "远程订阅 · 30 节点",
            leftSubline: "sub",
            progressFraction: nil,
            isActive: false,
            isFront: false,
            isUpdating: false,
            tone: ProfileCardTone.tone(at: 2, palette: palette, isActive: false)
        ),
        FolderProfileCardItem(
            id: "cy",
            profileId: UUID(),
            title: "cy",
            rightTag: "剩 77.9% · 187 天",
            leftSubline: "446 GB / 1.97 TB",
            progressFraction: 0.22,
            isActive: true,
            isFront: true,
            isUpdating: false,
            tone: ProfileCardTone.tone(at: 0, palette: palette, isActive: true)
        ),
    ]

    let fRect = CGRect(x: 88, y: 132, width: 540, height: 319)
    let sheetSize = HeroFrostedFolderCanvas.sheetSize(for: fRect)

    // 1. Verify exact forward <-> inverse transform round-trip across all fanned cards
    let fannedPoses = HeroFrostedFolderCanvas.computePoses(
        cards: cards,
        in: fRect,
        fanProgress: 1.0,
        hoverPulls: HoverPullVector.target(cards: cards, hoveredCardId: "fslgy"),
        draggedCardId: nil,
        poppedCardId: nil,
        dragPullOffset: .zero
    )
    for pose in fannedPoses {
        let localSample = CGPoint(x: 42.5, y: 27.25)
        let canvasPt = HeroFrostedFolderCanvas.forwardTransformPoint(
            localSample,
            for: pose,
            sheetSize: sheetSize,
            in: fRect
        )
        let recovered = HeroFrostedFolderCanvas.inverseTransformPoint(
            canvasPt,
            for: pose,
            sheetSize: sheetSize,
            in: fRect
        )
        #expect(abs(recovered.x - localSample.x) < 1e-4)
        #expect(abs(recovered.y - localSample.y) < 1e-4)
    }

    // 2. Resting state (fanProgress = 0): top strip hits cy2, middle strip hits fslgy, front body hits cy
    let restingPoses = HeroFrostedFolderCanvas.computePoses(
        cards: cards,
        in: fRect,
        fanProgress: 0.0,
        hoverPulls: .zero,
        draggedCardId: nil,
        poppedCardId: nil,
        dragPullOffset: .zero
    )
    let restCy2Pt = HeroFrostedFolderCanvas.forwardTransformPoint(
        CGPoint(x: sheetSize.width * 0.25, y: 14),
        for: restingPoses[0],
        sheetSize: sheetSize,
        in: fRect
    )
    let restFslgyPt = HeroFrostedFolderCanvas.forwardTransformPoint(
        CGPoint(x: sheetSize.width * 0.25, y: 14),
        for: restingPoses[1],
        sheetSize: sheetSize,
        in: fRect
    )
    let restCyPt = HeroFrostedFolderCanvas.forwardTransformPoint(
        CGPoint(x: sheetSize.width * 0.50, y: 36),
        for: restingPoses[2],
        sheetSize: sheetSize,
        in: fRect
    )
    #expect(HeroFrostedFolderCanvas.hitTestCard(at: restCy2Pt, cards: cards, in: fRect, fanProgress: 0, hoverPulls: .zero)?.id == "cy2")
    #expect(HeroFrostedFolderCanvas.hitTestCard(at: restFslgyPt, cards: cards, in: fRect, fanProgress: 0, hoverPulls: .zero)?.id == "fslgy")
    #expect(HeroFrostedFolderCanvas.hitTestCard(at: restCyPt, cards: cards, in: fRect, fanProgress: 0, hoverPulls: .zero)?.id == "cy")

    // 3. Fanned state (fanProgress = 1): left rotated wing of cy2 (even far down near pocket lip!),
    //    middle exposed wing of fslgy, and front card cy all hit their exact card!
    let baseFannedPoses = HeroFrostedFolderCanvas.computePoses(
        cards: cards,
        in: fRect,
        fanProgress: 1.0,
        hoverPulls: .zero,
        draggedCardId: nil,
        poppedCardId: nil,
        dragPullOffset: .zero
    )
    let cy2LeftWingLowPt = HeroFrostedFolderCanvas.forwardTransformPoint(
        CGPoint(x: 24, y: 95),
        for: baseFannedPoses[0],
        sheetSize: sheetSize,
        in: fRect
    )
    let fslgyExposedPt = HeroFrostedFolderCanvas.forwardTransformPoint(
        CGPoint(x: 32, y: 36),
        for: baseFannedPoses[1],
        sheetSize: sheetSize,
        in: fRect
    )
    let cyFrontPt = HeroFrostedFolderCanvas.forwardTransformPoint(
        CGPoint(x: sheetSize.width * 0.52, y: 40),
        for: baseFannedPoses[2],
        sheetSize: sheetSize,
        in: fRect
    )
    #expect(HeroFrostedFolderCanvas.hitTestCard(at: cy2LeftWingLowPt, cards: cards, in: fRect, fanProgress: 1, hoverPulls: .zero)?.id == "cy2")
    #expect(HeroFrostedFolderCanvas.hitTestCard(at: fslgyExposedPt, cards: cards, in: fRect, fanProgress: 1, hoverPulls: .zero)?.id == "fslgy")
    #expect(HeroFrostedFolderCanvas.hitTestCard(at: cyFrontPt, cards: cards, in: fRect, fanProgress: 1, hoverPulls: .zero)?.id == "cy")

    // 4. Hovered & Drawn-Out Tip of cy2 hits cy2 (and stays within canvas topHeadroom > 0!)
    let pullsCy2 = HoverPullVector.target(cards: cards, hoveredCardId: "cy2")
    let drawnCy2Poses = HeroFrostedFolderCanvas.computePoses(
        cards: cards,
        in: fRect,
        fanProgress: 1.0,
        hoverPulls: pullsCy2,
        draggedCardId: nil,
        poppedCardId: nil,
        dragPullOffset: .zero
    )
    let drawnTip = HeroFrostedFolderCanvas.forwardTransformPoint(
        CGPoint(x: 40, y: 12),
        for: drawnCy2Poses[0],
        sheetSize: sheetSize,
        in: fRect
    )
    #expect(drawnTip.y > 0)
    #expect(HeroFrostedFolderCanvas.hitTestCard(at: drawnTip, cards: cards, in: fRect, fanProgress: 1, hoverPulls: pullsCy2)?.id == "cy2")

    // 5. Point inside the front frosted glass pocket returns nil (never hijacks cards behind glass)
    let pocketCenterPt = CGPoint(x: fRect.midX, y: fRect.maxY - 60)
    #expect(HeroFrostedFolderCanvas.hitTestCard(at: pocketCenterPt, cards: cards, in: fRect, fanProgress: 1, hoverPulls: .zero) == nil)
}

@MainActor
private func populateMockState(_ state: AppState) {
    let regions: [(String, String, String, Int, String)] = [
        ("hk", "香港", "🇭🇰", 5, "IEPL"),
        ("jp", "东京", "🇯🇵", 5, "IEPL"),
        ("sg", "新加坡", "🇸🇬", 4, "BGP"),
        ("us", "洛杉矶", "🇺🇸", 4, "CN2"),
        ("us", "纽约", "🇺🇸", 3, "BGP"),
        ("tw", "台北", "🇹🇼", 3, "IEPL"),
        ("kr", "首尔", "🇰🇷", 3, "BGP"),
        ("de", "法兰克福", "🇩🇪", 3, "BGP"),
        ("gb", "伦敦", "🇬🇧", 3, "BGP"),
        ("fr", "巴黎", "🇫🇷", 2, "BGP"),
        ("nl", "阿姆斯特丹", "🇳🇱", 2, "BGP"),
        ("ch", "苏黎世", "🇨🇭", 2, "BGP"),
        ("au", "悉尼", "🇦🇺", 3, "BGP"),
        ("ca", "多伦多", "🇨🇦", 3, "BGP"),
    ]

    var nodes: [ProxyNodeItem] = []
    var delays: [String: Int] = [:]
    var idx = 0
    for (rid, city, flag, count, line) in regions {
        for i in 1...count {
            let name = "\(flag) \(city) \(line) \(String(format: "%02d", i))"
            nodes.append(
                ProxyNodeItem(
                    name: name,
                    protocolName: i % 2 == 0 ? "VLESS" : "Shadowsocks",
                    server: "\(rid)\(i).example.com",
                    port: 443,
                    supportsUdp: true,
                    existingDialer: nil,
                    regionId: rid,
                    regionLabel: city,
                    regionFlag: flag
                )
            )
            delays[name] = 36 + (idx * 17) % 130
            idx += 1
        }
    }

    let primaryNode = nodes.first(where: { $0.name == "🇯🇵 东京 IEPL 01" }) ?? nodes[0]
    let hk01 = nodes.first(where: { $0.name == "🇭🇰 香港 IEPL 01" })?.name ?? nodes[0].name
    let hk02 = nodes.first(where: { $0.name == "🇭🇰 香港 IEPL 02" })?.name ?? nodes[0].name
    let jp01 = primaryNode.name
    let jp02 = nodes.first(where: { $0.name == "🇯🇵 东京 IEPL 02" })?.name ?? nodes[0].name
    let sg01 = nodes.first(where: { $0.name == "🇸🇬 新加坡 BGP 01" })?.name ?? nodes[0].name
    let us01 = nodes.first(where: { $0.name == "🇺🇸 洛杉矶 CN2 01" })?.name ?? nodes[0].name

    let gb: Int64 = 1024 * 1024 * 1024
    let nowTs = Int64(Date().timeIntervalSince1970)
    let profileMainId = UUID()
    let profileMain = ProfileSubscription(
        id: profileMainId,
        label: "主订阅",
        sourceType: .url,
        url: "https://example.com/main.yaml",
        localFileName: "main.yaml",
        autoUpdate: true,
        autoUpdateHours: 24,
        lastUpdateDate: Date().addingTimeInterval(-1800),
        subscriptionInfo: ProfileSubscriptionInfo(
            uploadBytes: 6 * gb,
            downloadBytes: 36 * gb,
            totalBytes: 200 * gb,
            expireTimestamp: nowTs + 148 * 86400
        ),
        nodeCount: nodes.count,
        groupCount: 3,
        chainsEnabled: true,
        currentGroupName: "节点选择",
        selectedMap: ["节点选择": primaryNode.name]
    )
    let profileBackup = ProfileSubscription(
        label: "备用线路",
        sourceType: .url,
        url: "https://example.com/backup.yaml",
        localFileName: "backup.yaml",
        autoUpdate: true,
        autoUpdateHours: 12,
        lastUpdateDate: Date().addingTimeInterval(-7200),
        subscriptionInfo: ProfileSubscriptionInfo(
            uploadBytes: 2 * gb,
            downloadBytes: 16 * gb,
            totalBytes: 100 * gb,
            expireTimestamp: nowTs + 64 * 86400
        ),
        nodeCount: 28,
        groupCount: 2,
        chainsEnabled: true,
        currentGroupName: "节点选择",
        selectedMap: [:]
    )
    let profileDev = ProfileSubscription(
        label: "海外开发节点",
        sourceType: .file,
        url: "",
        localFileName: "dev-office.yaml",
        autoUpdate: false,
        autoUpdateHours: 24,
        lastUpdateDate: Date().addingTimeInterval(-86400),
        subscriptionInfo: ProfileSubscriptionInfo(
            uploadBytes: 1 * gb,
            downloadBytes: 8 * gb,
            totalBytes: 50 * gb,
            expireTimestamp: nowTs + 210 * 86400
        ),
        nodeCount: 16,
        groupCount: 2,
        chainsEnabled: true,
        currentGroupName: "节点选择",
        selectedMap: [:]
    )

    let chain1 = ProxyChainModel(
        profileId: profileMainId,
        name: "香港中转 → 东京落地",
        enabled: true,
        entryStrategy: .fallback,
        exitStrategy: .fallback,
        entryNodes: [hk01, hk02],
        exitNodes: [jp01, jp02],
        failurePolicy: .block
    )
    let chain2 = ProxyChainModel(
        profileId: profileMainId,
        name: "新加坡中转 → 洛杉矶落地",
        enabled: true,
        entryStrategy: .fallback,
        exitStrategy: .fallback,
        entryNodes: [sg01],
        exitNodes: [us01],
        failurePolicy: .block
    )

    state.profiles = [profileMain, profileBackup, profileDev]
    state.activeProfileId = profileMainId
    state.baseNodes = nodes
    state.allNodesByName = Dictionary(uniqueKeysWithValues: nodes.map { ($0.name, $0) })
    state.proxyGroups = [
        ProxyGroupItem(
            name: "节点选择",
            type: .selector,
            memberNames: nodes.map(\.name),
            now: primaryNode.name
        ),
        ProxyGroupItem(
            name: "自动选择",
            type: .urlTest,
            memberNames: nodes.prefix(12).map(\.name),
            now: hk01
        ),
        ProxyGroupItem(
            name: "故障转移",
            type: .fallback,
            memberNames: [hk01, jp01, sg01],
            now: hk01
        ),
    ]
    state.selectedGroupName = "节点选择"
    state.nodeDelays = delays
    state.allChains = [chain1, chain2]
    state.selectedChainId = chain1.id

    state.coreConnected = true
    state.coreHasActiveConfig = true
    state.isServiceRunning = true
    state.systemProxyEnabled = true
    state.tunEnabled = false
    state.outboundMode = .rule
    state.mixedPort = 7890
    state.coreVersion = "mihomo v1.19"
    state.uptimeSeconds = 4 * 3600 + 18 * 60 + 52
    state.intranetIP = "192.168.1.23"
    state.memoryMB = 46.8
    state.networkProbeLatencyMs = 62
    state.nodeEgressIPs[primaryNode.name] = "203.0.113.42"
    state.nodeIsResidential[primaryNode.name] = true
    state.nodeRiskScores[primaryNode.name] = 14
    state.nodeSpeedMeasurement = NodeSpeedMeasurement(
        nodeName: primaryNode.name,
        latencyMs: 62,
        downloadMbps: 318.4,
        measuredAt: Date()
    )
    state.currentDownloadBps = 6_840_000
    state.currentUploadBps = 910_000
    state.sessionDownloadBytes = Int64(2.21 * Double(gb))
    state.sessionUploadBytes = Int64(0.46 * Double(gb))

    let downPeak: [Double] = [
        0.9, 1.3, 1.1, 1.6, 2.4, 3.8, 6.0, 9.6, 13.4, 11.9,
        8.8, 6.5, 5.4, 4.7, 5.1, 5.9, 7.1, 7.8, 6.4, 5.0,
        4.1, 3.6, 4.0, 4.9, 6.4, 10.1, 12.6, 10.8, 7.4, 5.6,
    ]
    let upPeak: [Double] = [
        0.18, 0.24, 0.21, 0.28, 0.36, 0.52, 0.76, 1.12, 1.44, 1.32,
        0.98, 0.82, 0.71, 0.65, 0.69, 0.75, 0.88, 0.94, 0.82, 0.72,
        0.62, 0.58, 0.64, 0.72, 0.88, 1.14, 1.38, 1.22, 0.91, 0.78,
    ]
    state.speedSamples = zip(downPeak, upPeak).enumerated().map { idx, pair in
        SpeedSample(
            timestamp: String(format: "17:%02d:00", idx),
            downloadBytesPerSec: pair.0 * 1024 * 1024,
            uploadBytesPerSec: pair.1 * 1024 * 1024
        )
    }

    state.appFlowEntries = [
        AppFlowEntry(
            name: "Safari",
            bundleId: "com.apple.Safari",
            bundlePath: "/System/Applications/Safari.app",
            executablePath: "/System/Applications/Safari.app/Contents/MacOS/Safari",
            monogram: "S",
            accentHex: "#007AFF",
            targetEgress: jp01,
            isEnabled: true,
            activeConnections: 14,
            trafficLabel: "184 MB"
        ),
        AppFlowEntry(
            name: "Google Chrome",
            bundleId: "com.google.Chrome",
            bundlePath: "/Applications/Google Chrome.app",
            executablePath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
            monogram: "C",
            accentHex: "#10B981",
            targetEgress: chain1.groupName,
            isEnabled: true,
            activeConnections: 22,
            trafficLabel: "642 MB"
        ),
        AppFlowEntry(
            name: "Terminal",
            bundleId: "com.apple.Terminal",
            bundlePath: "/System/Applications/Utilities/Terminal.app",
            executablePath: "/System/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal",
            monogram: "T",
            accentHex: "#6C5CE7",
            targetEgress: hk01,
            isEnabled: true,
            activeConnections: 4,
            trafficLabel: "28 MB"
        ),
    ]
}

@MainActor
private func renderWindow<V: View>(
    _ view: V,
    size: NSSize,
    isDark: Bool,
    drawTrafficLights: Bool,
    to url: URL
) throws {
    let wrapped = view
        .frame(width: size.width, height: size.height)
        .preferredColorScheme(isDark ? .dark : .light)
        .environment(\.colorScheme, isDark ? .dark : .light)

    let hosting = NSHostingView(rootView: wrapped)
    hosting.frame = NSRect(origin: .zero, size: size)
    hosting.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)

    let window = NSWindow(
        contentRect: NSRect(origin: .zero, size: size),
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    window.isOpaque = true
    window.backgroundColor = isDark
        ? NSColor(srgbRed: 0.06, green: 0.07, blue: 0.10, alpha: 1.0)
        : NSColor(srgbRed: 0.96, green: 0.96, blue: 0.99, alpha: 1.0)
    window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    window.contentView = hosting
    window.setFrame(NSRect(origin: .zero, size: size), display: true)
    window.orderFrontRegardless()

    RunLoop.main.run(until: Date().addingTimeInterval(0.35))
    hosting.layoutSubtreeIfNeeded()
    hosting.displayIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.15))

    let scale: Int = 2
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size.width) * scale,
        pixelsHigh: Int(size.height) * scale,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "PreviewSnapshotTests", code: 1)
    }
    rep.size = size
    hosting.cacheDisplay(in: hosting.bounds, to: rep)

    if drawTrafficLights {
        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = ctx
            let colors: [NSColor] = [
                NSColor(srgbRed: 1.0, green: 0.37, blue: 0.34, alpha: 1.0),
                NSColor(srgbRed: 1.0, green: 0.74, blue: 0.18, alpha: 1.0),
                NSColor(srgbRed: 0.16, green: 0.79, blue: 0.25, alpha: 1.0),
            ]
            for (i, c) in colors.enumerated() {
                let x = 20.0 + Double(i) * 20.0
                let y = Double(size.height) - 24.0
                let dot = NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 12, height: 12))
                c.setFill()
                dot.fill()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "PreviewSnapshotTests", code: 2)
    }
    try png.write(to: url)
    window.orderOut(nil)
}
#endif
