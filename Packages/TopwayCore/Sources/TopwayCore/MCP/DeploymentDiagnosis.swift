/// The answer of Railway to "Explain this failure".
public enum DeploymentDiagnosis: Equatable, Sendable {
    /// The text of Railway: the root cause, the analysis and the suggested fixes.
    case available(String)
    /// Railway has no diagnosis, for example because it did not make one yet. `message` is
    /// the text of Railway, when it sent one.
    case unavailable(message: String?)

    init(_ result: MCPToolResult) {
        let text = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if result.isError || text.isEmpty {
            self = .unavailable(message: text.isEmpty ? nil : text)
        } else {
            self = .available(text)
        }
    }
}
