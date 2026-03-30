import Foundation

// MARK: - ToolExecutor

struct ToolExecutor: Sendable {
    private let tools: [String: any ToolProtocol]

    init(tools: [any ToolProtocol]) {
        var map: [String: any ToolProtocol] = [:]
        for tool in tools {
            map[tool.name] = tool
        }
        self.tools = map
    }

    func execute(_ toolCall: ToolCall) async throws -> ToolMessage {
        guard let tool = tools[toolCall.name] else {
            throw AgentError.toolNotFound(toolCall.name)
        }

        let arguments = ToolArguments(raw: toolCall.arguments)

        let output: String
        do {
            output = try await tool.run(arguments: arguments)
        } catch let error as AgentError {
            throw error
        } catch {
            throw AgentError.toolExecutionFailed(
                "Tool '\(toolCall.name)' failed"
            )
        }

        return ToolMessage(
            toolCallID: toolCall.id,
            name: toolCall.name,
            content: output
        )
    }
}
