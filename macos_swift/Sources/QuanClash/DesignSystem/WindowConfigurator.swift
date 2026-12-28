import AppKit
import SwiftUI

/// Configures the hosting `NSWindow` for seamless native macOS appearance:
/// full-size content view, hidden titlebar chrome, translucent vibrancy support,
/// cleanly inset macOS traffic lights, and optional hide-to-menu-bar close handling.
struct WindowConfigurator: NSViewRepresentable {
    let isDark: Bool
    var minimizeToMenuBarOnClose: Bool = true
    var onVisibilityChange: ((Bool) -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                configure(window, coordinator: context.coordinator)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.closeProxy.minimizeToMenuBarOnClose = minimizeToMenuBarOnClose
        context.coordinator.closeProxy.onVisibilityChange = onVisibilityChange
        DispatchQueue.main.async {
            if let window = nsView.window {
                configure(window, coordinator: context.coordinator)
            }
        }
    }

    private func configure(_ window: NSWindow, coordinator: Coordinator) {
        if let dir = ProcessInfo.processInfo.environment["QUANCLASH_RENDER_PREVIEW_DIR"], !dir.isEmpty {
            return
        }
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.minSize = NSSize(width: 980, height: 640)

        coordinator.closeProxy.minimizeToMenuBarOnClose = minimizeToMenuBarOnClose
        coordinator.closeProxy.onVisibilityChange = onVisibilityChange
        if window.delegate !== coordinator.closeProxy {
            coordinator.closeProxy.originalDelegate = window.delegate
            window.delegate = coordinator.closeProxy
        }
        coordinator.attachVisibilityObserver(to: window)
    }

    final class Coordinator {
        let closeProxy = WindowCloseForwardingDelegate()
        private weak var observedWindow: NSWindow?
        private var tokens: [NSObjectProtocol] = []

        func attachVisibilityObserver(to window: NSWindow) {
            guard observedWindow !== window else { return }
            for token in tokens {
                NotificationCenter.default.removeObserver(token)
            }
            tokens.removeAll()
            observedWindow = window

            let notify: (Bool) -> Void = { [weak self] visible in
                self?.closeProxy.onVisibilityChange?(visible)
            }
            let center = NotificationCenter.default
            tokens.append(center.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: window,
                queue: .main
            ) { [weak window] _ in
                guard let window else { return }
                let visible = window.isVisible && window.occlusionState.contains(.visible) && !window.isMiniaturized
                notify(visible)
            })
            tokens.append(center.addObserver(
                forName: NSWindow.didMiniaturizeNotification,
                object: window,
                queue: .main
            ) { _ in notify(false) })
            tokens.append(center.addObserver(
                forName: NSWindow.didDeminiaturizeNotification,
                object: window,
                queue: .main
            ) { _ in notify(true) })

            let initiallyVisible = window.isVisible && window.occlusionState.contains(.visible) && !window.isMiniaturized
            notify(initiallyVisible)
        }

        deinit {
            for token in tokens {
                NotificationCenter.default.removeObserver(token)
            }
        }
    }
}

final class WindowCloseForwardingDelegate: NSObject, NSWindowDelegate {
    weak var originalDelegate: NSWindowDelegate?
    var minimizeToMenuBarOnClose: Bool = true
    var onVisibilityChange: ((Bool) -> Void)? = nil

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if minimizeToMenuBarOnClose {
            sender.orderOut(nil)
            onVisibilityChange?(false)
            return false
        }
        return originalDelegate?.windowShouldClose?(sender) ?? true
    }

    override func responds(to aSelector: Selector!) -> Bool {
        if aSelector == #selector(NSWindowDelegate.windowShouldClose(_:)) {
            return true
        }
        if super.responds(to: aSelector) { return true }
        return originalDelegate?.responds(to: aSelector) ?? false
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if let orig = originalDelegate, orig.responds(to: aSelector) {
            return orig
        }
        return super.forwardingTarget(for: aSelector)
    }
}

/// Native AppKit drag region for the hidden-titlebar top chrome so dragging the topbar
/// moves the window while dragging cards, scrollbars, and carousels never hijacks the window.
struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        WindowDragNSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class WindowDragNSView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }

        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                window?.performZoom(nil)
            } else {
                window?.performDrag(with: event)
            }
        }
    }
}
