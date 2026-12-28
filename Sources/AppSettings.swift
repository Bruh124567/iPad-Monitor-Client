import Foundation

enum AppSettings {
    private static let defaults = UserDefaults.standard

    static func registerDefaults() {
        defaults.register(defaults: ["touchEnabled": true, "audioEnabled": true, "overlayEnabled": true, "trackpadMode": false])
    }

    static var touchEnabled: Bool {
        get { defaults.bool(forKey: "touchEnabled") }
        set { defaults.set(newValue, forKey: "touchEnabled") }
    }
    static var audioEnabled: Bool {
        get { defaults.bool(forKey: "audioEnabled") }
        set { defaults.set(newValue, forKey: "audioEnabled") }
    }
    static var overlayEnabled: Bool {
        get { defaults.bool(forKey: "overlayEnabled") }
        set { defaults.set(newValue, forKey: "overlayEnabled") }
    }

    /// Only this iPad uses it, so it is not one of the feature flags shared with the PC.
    static var trackpadMode: Bool {
        get { defaults.bool(forKey: "trackpadMode") }
        set { defaults.set(newValue, forKey: "trackpadMode") }
    }

    /// Slider position from -1 (slowest) to 1 (fastest). 0 is normal speed.
    static var trackpadSpeed: Float {
        get { defaults.float(forKey: "trackpadSpeed") }
        set { defaults.set(newValue, forKey: "trackpadSpeed") }
    }

    static var flags: FeatureFlags {
        var flags: FeatureFlags = []
        if touchEnabled { flags.insert(.touch) }
        if audioEnabled { flags.insert(.audio) }
        if overlayEnabled { flags.insert(.overlay) }
        return flags
    }

    static func apply(flags: FeatureFlags) {
        touchEnabled = flags.contains(.touch)
        audioEnabled = flags.contains(.audio)
        overlayEnabled = flags.contains(.overlay)
    }
}
