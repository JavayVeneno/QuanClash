import AppKit
import QuanClashCoreKit
import SwiftUI

@main
struct QuanClashMacApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup("QuanClash", id: "main") {
            MainShellView(store: store)
                .preferredColorScheme(preferredScheme)
                .frame(minWidth: 680, minHeight: 520)
        }
        .defaultSize(width: 1120, height: 740)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("导航") {
                ForEach(SidebarDestination.allCases) { dest in
                    if let key = dest.shortcutKey, let char = key.first {
                        Button(dest.title) {
                            store.selectedDestination = dest
                        }
                        .keyboardShortcut(KeyEquivalent(char), modifiers: .command)
                    }
                }
                Divider()
                Button("命令面板") {
                    store.showCommandPalette.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)
            }
            CommandMenu("代理控制") {
                Button(store.coreStatus == .connected ? "停止代理核心" : "启动代理核心") {
                    Task { await store.toggleCore() }
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Button("切换虚拟网卡 (TUN)") {
                    Task { await store.setTunEnabled(!store.preferences.tunEnabled) }
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button("切换系统代理") {
                    Task { await store.setSystemProxyEnabled(!store.preferences.systemProxyEnabled) }
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Divider()

                ForEach(OutboundMode.allCases) { mode in
                    Button("出站模式：\(mode.displayName)") {
                        Task { await store.setOutboundMode(mode) }
                    }
                }

                Divider()

                Button("重载当前配置") {
                    Task { await store.reloadConfig() }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Button(store.isWindowPinned ? "取消窗口置顶" : "窗口置顶") {
                    store.toggleWindowPin()
                }
            }
        }

        MenuBarExtra {
            MenuBarPopoverView(store: store)
                .preferredColorScheme(preferredScheme)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: store.coreStatus == .connected ? "bolt.shield.fill" : "shield")
                if store.coreStatus == .connected && store.currentSpeed.down > 0 {
                    Text(TrafficFormatter.speed(store.currentSpeed.down))
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }

    private var preferredScheme: ColorScheme? {
        switch store.preferences.appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
