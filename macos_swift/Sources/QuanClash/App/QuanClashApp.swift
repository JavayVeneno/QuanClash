import AppKit
import SwiftUI

@main
struct QuanClashApp: App {
    @NSApplicationDelegateAdaptor(QuanClashAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("QuanClash") {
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
                Button("配置") { appDelegate.state.currentPage = .profiles }
                    .keyboardShortcut("4", modifiers: .command)
                Button("连接") { appDelegate.state.currentPage = .connections }
                    .keyboardShortcut("5", modifiers: .command)
                Button("应用流") { appDelegate.state.currentPage = .appflow }
                    .keyboardShortcut("6", modifiers: .command)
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
final class QuanClashAppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var statusTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupMenuBarStatusItem()
        NSApp.activate(ignoringOtherApps: true)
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
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
        return true
    }

    private func setupMenuBarStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "cloud.fill", accessibilityDescription: "QuanClash")
            button.imagePosition = .imageLeading
            button.title = " " + state.menuBarSpeedText
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
            button.action = #selector(handleStatusBarClick)
            button.target = self
        }
        statusItem = item

        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(
                state: state,
                onOpenMainWindow: { [weak self] in
                    self?.popover?.performClose(nil)
                    NSApp.activate(ignoringOtherApps: true)
                    if let mainWin = NSApp.windows.first(where: { $0.canBecomeMain && !($0 is NSPanel) }) {
                        mainWin.makeKeyAndOrderFront(nil)
                    } else {
                        NSApp.windows.first?.makeKeyAndOrderFront(nil)
                    }
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        )
        popover = pop

        statusTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let btn = self.statusItem?.button else { return }
                btn.title = " " + self.state.menuBarSpeedText
            }
        }
    }

    @objc private func handleStatusBarClick() {
        toggleMenuPopover()
    }

    func toggleMenuPopover() {
        guard let popover, let button = statusItem?.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
