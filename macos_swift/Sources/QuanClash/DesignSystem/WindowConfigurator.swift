import AppKit
import SwiftUI

/// Configures the hosting `NSWindow` for seamless native macOS appearance:
/// full-size content view, hidden titlebar chrome, translucent vibrancy support,
/// and cleanly inset macOS traffic lights.
struct WindowConfigurator: NSViewRepresentable {
    let isDark: Bool

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                configure(window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                configure(window)
            }
        }
    }

    private func configure(_ window: NSWindow) {
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.minSize = NSSize(width: 980, height: 640)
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
