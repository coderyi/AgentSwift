import Foundation

// MARK: - Tool (closure-based)

public struct Tool: ToolProtocol {
    public let name: String
    public let description: String
    public let schema: JSONSchema
    private let handler: @Sendable (ToolArguments) async throws -> String

    public init(
        name: String,
        description: String,
        schema: JSONSchema = .empty,
        handler: @escaping @Sendable (ToolArguments) async throws -> String
    ) {
        self.name = name
        self.description = description
        self.schema = schema
        self.handler = handler
    }

    public func run(arguments: ToolArguments) async throws -> String {
        try await handler(arguments)
    }
}
