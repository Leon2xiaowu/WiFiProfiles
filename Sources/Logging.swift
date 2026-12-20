import OSLog

enum AppLog {
    private static let subsystem = "local.leon.WiFiProfiles"
    static let app = Logger(subsystem: subsystem, category: "App")
    static let wifi = Logger(subsystem: subsystem, category: "WiFi")
    static let profile = Logger(subsystem: subsystem, category: "Profile")
    static let service = Logger(subsystem: subsystem, category: "Service")
}
