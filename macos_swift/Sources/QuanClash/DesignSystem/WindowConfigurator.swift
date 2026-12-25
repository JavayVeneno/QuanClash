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
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.minSize = NSSize(width: 980, height: 640)
    }
}
