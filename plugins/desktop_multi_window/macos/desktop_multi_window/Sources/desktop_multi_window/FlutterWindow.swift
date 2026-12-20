import Cocoa
import FlutterMacOS
import Foundation

typealias WindowId = String

extension WindowId {
    static func generate() -> WindowId {
        return UUID().uuidString
    }
}

/// Standard titled child window.
class CustomWindow: NSWindow {
    init(configuration: WindowConfiguration) {
        let initialRect = configuration.resolvedAppKitFrame()
        super.init(
            contentRect: initialRect,
            styleMask: [.miniaturizable, .closable, .titled, .resizable],
            backing: .buffered,
            defer: false
        )
        self.isReleasedWhenClosed = false
        if configuration.alwaysOnTop {
            self.level = .floating
        }
    }

    deinit {
        debugPrint("Child window deinit")
    }
}

/// Frameless translucent Control-Center-style NSPanel used for the macOS menu
/// bar popover. Never switches spaces or steals focus from fullscreen apps.
class FloatingGlassPanel: NSPanel {
    init(configuration: WindowConfiguration) {
        let initialRect = configuration.resolvedAppKitFrame()
        super.init(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.isReleasedWhenClosed = false
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.isMovable = false
        self.hidesOnDeactivate = false
        self.level = configuration.alwaysOnTop ? .statusBar : .floating
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    deinit {
        debugPrint("FloatingGlassPanel deinit")
    }
}

class FlutterWindow: NSObject {
    let windowId: WindowId
    let windowArgument: String
    let isFramelessPanel: Bool
    private(set) var window: NSWindow
    private var channel: FlutterMethodChannel?

    private var willBecomeActiveObserver: NSObjectProtocol?
    private var didResignActiveObserver: NSObjectProtocol?
    private var didResignKeyObserver: NSObjectProtocol?
    private var closeObserver: NSObjectProtocol?

    init(
        windowId: WindowId,
        windowArgument: String,
        window: NSWindow,
        isFramelessPanel: Bool = false
    ) {
        self.windowId = windowId
        self.windowArgument = windowArgument
        self.window = window
        self.isFramelessPanel = isFramelessPanel
        super.init()

        willBecomeActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.didChangeOcclusionState(notification)
        }

        didResignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.didChangeOcclusionState(notification)
        }

        if isFramelessPanel {
            didResignKeyObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didResignKeyNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                guard let self = self, self.window.isVisible else { return }
                self.window.orderOut(nil)
                MultiWindowManager.shared.broadcastEvent("panel_blur", data: [
                    "windowId": self.windowId,
                ])
            }
        }

        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [windowId] _ in
            MultiWindowManager.shared.removeWindow(windowId: windowId)
        }
    }

    deinit {
        if let observer = willBecomeActiveObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = didResignActiveObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = didResignKeyObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = closeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    @objc func didChangeOcclusionState(_ notification: Notification) {
        if let controller = window.contentViewController as? FlutterViewController {
            controller.engine.handleDidChangeOcclusionState(notification)
        }
    }

    func setChannel(_ channel: FlutterMethodChannel) {
        self.channel = channel
    }

    func notifyWindowEvent(_ event: String, data: [String: Any]) {
        if let channel = channel {
            channel.invokeMethod(event, arguments: data)
        } else {
            debugPrint("Channel not set for window \(windowId), cannot notify event \(event)")
        }
    }

    func handleWindowMethod(method: String, arguments: Any?, result: @escaping FlutterResult) {
        let args = arguments as? [String: Any] ?? [:]
        switch method {
        case "window_show":
            if isFramelessPanel {
                window.setIsVisible(true)
                window.makeKeyAndOrderFront(nil)
                window.orderFrontRegardless()
            } else {
                window.makeKeyAndOrderFront(nil)
                window.setIsVisible(true)
                NSApp.activate(ignoringOtherApps: true)
            }
            result(nil)
        case "window_hide":
            window.orderOut(nil)
            result(nil)
        case "window_close":
            let id = self.windowId
            window.orderOut(nil)
            if let controller = window.contentViewController as? FlutterViewController {
                controller.engine.shutDownEngine()
            }
            window.contentViewController = nil
            window.close()
            MultiWindowManager.shared.removeWindow(windowId: id)
            result(nil)
        case "window_set_frame":
            if let frame = args["frame"] as? [NSNumber], frame.count == 4 {
                let rect = WindowConfiguration.toAppKitRect(
                    left: frame[0].doubleValue,
                    top: frame[1].doubleValue,
                    width: frame[2].doubleValue,
                    height: frame[3].doubleValue
                )
                window.setFrame(rect, display: true)
            }
            result(nil)
        default:
            result(FlutterError(code: "-1", message: "unknown method \(method)", details: nil))
        }
    }
}
