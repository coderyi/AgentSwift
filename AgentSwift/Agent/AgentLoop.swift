import Foundation

// MARK: - AgentLoop

struct AgentLoop: Sendable {
    let model: any ModelProtocol
    let tools: [any ToolProtocol]
    let toolExecutor: ToolExecutor
    let maxSteps: Int
    let systemPrompt: String?

    init(
        model: any ModelProtocol,
        tools: [any ToolProtocol],
        maxSteps: Int,
        systemPrompt: String?
    ) {
        self.model = model
        self.tools = tools
        self.toolExecutor = ToolExecutor(tools: tools)
        self.maxSteps = maxSteps
        self.systemPrompt = systemPrompt
    }

    // MARK: - Run (non-streaming)

    func run(
        input: String,
        history: ChatHistory
    ) async throws -> AgentResult {
        history.append(.human(HumanMessage(input)))

        for step in 1...maxSteps {
            try Task.checkCancellation()

            let messages = buildMessages(history: history)
            let aiMessage = try await model.generate(messages: messages, tools: tools)

            history.append(.ai(aiMessage))

            guard aiMessage.hasToolCalls else {
                return AgentResult(message: aiMessage, steps: step)
            }

            for toolCall in aiMessage.toolCalls {
                try Task.checkCancellation()
                let toolMessage = try await toolExecutor.execute(toolCall)
                history.append(.tool(toolMessage))
            }
        }

        throw AgentError.maxStepsExceeded
    }

    // MARK: - Stream

    func stream(
        input: String,
        history: ChatHistory
    ) -> AsyncStream<AgentEvent> {
        AsyncStream { continuation in
            let task = Task {
                do {
                    history.append(.human(HumanMessage(input)))

                    for step in 1...maxSteps {
                        try Task.checkCancellation()
                        continuation.yield(.step(step))

                        let messages = buildMessages(history: history)
                        let aiMessage = try await streamOneStep(
                            messages: messages,
                            continuation: continuation
                        )

                        history.append(.ai(aiMessage))

                        guard aiMessage.hasToolCalls else {
                            let result = AgentResult(message: aiMessage, steps: step)
                            continuation.yield(.done(result))
                            continuation.finish()
                            return
                        }

                        for toolCall in aiMessage.toolCalls {
                            try Task.checkCancellation()
                            continuation.yield(.toolCall(name: toolCall.name))

                            let toolMessage = try await toolExecutor.execute(toolCall)
                            history.append(.tool(toolMessage))

                            continuation.yield(.toolResult(
                                name: toolCall.name,
                                output: toolMessage.content
                            ))
                        }
                    }

                    continuation.yield(.error(AgentError.maxStepsExceeded))
                    continuation.finish()
                } catch is CancellationError {
                    continuation.yield(.error(AgentError.cancelled))
                    continuation.finish()
                } catch {
                    continuation.yield(.error(error))
                    continuation.finish()
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    // MARK: - Private

    private func buildMessages(history: ChatHistory) -> [Message] {
        var messages: [Message] = []
        if let systemPrompt {
            messages.append(.system(SystemMessage(systemPrompt)))
        }
        messages.append(contentsOf: history.all)
        return messages
    }

    private func streamOneStep(
        messages: [Message],
        continuation: AsyncStream<AgentEvent>.Continuation
    ) async throws -> AIMessage {
        let modelStream = model.stream(messages: messages, tools: tools)

        var contentText = ""
        var toolCallBuilders: [String: ToolCallBuilder] = [:]
        var toolCallOrder: [String] = []

        for try await chunk in modelStream {
            switch chunk {
            case .token(let text):
                contentText += text
                continuation.yield(.token(text))

            case .toolCallStart(let id, let name):
                toolCallBuilders[id] = ToolCallBuilder(id: id, name: name)
                toolCallOrder.append(id)

            case .toolCallDelta(let id, let delta):
                toolCallBuilders[id]?.arguments += delta

            case .toolCallEnd:
                break

            case .done:
                break
            }
        }

        let toolCalls = toolCallOrder.compactMap { id -> ToolCall? in
            guard let builder = toolCallBuilders[id] else { return nil }
            return ToolCall(id: builder.id, name: builder.name, arguments: builder.arguments)
        }

        return AIMessage(content: contentText, toolCalls: toolCalls)
    }
}

// MARK: - ToolCallBuilder

private struct ToolCallBuilder {
    let id: String
    let name: String
    var arguments: String = ""
}
