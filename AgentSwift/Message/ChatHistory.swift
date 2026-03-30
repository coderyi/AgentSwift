import Foundation

// MARK: - ChatHistory

public final class ChatHistory: @unchecked Sendable {
    private var messages: [Message] = []
    private let lock = NSLock()

    public init() {}

    public var all: [Message] {
        lock.lock()
        defer { lock.unlock() }
        return messages
    }

    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return messages.count
    }

    public func append(_ message: Message) {
        lock.lock()
        defer { lock.unlock() }
        messages.append(message)
    }

    public func reset() {
        lock.lock()
        defer { lock.unlock() }
        messages.removeAll()
    }

    public func export() -> [Message] {
        return all
    }
}
