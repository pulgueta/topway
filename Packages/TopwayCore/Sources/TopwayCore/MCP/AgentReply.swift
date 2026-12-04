import Foundation

/// The answer of Railway's agent to one message.
public struct AgentReply: Equatable, Sendable {
    public let text: String
    /// The thread to continue the conversation. `nil` when the answer has none.
    public let threadId: String?
    /// `true` when the tool failed. The text then says why.
    public let isError: Bool

    public init(text: String, threadId: String?, isError: Bool) {
        self.text = text
        self.threadId = threadId
        self.isError = isError
    }

    init(_ result: MCPToolResult) {
        let text = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.init(
            text: text,
            threadId: Self.threadId(in: result.structuredContent)
                ?? Self.threadId(inJSONText: text) ?? Self.threadId(inText: text),
            isError: result.isError)
    }

    private static func threadId(in value: JSONValue?) -> String? {
        guard case .object(let fields) = value, case .string(let id) = fields["threadId"],
            !id.isEmpty
        else { return nil }
        return id
    }

    private static func threadId(inJSONText text: String) -> String? {
        guard text.hasPrefix("{"),
            let value = try? JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
        else { return nil }
        return threadId(in: value)
    }

    /// Words that say that there is no thread. They are not a thread.
    private static let placeholders: Set<String> = ["null", "none", "nil", "undefined"]

    /// For example "threadId: abc-123", "Thread ID: `abc`" or "**threadId**: abc".
    private static func threadId(inText text: String) -> String? {
        let pattern = /(?i)thread[ _-]?id[*`"']*\s*[:=]\s*[*`"']*([A-Za-z0-9_-]+)/
        return text.matches(of: pattern).lazy.map { String($0.output.1) }
            .first { !placeholders.contains($0.lowercased()) }
    }
}
