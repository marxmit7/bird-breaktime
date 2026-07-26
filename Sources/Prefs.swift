import AppKit
import Foundation

/// UserDefaults keys. Kept in one place so the SwiftUI settings screen
/// (@AppStorage) and the AppKit side always agree on spelling.
enum K {
    static let intervalMinutes  = "intervalMinutes"
    static let durationSeconds  = "durationSeconds"
    static let birdCount        = "birdCount"
    static let birdSpeed        = "birdSpeed"
    static let birdScale        = "birdScale"
    static let birdColor        = "birdColor"
    static let message          = "message"
    static let showMessage      = "showMessage"
    static let showCountdown    = "showCountdown"
    static let dimOpacity       = "dimOpacity"
    static let allScreens       = "allScreens"
    static let soundEnabled     = "soundEnabled"
    static let soundName        = "soundName"
    static let launchAtLogin    = "launchAtLogin"
    static let snoozeMinutes    = "snoozeMinutes"
}

extension Notification.Name {
    static let breakBirdPreview = Notification.Name("BreakBirdPreview")
}

final class Prefs {
    static let shared = Prefs()
    private let d = UserDefaults.standard
    private init() {}

    func registerDefaults() {
        d.register(defaults: [
            K.intervalMinutes: 30.0,
            K.durationSeconds: 20.0,
            K.birdCount: 3,
            K.birdSpeed: 180.0,
            K.birdScale: 1.0,
            K.birdColor: "#3B3B4F",
            K.message: "Time for a break. Look away, stretch, breathe.",
            K.showMessage: true,
            K.showCountdown: true,
            K.dimOpacity: 0.0,
            K.allScreens: true,
            K.soundEnabled: true,
            K.soundName: "Glass",
            K.launchAtLogin: false,
            K.snoozeMinutes: 10.0,
        ])
    }

    var intervalMinutes: Double { max(1, d.double(forKey: K.intervalMinutes)) }
    var durationSeconds: Double { max(2, d.double(forKey: K.durationSeconds)) }
    var birdCount: Int          { max(1, min(12, d.integer(forKey: K.birdCount))) }
    var birdSpeed: Double       { max(20, d.double(forKey: K.birdSpeed)) }
    var birdScale: Double       { max(0.4, min(3.0, d.double(forKey: K.birdScale))) }
    var birdColor: NSColor      { NSColor.fromHex(d.string(forKey: K.birdColor) ?? "#3B3B4F") }
    var message: String         { d.string(forKey: K.message) ?? "" }
    var showMessage: Bool       { d.bool(forKey: K.showMessage) }
    var showCountdown: Bool     { d.bool(forKey: K.showCountdown) }
    var dimOpacity: Double      { max(0, min(0.85, d.double(forKey: K.dimOpacity))) }
    var allScreens: Bool        { d.bool(forKey: K.allScreens) }
    var soundEnabled: Bool      { d.bool(forKey: K.soundEnabled) }
    var soundName: String       { d.string(forKey: K.soundName) ?? "Glass" }
    var launchAtLogin: Bool     { d.bool(forKey: K.launchAtLogin) }
    var snoozeMinutes: Double   { max(1, d.double(forKey: K.snoozeMinutes)) }
}

extension NSColor {
    /// Parses "#RRGGBB" / "RRGGBB". Falls back to a slate grey.
    static func fromHex(_ hex: String) -> NSColor {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        var value: UInt64 = 0
        guard s.count == 6, Scanner(string: s).scanHexInt64(&value) else {
            return NSColor(srgbRed: 0.23, green: 0.23, blue: 0.31, alpha: 1)
        }
        return NSColor(srgbRed: CGFloat((value >> 16) & 0xFF) / 255.0,
                       green: CGFloat((value >> 8) & 0xFF) / 255.0,
                       blue: CGFloat(value & 0xFF) / 255.0,
                       alpha: 1)
    }

    var hexString: String {
        let c = usingColorSpace(.sRGB) ?? self
        let r = Int((c.redComponent * 255).rounded())
        let g = Int((c.greenComponent * 255).rounded())
        let b = Int((c.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
