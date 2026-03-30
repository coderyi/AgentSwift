import Foundation

// MARK: - HTTPClient

struct HTTPClient: Sendable {
    static let shared = HTTPClient()
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - JSON Request

    func jsonRequest(
        url: String,
        headers: [String: String],
        body: [String: Any]
    ) async throws -> Data {
        guard let requestURL = URL(string: url) else {
            throw AgentError.modelRequestFailed("Invalid URL: \(url)")
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw AgentError.modelRequestFailed("Invalid response")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw AgentError.modelRequestFailed(
                "HTTP \(httpResponse.statusCode)"
            )
        }

        return data
    }

    // MARK: - SSE Stream

    func sseStream(
        url: String,
        headers: [String: String],
        body: [String: Any]
    ) -> AsyncThrowingStream<SSEEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let requestURL = URL(string: url) else {
                        continuation.finish(throwing: AgentError.modelRequestFailed("Invalid URL: \(url)"))
                        return
                    }

                    var request = URLRequest(url: requestURL)
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    for (key, value) in headers {
                        request.setValue(value, forHTTPHeaderField: key)
                    }
                    request.httpBody = try JSONSerialization.data(withJSONObject: body)

                    let (bytes, response) = try await session.bytes(for: request)

                    guard let httpResponse = response as? HTTPURLResponse,
                          (200...299).contains(httpResponse.statusCode) else {
                        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
                        continuation.finish(throwing: AgentError.modelRequestFailed("HTTP \(statusCode)"))
                        return
                    }

                    var currentEvent: String?
                    var currentData = ""

                    for try await line in bytes.lines {
                        if Task.isCancelled {
                            continuation.finish(throwing: AgentError.cancelled)
                            return
                        }

                        if line.isEmpty {
                            if !currentData.isEmpty {
                                let event = SSEEvent(
                                    event: currentEvent,
                                    data: currentData.trimmingCharacters(in: .newlines)
                                )
                                continuation.yield(event)
                                currentEvent = nil
                                currentData = ""
                            }
                            continue
                        }

                        if line.hasPrefix("event:") {
                            currentEvent = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                        } else if line.hasPrefix("data:") {
                            // Flush previous event if we get a new data line without a blank line separator.
                            // Some providers (e.g. DeepSeek) send SSE events separated by \n instead of \n\n.
                            if !currentData.isEmpty {
                                let event = SSEEvent(
                                    event: currentEvent,
                                    data: currentData.trimmingCharacters(in: .newlines)
                                )
                                continuation.yield(event)
                                currentEvent = nil
                                currentData = ""
                            }

                            let data = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                            currentData = data
                        }
                    }

                    // Flush any remaining buffered data when the stream ends
                    if !currentData.isEmpty {
                        let event = SSEEvent(
                            event: currentEvent,
                            data: currentData.trimmingCharacters(in: .newlines)
                        )
                        continuation.yield(event)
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

// MARK: - SSEEvent

struct SSEEvent: Sendable {
    let event: String?
    let data: String
}
