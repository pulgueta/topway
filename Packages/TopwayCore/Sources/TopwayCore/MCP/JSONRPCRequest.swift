/// One JSON-RPC 2.0 message from Topway to the MCP server. A notification has no ID, and the
/// server sends no response to it.
struct JSONRPCRequest: Encodable, Sendable {
    let jsonrpc = "2.0"
    let id: Int?
    let method: String
    let params: JSONValue?

    static func request(id: Int, method: String, params: JSONValue) -> JSONRPCRequest {
        JSONRPCRequest(id: id, method: method, params: params)
    }

    static func notification(_ method: String) -> JSONRPCRequest {
        JSONRPCRequest(id: nil, method: method, params: nil)
    }
}
