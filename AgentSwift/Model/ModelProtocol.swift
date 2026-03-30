import Foundation

// MARK: - ModelProtocol

public protocol ModelProtocol: Sendable {
    func generate(
        messages: [Message],
        tools: [any ToolProtocol]
    ) async throws -> AIMessage

    func stream(
        messages: [Message],
        tools: [any ToolProtocol]
    ) -> AsyncThrowingStream<ModelChunk, Error>
}
