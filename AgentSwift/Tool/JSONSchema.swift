import Foundation

// MARK: - JSONSchema

public struct JSONSchema: Sendable {
    public let type: String
    public let description: String?
    public let properties: [String: Property]?
    public let required: [String]?

    public init(
        type: String = "object",
        description: String? = nil,
        properties: [String: Property]? = nil,
        required: [String]? = nil
    ) {
        self.type = type
        self.description = description
        self.properties = properties
        self.required = required
    }

    public struct Property: Sendable {
        public let type: String
        public let description: String?
        public let enumValues: [String]?

        public init(type: String, description: String? = nil, enumValues: [String]? = nil) {
            self.type = type
            self.description = description
            self.enumValues = enumValues
        }
    }

    public static let empty = JSONSchema()
}

// MARK: - JSON Serialization

extension JSONSchema {
    func toJSONObject() -> [String: Any] {
        var result: [String: Any] = ["type": type]
        if let description { result["description"] = description }
        if let properties {
            var props: [String: Any] = [:]
            for (key, value) in properties {
                var prop: [String: Any] = ["type": value.type]
                if let desc = value.description { prop["description"] = desc }
                if let enums = value.enumValues { prop["enum"] = enums }
                props[key] = prop
            }
            result["properties"] = props
        }
        if let required { result["required"] = required }
        return result
    }
}

// MARK: - JSONValue

public enum JSONValue: Sendable {
    case string(String)
    case number(Double)
    case int(Int)
    case bool(Bool)
    case null
    case array([JSONValue])
    case object([String: JSONValue])

    public var stringValue: String? {
        if case .string(let v) = self { return v }
        return nil
    }

    public var numberValue: Double? {
        switch self {
        case .number(let v): return v
        case .int(let v): return Double(v)
        default: return nil
        }
    }

    public var intValue: Int? {
        if case .int(let v) = self { return v }
        return nil
    }

    public var boolValue: Bool? {
        if case .bool(let v) = self { return v }
        return nil
    }

    public var arrayValue: [JSONValue]? {
        if case .array(let v) = self { return v }
        return nil
    }

    public var objectValue: [String: JSONValue]? {
        if case .object(let v) = self { return v }
        return nil
    }
}

// MARK: - JSONValue Parsing

extension JSONValue {
    static func from(_ any: Any) -> JSONValue {
        switch any {
        case let string as String:
            return .string(string)
        case let number as NSNumber:
            if CFBooleanGetTypeID() == CFGetTypeID(number) {
                return .bool(number.boolValue)
            }
            if number.doubleValue == Double(number.intValue) {
                return .int(number.intValue)
            }
            return .number(number.doubleValue)
        case let array as [Any]:
            return .array(array.map { JSONValue.from($0) })
        case let dict as [String: Any]:
            return .object(dict.mapValues { JSONValue.from($0) })
        case is NSNull:
            return .null
        default:
            return .null
        }
    }
}
