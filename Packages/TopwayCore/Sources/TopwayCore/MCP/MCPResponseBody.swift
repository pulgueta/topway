import Foundation

/// Finds the response to one request in the body of an MCP answer. The server sends a JSON
/// object, or an event stream that can also hold its own requests and notifications.
enum MCPResponseBody {
    /// The event stream has no response to the request.
    struct MissingResponse: Error {}

    static func response<Result: Decodable>(
        to requestID: Int, in body: Data, contentType: String?
    ) throws -> JSONRPCResponse<Result> {
        let decoder = JSONDecoder()
        let messages =
            contentType?.lowercased().hasPrefix("text/event-stream") == true
            ? ServerSentEvents.messages(in: String(decoding: body, as: UTF8.self)).map {
                Data($0.utf8)
            }
            : [body]

        // A JSON body also must have the ID of the request, as an event does.
        for data in messages {
            guard let envelope = try? decoder.decode(JSONRPCEnvelope.self, from: data),
                envelope.isResponse(to: requestID)
            else { continue }
            return try decoder.decode(JSONRPCResponse<Result>.self, from: data)
        }
        throw MissingResponse()
    }

    /// The error message in the body of a failed answer, when it has one.
    static func errorMessage(in body: Data, contentType: String?) -> String? {
        let decoder = JSONDecoder()
        let candidates =
            contentType?.lowercased().hasPrefix("text/event-stream") == true
            ? ServerSentEvents.messages(in: String(decoding: body, as: UTF8.self)).map {
                Data($0.utf8)
            }
            : [body]
        return candidates.lazy.compactMap {
            try? decoder.decode(JSONRPCResponse<JSONValue>.self, from: $0).error?.message
        }.first
    }
}
