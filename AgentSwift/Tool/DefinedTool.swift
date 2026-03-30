import Foundation

// MARK: - DefinedToolInput

public protocol DefinedToolInput: Codable, Sendable {
    static var jsonSchema: JSONSchema { get }
}

// MARK: - DefinedTool

public struct DefinedTool<Input: DefinedToolInput>: ToolProtocol {
    public let name: String
    public let description: String
    public let schema: JSONSchema
    private let handler: @Sendable (Input) async throws -> String

    public init(
        name: String,
        description: String,
        handler: @escaping @Sendable (Input) async throws -> String
    ) {
        self.name = name
        self.description = description
        self.schema = Input.jsonSchema
        self.handler = handler
    }

    public func run(arguments: ToolArguments) async throws -> String {
        let input: Input
        do {
            input = try arguments.decode(Input.self)
        } catch {
            throw AgentError.toolArgumentsInvalid(
                "Failed to decode arguments for tool '\(name)'"
            )
        }
        return try await handler(input)
    }
}
