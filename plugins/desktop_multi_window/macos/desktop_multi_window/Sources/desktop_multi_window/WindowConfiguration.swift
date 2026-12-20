import Foundation
import Cocoa

struct WindowConfiguration: Codable {

    let arguments: String
    let hiddenAtLaunch: Bool
    let frame: [Double]?
    let alwaysOnTop: Bool
    let skipTaskbar: Bool
    let frameless: Bool

    enum CodingKeys: String, CodingKey {
        case arguments
        case hiddenAtLaunch
        case frame
        case alwaysOnTop
        case skipTaskbar
        case frameless
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        arguments = try container.decodeIfPresent(String.self, forKey: .arguments) ?? ""
        hiddenAtLaunch = try container.decodeIfPresent(Bool.self, forKey: .hiddenAtLaunch) ?? false
        frame = try container.decodeIfPresent([Double].self, forKey: .frame)
        alwaysOnTop = try container.decodeIfPresent(Bool.self, forKey: .alwaysOnTop) ?? false
        skipTaskbar = try container.decodeIfPresent(Bool.self, forKey: .skipTaskbar) ?? false
        frameless = try container.decodeIfPresent(Bool.self, forKey: .frameless) ?? false
    }

    init(
        arguments: String,
        hiddenAtLaunch: Bool,
        frame: [Double]? = nil,
        alwaysOnTop: Bool = false,
        skipTaskbar: Bool = false,
        frameless: Bool = false
    ) {
        self.arguments = arguments
        self.hiddenAtLaunch = hiddenAtLaunch
        self.frame = frame
        self.alwaysOnTop = alwaysOnTop
        self.skipTaskbar = skipTaskbar
        self.frameless = frameless
    }

    static let defaultConfiguration = WindowConfiguration(
        arguments: "",
        hiddenAtLaunch: false
    )

    static func fromJson(_ json: [String: Any?]) -> WindowConfiguration {
        guard let jsonData = try? JSONSerialization.data(withJSONObject: json, options: []) else {
            debugPrint("invalid json object: \(json)")
            return defaultConfiguration
        }

        do {
            let decoder = JSONDecoder()
            return try decoder.decode(WindowConfiguration.self, from: jsonData)
        } catch {
            debugPrint("Failed to parse window configuration: \(error)")
            return defaultConfiguration
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(arguments, forKey: .arguments)
        try container.encode(hiddenAtLaunch, forKey: .hiddenAtLaunch)
        try container.encodeIfPresent(frame, forKey: .frame)
        try container.encode(alwaysOnTop, forKey: .alwaysOnTop)
        try container.encode(skipTaskbar, forKey: .skipTaskbar)
        try container.encode(frameless, forKey: .frameless)
    }

    /// Converts Flutter top-left logical coordinates into AppKit bottom-left screen coordinates.
    static func toAppKitRect(left: Double, top: Double, width: Double, height: Double) -> NSRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 900.0
        let appKitY = primaryHeight - top - height
        return NSRect(x: left, y: appKitY, width: width, height: height)
    }

    func resolvedAppKitFrame() -> NSRect {
        if let f = frame, f.count == 4 {
            return WindowConfiguration.toAppKitRect(left: f[0], top: f[1], width: f[2], height: f[3])
        }
        return NSRect(x: 10, y: 10, width: 800, height: 600)
    }
}
