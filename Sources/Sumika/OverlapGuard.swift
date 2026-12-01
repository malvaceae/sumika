import Foundation

final class OverlapGuard: @unchecked Sendable {
    private let lock = NSLock()
    private var running = false

    func begin() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if running {
            return false
        }
        running = true
        return true
    }

    func end() {
        lock.lock()
        defer { lock.unlock() }
        running = false
    }
}
