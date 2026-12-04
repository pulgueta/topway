import Foundation

/// Calls tools of the Railway MCP server with the access token of Sign in with Railway.
///
/// It uses the Streamable HTTP transport of MCP: each message is a JSON-RPC 2.0 POST, and the
/// server answers with JSON or with an event stream. The first call opens a session
/// (`initialize`, then `notifications/initialized`). Later calls with the same token use it.
///
/// The errors are `RailwayError` values, as for the GraphQL API. A 401 answer is
/// `RailwayError.unauthorized`, so `AppState.withAccessToken` refreshes the token and calls
/// one more time. A session that the server ended (404, or 400 about the session) opens again
/// one time. The server did not run a request that it refused, so a retry cannot repeat it.
public actor RailwayMCPClient {
    static let endpoint = "https://mcp.railway.com/mcp"
    static let protocolVersion = "2025-06-18"
    /// The seconds that the handshake can wait for data.
    static let handshakeTimeout: TimeInterval = 30

    private let urlSession: URLSession
    private let clientVersion: String
    private var session: MCPSession?
    private var nextRequestID = 1

    /// - Parameter clientVersion: The version of Topway, for the `clientInfo` of the
    ///   handshake.
    public init(session: URLSession = .shared, clientVersion: String = "0") {
        urlSession = session
        self.clientVersion = clientVersion
    }

    /// A session that the server does not know now. `error` is the error to show when the
    /// session opened again and ended again.
    private struct SessionEnded: Error {
        let error: RailwayError
    }

    /// Calls one tool and gives its result. A failed tool is a result with `isError`, not an
    /// error.
    /// - Parameter timeout: The seconds that the request can wait for data.
    func callTool(
        _ name: String, arguments: [String: JSONValue], token: String, timeout: TimeInterval
    ) async throws -> MCPToolResult {
        let params = JSONValue.object(["name": .string(name), "arguments": .object(arguments)])
        var hasOpenedAgain = false
        while true {
            // The handshake is in the retry too: the server can end the new session before
            // `notifications/initialized`. `SessionEnded` never leaves this function.
            do {
                let current = try await openSession(token: token)
                do {
                    return try await send(
                        "tools/call", params: params, in: current, token: token,
                        timeout: timeout)
                } catch let ended as SessionEnded {
                    forget(current)
                    throw ended
                }
            } catch let ended as SessionEnded {
                guard !hasOpenedAgain else { throw ended.error }
                hasOpenedAgain = true
            }
        }
    }

    // MARK: - Session

    private func openSession(token: String) async throws -> MCPSession {
        if let session, session.token == token {
            return session
        }

        let params = JSONValue.object([
            "protocolVersion": .string(Self.protocolVersion),
            "capabilities": .object([:]),
            "clientInfo": .object(["name": "Topway", "version": .string(clientVersion)]),
        ])
        let (result, response): (InitializeResult, HTTPURLResponse) = try await exchange(
            "initialize", params: params, in: nil, token: token, timeout: Self.handshakeTimeout)
        let opened = MCPSession(
            id: response.value(forHTTPHeaderField: "Mcp-Session-Id"),
            protocolVersion: result.protocolVersion ?? Self.protocolVersion,
            token: token)
        // The server answers 202 Accepted, with no body.
        _ = try await post(
            .notification("notifications/initialized"), in: opened, token: token,
            timeout: Self.handshakeTimeout)
        session = opened
        return opened
    }

    /// Forgets a session that the server ended. A newer session stays.
    private func forget(_ ended: MCPSession) {
        if session == ended {
            session = nil
        }
    }

    // MARK: - Requests

    private func send<Result: Decodable>(
        _ method: String, params: JSONValue, in session: MCPSession, token: String,
        timeout: TimeInterval
    ) async throws -> Result {
        try await exchange(method, params: params, in: session, token: token, timeout: timeout).0
    }

    /// Sends one request and reads its response from the body.
    private func exchange<Result: Decodable>(
        _ method: String, params: JSONValue, in session: MCPSession?, token: String,
        timeout: TimeInterval
    ) async throws -> (Result, HTTPURLResponse) {
        let id = nextRequestID
        nextRequestID += 1
        let (body, response) = try await post(
            .request(id: id, method: method, params: params), in: session, token: token,
            timeout: timeout)

        let message: JSONRPCResponse<Result>
        do {
            message = try MCPResponseBody.response(
                to: id, in: body, contentType: response.value(forHTTPHeaderField: "Content-Type"))
        } catch is MCPResponseBody.MissingResponse {
            throw RailwayError.unknown
        } catch {
            throw RailwayError.decodingError(error)
        }

        // Railway answered with a message, as a GraphQL error does.
        if let error = message.error {
            throw RailwayError.graphQLError(error.message)
        }
        guard let result = message.result else { throw RailwayError.unknown }
        return (result, response)
    }

    private func post(
        _ message: JSONRPCRequest, in session: MCPSession?, token: String,
        timeout: TimeInterval
    ) async throws -> (Data, HTTPURLResponse) {
        guard let url = URL(string: Self.endpoint) else { throw RailwayError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let session {
            if let id = session.id {
                request.setValue(id, forHTTPHeaderField: "Mcp-Session-Id")
            }
            request.setValue(session.protocolVersion, forHTTPHeaderField: "MCP-Protocol-Version")
        }

        request.httpBody = try JSONEncoder().encode(message)

        do {
            let (data, response) = try await urlSession.data(for: request)
            guard let response = response as? HTTPURLResponse else { throw RailwayError.unknown }
            try validate(response, body: data, hasSession: session?.id != nil)
            return (data, response)
        } catch let error as RailwayError {
            throw error
        } catch let error as SessionEnded {
            throw error
        } catch {
            throw RailwayError(transportFailure: error)
        }
    }

    private func validate(_ response: HTTPURLResponse, body: Data, hasSession: Bool) throws {
        let status = response.statusCode
        guard !(200..<300).contains(status) else { return }

        let message = MCPResponseBody.errorMessage(
            in: body, contentType: response.value(forHTTPHeaderField: "Content-Type"))
        let error =
            switch status {
            case 401: RailwayError.unauthorized
            case 429:
                RailwayError.rateLimited(
                    retryAfter: response.value(forHTTPHeaderField: "Retry-After"))
            default: RailwayError.httpStatus(status, message: message)
            }

        // MCP: a server answers 404 to a session that it ended. Some servers answer 400 with
        // a message about the session.
        let isAboutSession = message?.localizedCaseInsensitiveContains("session") == true
        if hasSession, status == 404 || (status == 400 && isAboutSession) {
            throw SessionEnded(error: error)
        }
        throw error
    }
}

/// The part of the `initialize` result that Topway reads.
private struct InitializeResult: Decodable {
    let protocolVersion: String?
}
