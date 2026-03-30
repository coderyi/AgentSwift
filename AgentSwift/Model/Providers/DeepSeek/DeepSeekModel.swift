import Foundation

// MARK: - DeepSeekModel

public struct DeepSeekModel: ModelProtocol, Sendable {
    public let apiKey: String
    public let model: String
    public let baseURL: String
    public let maxTokens: Int

    public init(
        apiKey: String,
        model: String = "deepseek-chat",
        baseURL: String? = nil,
        maxTokens: Int = 4096
    ) {
        self.apiKey = apiKey
        self.model = model
        self.baseURL = baseURL ?? "https://api.deepseek.com"
        self.maxTokens = maxTokens
    }

    private var headers: [String: String] {
        [
            "Authorization": "Bearer \(apiKey)"
        ]
    }

    private var supportsToolCalling: Bool {
        model.lowercased() != "deepseek-reasoner"
    }

    private func validateTools(_ tools: [any ToolProtocol]) throws {
        guard supportsToolCalling || tools.isEmpty else {
            throw AgentError.modelRequestFailed(
                "DeepSeek model '\(model)' does not support tool calling. Use deepseek-chat for agents with tools."
            )
        }
    }

    private func buildBody(
        messages: [Message],
        tools: [any ToolProtocol],
        stream: Bool
    ) -> [String: Any] {
        var body: [String: Any] = [
            "model": model,
            "messages": DeepSeekMapper.mapMessages(messages),
            "max_tokens": maxTokens
        ]

        if !tools.isEmpty {
            body["tools"] = DeepSeekMapper.mapTools(tools)
        }

        if stream {
            body["stream"] = true
        }

        return body
    }

    // MARK: - ModelProtocol

    public func generate(
        messages: [Message],
        tools: [any ToolProtocol]
    ) async throws -> AIMessage {
        try validateTools(tools)

        let url = "\(baseURL)/chat/completions"
        let body = buildBody(messages: messages, tools: tools, stream: false)
        let data = try await HTTPClient.shared.jsonRequest(
            url: url,
            headers: headers,
            body: body
        )
        return try DeepSeekMapper.parseResponse(data: data)
    }

    public func stream(
        messages: [Message],
        tools: [any ToolProtocol]
    ) -> AsyncThrowingStream<ModelChunk, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var state = DeepSeekMapper.StreamState()
                    try validateTools(tools)

                    let url = "\(baseURL)/chat/completions"
                    let body = buildBody(messages: messages, tools: tools, stream: true)
                    let sseStream = HTTPClient.shared.sseStream(
                        url: url,
                        headers: headers,
                        body: body
                    )

                    for try await event in sseStream {
                        let chunks = DeepSeekMapper.parseStreamChunk(
                            data: event.data,
                            state: &state
                        )
                        for chunk in chunks {
                            continuation.yield(chunk)
                        }
                    }

                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}
