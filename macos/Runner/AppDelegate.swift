import Cocoa
import FlutterMacOS
import window_ext

@main
class AppDelegate: FlutterAppDelegate {
    
    override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
    
    override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        WindowExtPlugin.instance?.handleShouldTerminate()
        return .terminateCancel
    }

    override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
      return true
    }
    
    override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            if let mainWindow = self.mainFlutterWindow {
                if !mainWindow.isVisible {
                    mainWindow.setIsVisible(true)
                }
                mainWindow.makeKeyAndOrderFront(self)
                NSApp.activate(ignoringOtherApps: true)
            } else {
                for window in NSApp.windows where !(window is NSPanel) {
                    if !window.isVisible {
                        window.setIsVisible(true)
                    }
                    window.makeKeyAndOrderFront(self)
                    NSApp.activate(ignoringOtherApps: true)
                }
            }
        }
        return true
    }
}
