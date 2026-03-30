import Foundation

// MARK: - DeepSeek Mapping

enum DeepSeekMapper {
    struct StreamState {
        var toolCalls: [Int: ToolCallState] = [:]
    }

    struct ToolCallState {
        var id: String?
        var name: String?
        var bufferedArguments = ""
        var didEmitStart = false
        var didEmitEnd = false
    }

    static func mapMessages(_ messages: [Message]) -> [[String: Any]] {
        messages.compactMap { message in
            switch message {
            case .system(let msg):
                return ["role": "system", "content": msg.content]

            case .human(let msg):
                let content = mapContent(msg.content)
                return ["role": "user", "content": content]

            case .ai(let msg):
                var result: [String: Any] = ["role": "assistant"]
                if !msg.content.isEmpty {
                    result["content"] = msg.content
                }
                if !msg.toolCalls.isEmpty {
                    result["tool_calls"] = msg.toolCalls.map { call in
                        [
                            "id": call.id,
                            "type": "function",
                            "function": [
                                "name": call.name,
                                "arguments": call.arguments
                            ] as [String: Any]
                        ] as [String: Any]
                    }
                }
                return result

            case .tool(let msg):
                return [
                    "role": "tool",
                    "tool_call_id": msg.toolCallID,
                    "content": msg.content
                ]
            }
        }
    }

    static func mapContent(_ blocks: [ContentBlock]) -> Any {
        let textBlocks = blocks.compactMap(\.textValue)

        if textBlocks.count == 1 {
            return textBlocks[0]
        }

        if textBlocks.isEmpty {
            return ""
        }

        return textBlocks.map { text in
            ["type": "text", "text": text]
        }
    }

    static func mapTools(_ tools: [any ToolProtocol]) -> [[String: Any]] {
        tools.map { tool in
            [
                "type": "function",
                "function": [
                    "name": tool.name,
                    "description": tool.description,
                    "parameters": tool.schema.toJSONObject()
                ] as [String: Any]
            ]
        }
    }

    static func parseResponse(data: Data) throws -> AIMessage {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let choice = choices.first,
              let message = choice["message"] as? [String: Any] else {
            throw AgentError.modelResponseInvalid
        }

        let content = parseContent(message["content"])
        var toolCalls: [ToolCall] = []

        if let rawCalls = message["tool_calls"] as? [[String: Any]] {
            for call in rawCalls {
                guard let id = call["id"] as? String,
                      let function = call["function"] as? [String: Any],
                      let name = function["name"] as? String else { continue }
                let arguments = function["arguments"] as? String ?? "{}"
                toolCalls.append(ToolCall(id: id, name: name, arguments: arguments))
            }
        }

        return AIMessage(content: content, toolCalls: toolCalls)
    }

    private static func parseContent(_ rawContent: Any?) -> String {
        if let text = rawContent as? String {
            return text
        }

        guard let blocks = rawContent as? [[String: Any]] else {
            return ""
        }

        return blocks.compactMap { block in
            switch block["type"] as? String {
            case "text":
                return block["text"] as? String
            case "refusal":
                return block["refusal"] as? String
            default:
                return nil
            }
        }.joined()
    }

    static func parseStreamChunk(
        data: String,
        state: inout StreamState
    ) -> [ModelChunk] {
        guard data != "[DONE]",
              let jsonData = data.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let choice = choices.first,
              let delta = choice["delta"] as? [String: Any] else {
            if data == "[DONE]" {
                return [.done]
            }
            return []
        }

        var chunks: [ModelChunk] = []

        if let content = delta["content"] as? String, !content.isEmpty {
            chunks.append(.token(content))
        }

        if let toolCalls = delta["tool_calls"] as? [[String: Any]] {
            for call in toolCalls {
                let index = call["index"] as? Int ?? 0
                var toolState = state.toolCalls[index] ?? ToolCallState()

                let id = call["id"] as? String
                let function = call["function"] as? [String: Any]
                let name = function?["name"] as? String
                let arguments = function?["arguments"] as? String

                if let id, !id.isEmpty {
                    toolState.id = id
                }

                if let name, !name.isEmpty {
                    toolState.name = name
                }

                if let arguments, !arguments.isEmpty {
                    toolState.bufferedArguments += arguments
                }

                if !toolState.didEmitStart,
                   let resolvedID = toolState.id,
                   let resolvedName = toolState.name {
                    toolState.didEmitStart = true
                    chunks.append(.toolCallStart(id: resolvedID, name: resolvedName))

                    if !toolState.bufferedArguments.isEmpty {
                        chunks.append(.toolCallDelta(
                            id: resolvedID,
                            argumentsDelta: toolState.bufferedArguments
                        ))
                        toolState.bufferedArguments = ""
                    }
                } else if toolState.didEmitStart,
                          let resolvedID = toolState.id,
                          let arguments,
                          !arguments.isEmpty {
                    chunks.append(.toolCallDelta(id: resolvedID, argumentsDelta: arguments))
                }

                state.toolCalls[index] = toolState
            }
        }

        let finishReason = choice["finish_reason"] as? String
        if finishReason == "tool_calls" {
            let activeIndexes = state.toolCalls.keys.sorted()
            for index in activeIndexes {
                guard var toolState = state.toolCalls[index],
                      toolState.didEmitStart,
                      !toolState.didEmitEnd,
                      let id = toolState.id else { continue }
                toolState.didEmitEnd = true
                state.toolCalls[index] = toolState
                chunks.append(.toolCallEnd(id: id))
            }
            chunks.append(.done)
        } else if finishReason == "stop" || finishReason == "length" {
            chunks.append(.done)
        }

        return chunks
    }
}
