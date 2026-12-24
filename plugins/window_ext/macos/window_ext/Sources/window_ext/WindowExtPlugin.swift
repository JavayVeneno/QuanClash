import Cocoa
import FlutterMacOS

public class WindowExtPlugin: NSObject, FlutterPlugin {
    public static var instance: WindowExtPlugin?
    private static var sharedSFSymbolCache: [String: Data] = [:]

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "window_ext", binaryMessenger: registrar.messenger)
        let isPrimary = (instance == nil)
        let plugin = WindowExtPlugin(registrar, channel, isPrimary: isPrimary)
        if isPrimary {
            instance = plugin
        }
        registrar.addMethodCallDelegate(plugin, channel: channel)
    }

    private weak var registrar: FlutterPluginRegistrar?
    private let channel: FlutterMethodChannel
    private let isPrimary: Bool

    private weak var backdropEffectView: NSVisualEffectView?
    private weak var sidebarEffectView: NSVisualEffectView?
    private var sidebarWidth: CGFloat = 220
    private var titlebarHeight: CGFloat = 52
    private var railMargin: CGFloat = 10
    private var trafficLightLeading: CGFloat = 16
    private var glassConfigured = false
    private var observers: [NSObjectProtocol] = []

    private var osMajorVersion: Int {
        ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    }

    private var nativeWindowCornerRadius: CGFloat {
        // macOS 26 Tahoe uses generous ~24pt window corners; macOS 14/15 use ~12pt.
        if osMajorVersion >= 26 {
            return 24.0
        }
        return 12.0
    }

    public init(_ registrar: FlutterPluginRegistrar, _ channel: FlutterMethodChannel, isPrimary: Bool = true) {
        self.registrar = registrar
        self.channel = channel
        self.isPrimary = isPrimary
        super.init()
        if isPrimary {
            installObservers()
        }
    }

    deinit {
        for token in observers {
            NotificationCenter.default.removeObserver(token)
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
        observers.removeAll()
    }

    public func handleShouldTerminate() {
        channel.invokeMethod("shouldTerminate", arguments: nil)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]

        switch call.method {
        case "setWindowCornerPreference":
            // Windows-only DWM API; macOS windows always use native continuous corners.
            result(nil)

        case "configureMacOSGlass":
            let tbHeight = CGFloat((args["titlebarHeight"] as? NSNumber)?.doubleValue ?? 52.0)
            let sbWidth = CGFloat((args["sidebarWidth"] as? NSNumber)?.doubleValue ?? 220.0)
            let rMargin = CGFloat((args["railMargin"] as? NSNumber)?.doubleValue ?? (osMajorVersion >= 26 ? 10.0 : 8.0))
            let materialName = (args["material"] as? String) ?? "underWindowBackground"
            DispatchQueue.main.async {
                self.railMargin = max(0, rMargin)
                self.configureMacOSGlass(
                    titlebarHeight: tbHeight,
                    sidebarWidth: sbWidth,
                    materialName: materialName
                )
                result(true)
            }

        case "setSidebarWidth":
            let width = CGFloat((args["width"] as? NSNumber)?.doubleValue ?? 0.0)
            DispatchQueue.main.async {
                self.sidebarWidth = max(0, width)
                self.layoutEffectViews()
                result(nil)
            }

        case "setWindowMaterial":
            let materialName = (args["material"] as? String) ?? "underWindowBackground"
            let sidebarMaterialName = (args["sidebarMaterial"] as? String) ?? "sidebar"
            let activeOnly = (args["alwaysActive"] as? Bool) ?? false
            DispatchQueue.main.async {
                let state: NSVisualEffectView.State = activeOnly ? .active : .followsWindowActiveState
                self.backdropEffectView?.material = self.parseMaterial(materialName)
                self.backdropEffectView?.state = state
                self.sidebarEffectView?.material = self.parseMaterial(sidebarMaterialName)
                self.sidebarEffectView?.state = state
                result(nil)
            }

        case "getWindowVisualState":
            DispatchQueue.main.async {
                let isKey = self.resolveMainWindow()?.isKeyWindow ?? true
                let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
                result([
                    "isKeyWindow": isKey,
                    "reduceTransparency": reduceTransparency,
                    "osMajorVersion": self.osMajorVersion,
                    "windowCornerRadius": Double(self.nativeWindowCornerRadius),
                ])
            }

        case "renderSFSymbol":
            let name = (args["name"] as? String) ?? ""
            let pointSize = CGFloat((args["size"] as? NSNumber)?.doubleValue ?? 16.0)
            let weightName = (args["weight"] as? String) ?? "medium"
            if name.isEmpty {
                result(nil)
                return
            }
            DispatchQueue.main.async {
                if let png = self.renderSFSymbolPNG(name: name, pointSize: pointSize, weightName: weightName) {
                    result(FlutterStandardTypedData(bytes: png))
                } else {
                    result(nil)
                }
            }

        case "getMenuBarAnchor":
            let panelWidth = CGFloat((args["width"] as? NSNumber)?.doubleValue ?? 336.0)
            let panelHeight = CGFloat((args["height"] as? NSNumber)?.doubleValue ?? 460.0)
            let topOffset = CGFloat((args["topOffset"] as? NSNumber)?.doubleValue ?? 6.0)
            DispatchQueue.main.async {
                result(self.computeMenuBarAnchor(
                    panelWidth: panelWidth,
                    panelHeight: panelHeight,
                    topOffset: topOffset
                ))
            }

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Window & Vibrancy Setup

    private func resolveMainWindow() -> NSWindow? {
        if let delegate = NSApplication.shared.delegate as? FlutterAppDelegate,
           let mainWin = delegate.mainFlutterWindow {
            return mainWin
        }
        return NSApplication.shared.mainWindow ?? NSApplication.shared.windows.first
    }

    private func configureMacOSGlass(
        titlebarHeight: CGFloat,
        sidebarWidth: CGFloat,
        materialName: String
    ) {
        self.titlebarHeight = max(28, titlebarHeight)
        self.sidebarWidth = max(0, sidebarWidth)

        guard let window = resolveMainWindow(),
              let contentView = window.contentView else {
            return
        }

        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isMovableByWindowBackground = false

        if let flutterVC = window.contentViewController as? FlutterViewController {
            flutterVC.backgroundColor = .clear
        }

        if backdropEffectView == nil {
            let backdrop = NSVisualEffectView(frame: contentView.bounds)
            backdrop.autoresizingMask = [.width, .height]
            backdrop.blendingMode = .behindWindow
            backdrop.material = parseMaterial(materialName)
            backdrop.state = .followsWindowActiveState
            contentView.addSubview(backdrop, positioned: .below, relativeTo: contentView.subviews.first)
            backdropEffectView = backdrop
        } else {
            backdropEffectView?.material = parseMaterial(materialName)
        }

        // Keep only root behind-window vibrancy so the inset floating Liquid Glass
        // Side Rail renders cleanly without a boxy full-bleed sidebar seam behind it.
        sidebarEffectView?.removeFromSuperview()
        sidebarEffectView = nil

        glassConfigured = true
        layoutEffectViews()
        positionTrafficLights(in: window)
    }

    private func layoutEffectViews() {
        guard let window = resolveMainWindow(),
              let contentView = window.contentView else {
            return
        }
        let bounds = contentView.bounds
        backdropEffectView?.frame = bounds

        if let sidebar = sidebarEffectView {
            let hidden = sidebarWidth <= 0.5
            sidebar.isHidden = hidden
            if !hidden {
                sidebar.frame = NSRect(x: 0, y: 0, width: sidebarWidth, height: bounds.height)
            }
        }
    }

    private func positionTrafficLights(in window: NSWindow) {
        guard glassConfigured else { return }
        guard !window.styleMask.contains(.fullScreen) else { return }

        let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        guard let closeBtn = window.standardWindowButton(.closeButton),
              let titlebarContainer = closeBtn.superview else {
            return
        }

        let buttonSize = closeBtn.frame.size
        let spacing: CGFloat = 20
        let containerHeight = titlebarContainer.bounds.height
        // Center traffic lights on the exact 40pt horizontal axis shared by
        // the Side Rail header and the Unified Toolbar (railMargin + 20pt).
        let centerFromTop = railMargin + 20.0
        let targetY = containerHeight - centerFromTop - (buttonSize.height / 2.0)
        let leadingX = railMargin + 14.0

        for (index, kind) in buttons.enumerated() {
            guard let btn = window.standardWindowButton(kind) else { continue }
            var frame = btn.frame
            frame.origin.x = leadingX + CGFloat(index) * spacing
            frame.origin.y = max(4, targetY)
            btn.setFrameOrigin(frame.origin)
        }
    }

    private func renderSFSymbolPNG(name: String, pointSize: CGFloat, weightName: String) -> Data? {
        let key = "\(name)_\(Int(pointSize.rounded()))_\(weightName)"
        if let cached = WindowExtPlugin.sharedSFSymbolCache[key] {
            return cached
        }
        guard #available(macOS 11.0, *) else { return nil }
        let weight: NSFont.Weight
        switch weightName {
        case "regular": weight = .regular
        case "semibold": weight = .semibold
        case "bold": weight = .bold
        default: weight = .medium
        }
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil),
              let symbol = base.withSymbolConfiguration(config) else {
            return nil
        }

        // Render as crisp 2x Retina monochrome white mask so Flutter tinting
        // via BlendMode.srcIn produces razor-sharp native SF Symbols in any color.
        let canvasPt = max(pointSize + 6.0, 20.0)
        let px = Int((canvasPt * 2.0).rounded())
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: px,
            pixelsHigh: px,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }
        rep.size = NSSize(width: canvasPt, height: canvasPt)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.clear.set()
        NSRect(origin: .zero, size: rep.size).fill()

        let symSize = symbol.size
        let scale = min((canvasPt - 2.0) / max(symSize.width, 1.0), (canvasPt - 2.0) / max(symSize.height, 1.0), 1.0)
        let drawW = symSize.width * scale
        let drawH = symSize.height * scale
        let drawRect = NSRect(
            x: (canvasPt - drawW) / 2.0,
            y: (canvasPt - drawH) / 2.0,
            width: drawW,
            height: drawH
        )
        symbol.draw(in: drawRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        NSColor.white.set()
        NSRect(origin: .zero, size: rep.size).fill(using: .sourceAtop)
        NSGraphicsContext.restoreGraphicsState()

        guard let data = rep.representation(using: .png, properties: [:]) else {
            return nil
        }
        WindowExtPlugin.sharedSFSymbolCache[key] = data
        return data
    }

    private func parseMaterial(_ name: String) -> NSVisualEffectView.Material {
        switch name {
        case "sidebar":
            return .sidebar
        case "hudWindow":
            return .hudWindow
        case "popover":
            return .popover
        case "menu":
            return .menu
        case "headerView":
            return .headerView
        case "titlebar":
            return .titlebar
        case "fullScreenUI":
            return .fullScreenUI
        default:
            return .underWindowBackground
        }
    }

    // MARK: - Menu Bar Popover Anchor Calculation

    /// Computes a top-left screen-coordinate Rect directly underneath the
    /// currently clicked menu bar status item using global cursor location and
    /// the active NSScreen's visibleFrame (respecting notch & multi-monitor bounds).
    private func computeMenuBarAnchor(
        panelWidth: CGFloat,
        panelHeight: CGFloat,
        topOffset: CGFloat
    ) -> [String: Double] {
        let mouse = NSEvent.mouseLocation
        let targetScreen =
            NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let screen = targetScreen,
              let primaryScreen = NSScreen.screens.first else {
            return [
                "x": 0,
                "y": Double(28 + topOffset),
                "width": Double(panelWidth),
                "height": Double(panelHeight),
            ]
        }

        let primaryHeight = primaryScreen.frame.height
        let visible = screen.visibleFrame
        let margin: CGFloat = 10

        // Center horizontally on mouse X (status item center), clamped inside screen visibleFrame.
        let desiredLeft = mouse.x - (panelWidth / 2.0)
        let minLeft = visible.minX + margin
        let maxLeft = visible.maxX - panelWidth - margin
        let clampedLeft = min(max(desiredLeft, minLeft), maxLeft)

        // AppKit visible.maxY is the bottom edge of the menu bar (and notch on MacBook Pro).
        // Convert AppKit bottom-left Y to Flutter top-left Y relative to primary screen.
        let topY = (primaryHeight - visible.maxY) + topOffset

        return [
            "x": Double(clampedLeft),
            "y": Double(topY),
            "width": Double(panelWidth),
            "height": Double(panelHeight),
        ]
    }

    // MARK: - Observers

    private func installObservers() {
        let nc = NotificationCenter.default

        observers.append(nc.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self,
                  let win = note.object as? NSWindow,
                  win === self.resolveMainWindow() else { return }
            self.positionTrafficLights(in: win)
            self.channel.invokeMethod("windowKeyStateChanged", arguments: ["isKeyWindow": true])
        })

        observers.append(nc.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self,
                  let win = note.object as? NSWindow,
                  win === self.resolveMainWindow() else { return }
            self.channel.invokeMethod("windowKeyStateChanged", arguments: ["isKeyWindow": false])
        })

        observers.append(nc.addObserver(
            forName: NSWindow.didResizeNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self,
                  let win = note.object as? NSWindow,
                  win === self.resolveMainWindow() else { return }
            self.layoutEffectViews()
            self.positionTrafficLights(in: win)
        })

        observers.append(nc.addObserver(
            forName: NSWindow.didExitFullScreenNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self = self,
                  let win = note.object as? NSWindow,
                  win === self.resolveMainWindow() else { return }
            self.layoutEffectViews()
            self.positionTrafficLights(in: win)
        })

        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
            self.channel.invokeMethod("reduceTransparencyChanged", arguments: ["reduceTransparency": reduced])
        })
    }
}
