import Foundation

@main
struct MigrationChecks {
    static func main() throws {
        let source = "test.source." + UUID().uuidString
        let target = "test.target." + UUID().uuidString
        let prefs = UserDefaults(suiteName: target)!
        defer {
            prefs.removePersistentDomain(forName: source)
            prefs.removePersistentDomain(forName: target)
        }
        func migrate() {
            PreferencesMigration.run(defaults: prefs, destination: target, source: source)
        }
        migrate()
        precondition(prefs.object(forKey: "switch") == nil)
        let data = try JSONEncoder().encode(["test": Profile(ssid: "test", dns: "1.1.1.1")])
        prefs.setPersistentDomain(["profiles": data, "switch": false, "fallback": true,
                                   "showMenuBarIcon": false, "unrelated": true], forName: source)
        prefs.set(false, forKey: "fallback")
        migrate()
        precondition(prefs.data(forKey: "profiles") == data)
        precondition(prefs.object(forKey: "switch") as? Bool == false)
        precondition(prefs.object(forKey: "showMenuBarIcon") as? Bool == false)
        precondition(prefs.object(forKey: "fallback") as? Bool == false)
        precondition(prefs.object(forKey: "unrelated") == nil)
        prefs.removeObject(forKey: "profiles")
        prefs.set(true, forKey: "switch")
        migrate()
        precondition(prefs.data(forKey: "profiles") == nil && prefs.bool(forKey: "switch"))
        precondition(prefs.persistentDomain(forName: source)?["profiles"] as? Data == data)
        prefs.removePersistentDomain(forName: target)
        prefs.setPersistentDomain(["profiles": Data([0]), "switch": true], forName: source)
        migrate()
        precondition(prefs.data(forKey: "profiles") == nil)
        precondition(prefs.object(forKey: "switch") as? Bool == false)
        print("Migration checks passed")
    }
}
