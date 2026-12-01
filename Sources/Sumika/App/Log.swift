import os

enum Log {
    private static let subsystem = "app.sumika.Sumika"

    static let app = Logger(subsystem: subsystem, category: "app")
    static let store = Logger(subsystem: subsystem, category: "store")
    static let items = Logger(subsystem: subsystem, category: "items")
}
