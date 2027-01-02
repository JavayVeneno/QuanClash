import AppKit
import SwiftUI

@main
struct QuanClashApp: App {
    @NSApplicationDelegateAdaptor(QuanClashAppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("QuanClash", id: "main") {
            MainShellView(state: appDelegate.state) {
                appDelegate.toggleMenuPopover()
            }
            .ignoresSafeArea(.all, edges: .top)
            .frame(minWidth: 1000, minHeight: 660)
            .onOpenURL { url in
                appDelegate.state.handleIncomingURL(url)
            }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appSettings) {
                Button("偏好设置…") {
                    appDelegate.state.currentPage = .settings
                    appDelegate.state.isSettingsExpanded = true
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandMenu("导航") {
                Button("仪表盘") { appDelegate.state.currentPage = .dashboard }
                    .keyboardShortcut("1", modifiers: .command)
                Button("代理") { appDelegate.state.currentPage = .proxies }
                    .keyboardShortcut("2", modifiers: .command)
                Button("链式代理") { appDelegate.state.currentPage = .chains }
                    .keyboardShortcut("3", modifiers: .command)
                Button("智能路由") { appDelegate.state.currentPage = .routing }
                    .keyboardShortcut("4", modifiers: .command)
                Button("配置") { appDelegate.state.currentPage = .profiles }
                    .keyboardShortcut("5", modifiers: .command)
                Button("连接") { appDelegate.state.currentPage = .connections }
                    .keyboardShortcut("6", modifiers: .command)
                Button("应用流") { appDelegate.state.currentPage = .appflow }
                    .keyboardShortcut("7", modifiers: .command)
                Divider()
                Button("命令面板") { appDelegate.state.showCommandPalette.toggle() }
                    .keyboardShortcut("k", modifiers: .command)
            }
            CommandMenu("代理控制") {
                Button("切换系统代理") {
                    appDelegate.state.setSystemProxy(!appDelegate.state.systemProxyEnabled)
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Button("切换虚拟网卡 VIF") {
                    appDelegate.state.setTunEnabled(!appDelegate.state.tunEnabled)
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button("当前组测速") {
                    appDelegate.state.delayTestCurrentGroup()
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }
    }
}

@MainActor
final class QuanClashAppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let state = AppState()
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var statusTimer: Timer?
    private var lastStatusRenderKey: String = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Guard against duplicate processes launching simultaneously
        if let bundleID = Bundle.main.bundleIdentifier {
            let myPID = ProcessInfo.processInfo.processIdentifier
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != myPID && !$0.isTerminated }
            if let existing = others.first {
                existing.activate(options: .activateAllWindows)
                NSApp.terminate(nil)
                return
            }
        }

        UserDefaults.standard.set(false, forKey: "NSQuitAlwaysKeepsWindows")
        NSApp.setActivationPolicy(.regular)
        DynamicBrandIconRenderer.syncDockIcon(accentHex: state.effectiveAccentHex, immediate: true)
        setupMenuBarStatusItem()
        if state.silentLaunch {
            state.setMainWindowVisible(false)
            DispatchQueue.main.async {
                for window in NSApp.windows where window.canBecomeMain && !(window is NSPanel) {
                    window.orderOut(nil)
                }
            }
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !state.minimizeToMenuBarOnClose
    }

    func applicationWillTerminate(_ notification: Notification) {
        statusTimer?.invalidate()
        state.prepareForTermination()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            state.handleIncomingURL(url)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            if let mainWin = NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) }) {
                mainWin.makeKeyAndOrderFront(nil)
                state.setMainWindowVisible(true)
                NSApp.activate(ignoringOtherApps: true)
                return false
            }
        }
        return true
    }

    private func setupMenuBarStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.imagePosition = .imageOnly
            button.title = ""
            button.action = #selector(handleStatusBarClick)
            button.target = self
        }
        statusItem = item
        refreshMenuBarStatusButton(force: true)

        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.delegate = self
        popover = pop

        statusTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshMenuBarStatusButton(force: false)
            }
        }
    }

    private func makePopoverHostingController() -> NSHostingController<MenuBarPopoverView> {
        let hosting = NSHostingController(
            rootView: MenuBarPopoverView(
                state: state,
                onOpenMainWindow: { [weak self] in
                    self?.popover?.performClose(nil)
                    NSApp.activate(ignoringOtherApps: true)
                    if let mainWin = NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) }) {
                        mainWin.makeKeyAndOrderFront(nil)
                        self?.state.setMainWindowVisible(true)
                    } else {
                        NSApp.windows.first?.makeKeyAndOrderFront(nil)
                    }
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        )
        hosting.sizingOptions = .preferredContentSize
        return hosting
    }

    func popoverDidClose(_ notification: Notification) {
        // Release the SwiftUI popover view tree & backing Metal layer when hidden to minimize RAM.
        popover?.contentViewController = nil
        state.setMenuPopoverOpen(false)
    }

    private func refreshMenuBarStatusButton(force: Bool) {
        guard let btn = statusItem?.button else { return }
        let running = state.isServiceRunning
        let up = ByteFormatter.compactMenuBarSpeed(bytesPerSec: state.currentUploadBps)
        let down = ByteFormatter.compactMenuBarSpeed(bytesPerSec: state.currentDownloadBps)
        let renderKey = "\(running)|\(up)|\(down)"
        guard force || renderKey != lastStatusRenderKey else { return }
        lastStatusRenderKey = renderKey
        btn.title = ""
        btn.imagePosition = .imageOnly
        btn.image = MenuBarStatusImageRenderer.renderStatusImage(
            isRunning: running,
            uploadText: up,
            downloadText: down
        )
    }

    @objc private func handleStatusBarClick() {
        toggleMenuPopover()
    }

    func toggleMenuPopover() {
        guard let popover, let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.contentViewController = makePopoverHostingController()
            state.setMenuPopoverOpen(true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
