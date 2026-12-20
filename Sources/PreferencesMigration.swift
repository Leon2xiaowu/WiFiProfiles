import Foundation

enum PreferencesMigration {
    static let legacyDomain = "local.leon.WiFiProfiles"
    static let currentDomain = "com.leon.WiFiProfiles"
    private static let marker = "migratedLocalPreferences"

    static func run(defaults: UserDefaults, destination: String, source: String = legacyDomain) {
        let current = defaults.persistentDomain(forName: destination) ?? [:]
        guard current[marker] as? Bool != true,
              let legacy = defaults.persistentDomain(forName: source) else { return }

        // Copy only app-owned values. Keep the old domain intact for rollback.
        if current["profiles"] == nil, let data = legacy["profiles"] as? Data {
            if (try? JSONDecoder().decode([String: Profile].self, from: data)) == nil {
                // Never treat unreadable profiles as an unknown network and apply DHCP.
                if current["switch"] == nil { defaults.set(false, forKey: "switch") }
                return
            }
            defaults.set(data, forKey: "profiles")
        }
        for key in ["switch", "fallback", "showMenuBarIcon"] where current[key] == nil {
            if let value = legacy[key] as? Bool { defaults.set(value, forKey: key) }
        }
        defaults.set(true, forKey: marker)
    }
}
