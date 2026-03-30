import Foundation

// MARK: - Message

public enum Message: Sendable {
    case system(SystemMessage)
    case human(HumanMessage)
    case ai(AIMessage)
    case tool(ToolMessage)
}

// MARK: - SystemMessage

public struct SystemMessage: Sendable {
    public let content: String

    public init(_ content: String) {
        self.content = content
    }
}

// MARK: - HumanMessage

public struct HumanMessage: Sendable {
    public let content: [ContentBlock]

    public init(_ text: String) {
        self.content = [.text(text)]
    }

    public init(content: [ContentBlock]) {
        self.content = content
    }

    public var text: String {
        content.compactMap(\.textValue).joined()
    }
}

// MARK: - ToolCall

public struct ToolCall: Sendable, Identifiable {
    public let id: String
    public let name: String
    public let arguments: String

    public init(id: String, name: String, arguments: String) {
        self.id = id
        self.name = name
        self.arguments = arguments
    }
}

// MARK: - AIMessage

public struct AIMessage: Sendable {
    public let content: String
    public let toolCalls: [ToolCall]

    public init(content: String, toolCalls: [ToolCall] = []) {
        self.content = content
        self.toolCalls = toolCalls
    }

    public var hasToolCalls: Bool {
        !toolCalls.isEmpty
    }
}

// MARK: - ToolMessage

public struct ToolMessage: Sendable {
    public let toolCallID: String
    public let name: String
    public let content: String

    public init(toolCallID: String, name: String, content: String) {
        self.toolCallID = toolCallID
        self.name = name
        self.content = content
    }
}
