import AppKit
import Carbon

struct HotKey: Equatable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var displayName: String

    static let optionTab = HotKey(keyCode: 48, carbonModifiers: UInt32(optionKey), displayName: "Option + Tab")
    static let commandTab = HotKey(keyCode: 48, carbonModifiers: UInt32(cmdKey), displayName: "Command + Tab")
}

enum SwitcherTheme: String, CaseIterable {
    case system
    case blue
    case graphite
    case green
    case rose

    var displayName: String {
        switch self {
        case .system: return "System"
        case .blue: return "Blue"
        case .graphite: return "Graphite"
        case .green: return "Green"
        case .rose: return "Rose"
        }
    }

    var accentColor: NSColor {
        switch self {
        case .system: return .controlAccentColor
        case .blue: return NSColor(srgbRed: 0.00, green: 0.38, blue: 1.00, alpha: 1)
        case .graphite: return NSColor(srgbRed: 0.95, green: 0.96, blue: 0.98, alpha: 1)
        case .green: return NSColor(srgbRed: 0.00, green: 0.56, blue: 0.24, alpha: 1)
        case .rose: return NSColor(srgbRed: 0.93, green: 0.00, blue: 0.36, alpha: 1)
        }
    }

    /// Resting cards stay neutral in every theme, so the filled card can only be the selection.
    var cardColor: NSColor {
        NSColor(srgbRed: 0.17, green: 0.18, blue: 0.20, alpha: 1)
    }

    var thumbnailColor: NSColor {
        NSColor.black.withAlphaComponent(0.30)
    }
}

extension NSColor {
    /// Black or white, whichever stays readable on top of this colour.
    var readableTextColor: NSColor {
        let rgb = usingColorSpace(.sRGB) ?? self
        let luminance = 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
        return luminance > 0.6 ? .black : .white
    }
}

final class SettingsStore {
    private enum Key {
        static let hotKeyCode = "hotKeyCode"
        static let hotKeyModifiers = "hotKeyModifiers"
        static let hotKeyDisplayName = "hotKeyDisplayName"
        static let itemSize = "itemSize"
        static let showThumbnails = "showThumbnails"
        static let theme = "theme"
    }

    var onHotKeyChange: (() -> Void)?

    var hotKey: HotKey {
        get {
            let defaults = UserDefaults.standard
            let keyCode = defaults.object(forKey: Key.hotKeyCode) as? Int ?? Int(HotKey.optionTab.keyCode)
            let modifiers = defaults.object(forKey: Key.hotKeyModifiers) as? Int ?? Int(HotKey.optionTab.carbonModifiers)
            let displayName = defaults.string(forKey: Key.hotKeyDisplayName) ?? HotKey.optionTab.displayName
            return HotKey(keyCode: UInt32(keyCode), carbonModifiers: UInt32(modifiers), displayName: displayName)
        }
        set {
            let defaults = UserDefaults.standard
            defaults.set(Int(newValue.keyCode), forKey: Key.hotKeyCode)
            defaults.set(Int(newValue.carbonModifiers), forKey: Key.hotKeyModifiers)
            defaults.set(newValue.displayName, forKey: Key.hotKeyDisplayName)
            onHotKeyChange?()
        }
    }

    var itemSize: CGFloat {
        get {
            let value = UserDefaults.standard.double(forKey: Key.itemSize)
            return value > 0 ? CGFloat(value) : 150
        }
        set {
            UserDefaults.standard.set(Double(newValue), forKey: Key.itemSize)
        }
    }

    var showThumbnails: Bool {
        get {
            if UserDefaults.standard.object(forKey: Key.showThumbnails) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: Key.showThumbnails)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Key.showThumbnails)
        }
    }

    var theme: SwitcherTheme {
        get {
            let rawValue = UserDefaults.standard.string(forKey: Key.theme) ?? SwitcherTheme.system.rawValue
            return SwitcherTheme(rawValue: rawValue) ?? .system
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: Key.theme)
        }
    }
}
