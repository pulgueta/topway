/// One conversation with Railway's agent about one scope. Topway keeps it in memory only.
public struct AgentConversation: Equatable, Sendable {
    public enum Role: Equatable, Sendable {
        /// A message of the user.
        case question
        case answer
        /// The agent answered that its tool failed.
        case problem
        /// The request failed before an answer, for example with no connection. The text is
        /// the error.
        case failure
        /// A note of Topway, for example after the user stopped waiting.
        case note
    }

    public struct Entry: Identifiable, Equatable, Sendable {
        public let id: Int
        public let role: Role
        public let text: String

        /// What VoiceOver says when the entry shows. `nil` for a message of the user and a note,
        /// which show because the user acted.
        public var announcement: String? {
            switch role {
            case .answer: "Railway's agent answered."
            case .problem: "Railway's agent did not complete the task."
            case .failure: "No answer from Railway's agent. \(text)"
            case .question, .note: nil
            }
        }
    }

    public private(set) var entries: [Entry] = []
    /// The thread of the last answer that had one. The next message continues it.
    public private(set) var threadId: String?
    /// `true` from a message until its answer, its failure or a stop.
    public private(set) var isWaiting = false

    public init() {}

    /// The agent can change the environment, so the user sees a warning before the first
    /// message of each conversation.
    public var needsChangeWarning: Bool {
        entries.isEmpty
    }

    /// The number of answers and problems. A higher value means that the agent ended a task,
    /// so it can have changed the variables or deployed.
    public var replyCount: Int {
        entries.count { $0.role == .answer || $0.role == .problem }
    }

    /// Adds the message of the user and gives the request that continues the thread.
    public mutating func ask(_ message: String, in scope: AgentScope) -> AgentRequest {
        append(.question, message)
        isWaiting = true
        return AgentRequest(scope: scope, message: message, threadId: threadId)
    }

    /// Adds the answer. An answer after a stop changes nothing.
    public mutating func receive(_ reply: AgentReply) {
        guard isWaiting else { return }
        isWaiting = false
        if let replyThread = reply.threadId {
            threadId = replyThread
        }
        let text = reply.text.isEmpty ? "Railway's agent sent no text." : reply.text
        append(reply.isError ? .problem : .answer, text)
    }

    /// Ends the wait with the error of a failed request. The conversation keeps it, so the user
    /// sees it also after the screen closes. A failure after a stop changes nothing.
    public mutating func fail(_ message: String) {
        guard isWaiting else { return }
        isWaiting = false
        append(.failure, message)
    }

    /// Ends the wait. Topway stops the request, but Railway's agent can continue.
    public mutating func stop() {
        guard isWaiting else { return }
        isWaiting = false
        append(.note, "You stopped waiting. Railway's agent can continue the task on Railway.")
    }

    private mutating func append(_ role: Role, _ text: String) {
        entries.append(Entry(id: entries.count, role: role, text: text))
    }
}
