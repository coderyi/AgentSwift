import Foundation

// MARK: - AgentError

public enum AgentError: Error, Sendable {
    case modelRequestFailed(String)
    case modelResponseInvalid
    case toolNotFound(String)
    case toolArgumentsInvalid(String)
    case toolExecutionFailed(String)
    case concurrentExecution
    case maxStepsExceeded
    case cancelled
}

extension AgentError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .modelRequestFailed(let reason):
            return "Model request failed: \(reason)"
        case .modelResponseInvalid:
            return "Model returned an invalid response"
        case .toolNotFound(let name):
            return "Tool not found: \(name)"
        case .toolArgumentsInvalid(let reason):
            return "Invalid tool arguments: \(reason)"
        case .toolExecutionFailed(let reason):
            return "Tool execution failed: \(reason)"
        case .concurrentExecution:
            return "Agent already has an execution in progress"
        case .maxStepsExceeded:
            return "Agent exceeded maximum number of steps"
        case .cancelled:
            return "Agent execution was cancelled"
        }
    }
}
