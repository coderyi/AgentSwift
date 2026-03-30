import Foundation

// MARK: - ModelChunk

public enum ModelChunk: Sendable {
    case token(String)
    case toolCallStart(id: String, name: String)
    case toolCallDelta(id: String, argumentsDelta: String)
    case toolCallEnd(id: String)
    case done
}
