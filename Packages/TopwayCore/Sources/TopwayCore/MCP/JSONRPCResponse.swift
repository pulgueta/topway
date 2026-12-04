/// The response of the MCP server to one request: a result or an error.
struct JSONRPCResponse<Result: Decodable>: Decodable {
    let result: Result?
    let error: JSONRPCError?
}

struct JSONRPCError: Decodable, Sendable {
    let code: Int
    let message: String
}

/// The fields that tell which message an event of the stream holds. The server can send its
/// own requests and notifications before the response. They have a `method`.
struct JSONRPCEnvelope: Decodable {
    let id: JSONValue?
    let method: String?

    func isResponse(to requestID: Int) -> Bool {
        guard method == nil else { return false }
        return id == .number(Double(requestID)) || id == .string(String(requestID))
    }
}
