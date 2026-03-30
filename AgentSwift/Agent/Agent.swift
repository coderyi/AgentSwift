import Foundation

// MARK: - Agent

public final class Agent: @unchecked Sendable {
    private let model: any ModelProtocol
    private let tools: [any ToolProtocol]
    private let systemPrompt: String?
    private let maxSteps: Int
    private let history: ChatHistory
    private let loop: AgentLoop
    private let executionLock = NSLock()
    private var isExecuting = false

    public init(
        model: Model,
        tools: [any ToolProtocol] = [],
        system: String? = nil,
        maxSteps: Int = 8
    ) {
        let provider = model.provider
        self.model = provider
        self.tools = tools
        self.systemPrompt = system
        self.maxSteps = maxSteps
        self.history = ChatHistory()
        self.loop = AgentLoop(
            model: provider,
            tools: tools,
            maxSteps: maxSteps,
            systemPrompt: system
        )
    }

    /// Run the agent with a single input, returns the final result.
    public func run(_ input: String) async throws -> AgentResult {
        try beginExecution()
        defer { endExecution() }
        return try await loop.run(input: input, history: history)
    }

    /// Stream the agent execution, yielding events as they occur.
    public func stream(_ input: String) -> AsyncStream<AgentEvent> {
        do {
            try beginExecution()
        } catch {
            return AsyncStream { continuation in
                continuation.yield(.error(error))
                continuation.finish()
            }
        }

        let baseStream = loop.stream(input: input, history: history)
        return AsyncStream { continuation in
            let task = Task { [weak self] in
                defer { self?.endExecution() }

                for await event in baseStream {
                    continuation.yield(event)
                }

                continuation.finish()
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    /// Reset the conversation history.
    public func reset() {
        guard !executionInProgress else { return }
        history.reset()
    }

    /// Export the current conversation history.
    public var messages: [Message] {
        history.export()
    }

    private var executionInProgress: Bool {
        executionLock.lock()
        defer { executionLock.unlock() }
        return isExecuting
    }

    private func beginExecution() throws {
        executionLock.lock()
        defer { executionLock.unlock() }

        guard !isExecuting else {
            throw AgentError.concurrentExecution
        }

        isExecuting = true
    }

    private func endExecution() {
        executionLock.lock()
        defer { executionLock.unlock() }
        isExecuting = false
    }
}
