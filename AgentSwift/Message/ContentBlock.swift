import Foundation

// MARK: - ContentBlock

public enum ContentBlock: Codable, Sendable {
    case text(String)
    case image(ImageContent)

    public var textValue: String? {
        if case .text(let text) = self { return text }
        return nil
    }
}

// MARK: - ImageContent

public struct ImageContent: Codable, Sendable {
    public let url: String
    public let detail: Detail?

    public enum Detail: String, Codable, Sendable {
        case low
        case high
        case auto
    }

    public init(url: String, detail: Detail? = nil) {
        self.url = url
        self.detail = detail
    }
}
