import Foundation

// MARK: - AgentEvent

public enum AgentEvent: Sendable {
    case token(String)
    case toolCall(name: String)
    case toolResult(name: String, output: String)
    case step(Int)
    case done(AgentResult)
    case error(Error)
}

// MARK: - AgentResult

public struct AgentResult: Sendable {
    public let message: AIMessage
    public let steps: Int

    public var text: String {
        message.content
    }
}
