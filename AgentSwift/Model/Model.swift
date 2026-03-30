import Foundation

// MARK: - Model

public enum Model: Sendable {
    case deepSeek(DeepSeekModel)
    case custom(any ModelProtocol)
}

extension Model {
    var provider: any ModelProtocol {
        switch self {
        case .deepSeek(let model): return model
        case .custom(let model): return model
        }
    }
}

// MARK: - Convenience Initializers

extension Model {
    public static func deepSeek(
        apiKey: String,
        model: String = "deepseek-chat",
        baseURL: String? = nil,
        maxTokens: Int = 4096
    ) -> Model {
        .deepSeek(DeepSeekModel(
            apiKey: apiKey,
            model: model,
            baseURL: baseURL,
            maxTokens: maxTokens
        ))
    }
}
