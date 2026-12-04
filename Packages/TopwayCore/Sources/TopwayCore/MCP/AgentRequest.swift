/// One message to Railway's agent (`railway-agent`).
public struct AgentRequest: Equatable, Sendable {
    public let scope: AgentScope
    public let message: String
    /// The thread of an earlier answer. `nil` starts a new conversation.
    public let threadId: String?

    public init(scope: AgentScope, message: String, threadId: String?) {
        self.scope = scope
        self.message = message
        self.threadId = threadId
    }

    /// The tool arguments. A value that is not set is not sent.
    var arguments: [String: JSONValue] {
        var arguments: [String: JSONValue] = [
            "projectId": .string(scope.projectId),
            "environmentId": .string(scope.environmentId),
            "message": .string(message),
        ]
        if let serviceId = scope.serviceId {
            arguments["serviceId"] = .string(serviceId)
        }
        if let threadId {
            arguments["threadId"] = .string(threadId)
        }
        return arguments
    }
}
