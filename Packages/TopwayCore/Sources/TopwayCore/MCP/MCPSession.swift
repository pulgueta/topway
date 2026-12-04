/// A session of the MCP server. It belongs to the token that opened it, so a new token, also
/// the token of another account, opens a new session.
struct MCPSession: Equatable, Sendable {
    /// The `Mcp-Session-Id` header of the server. `nil` when the server keeps no session.
    let id: String?
    /// The protocol version that the server selected.
    let protocolVersion: String
    let token: String
}
