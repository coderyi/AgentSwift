import Foundation

// MARK: - ToolProtocol

public protocol ToolProtocol: Sendable {
    var name: String { get }
    var description: String { get }
    var schema: JSONSchema { get }
    func run(arguments: ToolArguments) async throws -> String
}

// MARK: - ToolArguments

public struct ToolArguments: Sendable {
    public let raw: String
    private let parsed: [String: JSONValue]

    public init(raw: String) {
        self.raw = raw
        if let data = raw.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            self.parsed = obj.mapValues { JSONValue.from($0) }
        } else {
            self.parsed = [:]
        }
    }

    public subscript(key: String) -> JSONValue? {
        parsed[key]
    }

    public func string(_ key: String) -> String? {
        parsed[key]?.stringValue
    }

    public func number(_ key: String) -> Double? {
        parsed[key]?.numberValue
    }

    public func int(_ key: String) -> Int? {
        parsed[key]?.intValue
    }

    public func bool(_ key: String) -> Bool? {
        parsed[key]?.boolValue
    }

    public func decode<T: Decodable>(_ type: T.Type) throws -> T {
        let data = Data(raw.utf8)
        return try JSONDecoder().decode(type, from: data)
    }
}
