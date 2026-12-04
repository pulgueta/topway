import Foundation
import Testing

@testable import TopwayCore

/// Replies of the Railway MCP server. The client numbers its requests from 1, and a
/// notification has no number.
private enum MCPReply {
    static func initialize(id: Int = 1, sessionID: String = "s1", events: Bool = true)
        -> StubReply
    {
        let message =
            #"{"jsonrpc":"2.0","id":\#(id),"result":{"protocolVersion":"2025-06-18","#
            + #""capabilities":{"tools":{}},"serverInfo":{"name":"railway","version":"1.0.0"}}}"#
        return reply(message, events: events, headers: ["mcp-session-id": sessionID])
    }

    static let initialized = StubReply(status: 202, body: "")

    static func tool(id: Int, text: String = "Root cause", events: Bool = true) -> StubReply {
        let message =
            #"{"jsonrpc":"2.0","id":\#(id),"result":{"content":[{"type":"text","text":"\#(text)"}],"#
            + #""isError":false}}"#
        return reply(message, events: events)
    }

    static func reply(_ message: String, events: Bool, headers: [String: String] = [:])
        -> StubReply
    {
        var headers = headers
        headers["Content-Type"] = events ? "text/event-stream" : "application/json"
        return StubReply(
            headers: headers, body: events ? "event: message\ndata: \(message)\n\n" : message)
    }
}

struct RailwayMCPClientTests {
    private let endpoint = "https://mcp.railway.com/mcp"

    private func diagnose(with client: RailwayMCPClient, token: String = "secret") async throws
        -> DeploymentDiagnosis
    {
        try await client.deploymentDiagnosis(projectId: "p1", deploymentId: "d1", token: token)
    }

    @Test("The first call initializes a session, then calls the tool in that session")
    func handshake() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized, MCPReply.tool(id: 2, text: "Root cause"))

        let diagnosis = try await diagnose(with: RailwayMCPClient(session: server.session))

        #expect(diagnosis == .available("Root cause"))
        let requests = server.requests
        #expect(
            requests.map(\.rpcMethod) == ["initialize", "notifications/initialized", "tools/call"])
        #expect(requests.map(\.rpcID) == [1, nil, 2])
        #expect(requests.map(\.mcpSessionID) == [nil, "s1", "s1"])
        #expect(requests.map(\.mcpProtocolVersion) == [nil, "2025-06-18", "2025-06-18"])
        for request in requests {
            #expect(request.url?.absoluteString == endpoint)
            #expect(request.method == "POST")
            #expect(request.authorization == "Bearer secret")
            #expect(request.contentType == "application/json")
            #expect(request.accept == "application/json, text/event-stream")
        }
        let initialize = try #require(requests.first?.rpcParamsJSON)
        #expect(initialize.contains(#""protocolVersion":"2025-06-18""#))
        #expect(initialize.contains(#""clientInfo":{"name":"Topway","#))
        #expect(
            requests.last?.rpcParamsJSON
                == #"{"arguments":{"deploymentId":"d1","projectId":"p1"},"#
                + #""name":"get-deployment-diagnosis"}"#)
    }

    @Test("A JSON body works as an event stream does")
    func jsonBodies() async throws {
        let server = StubServer(
            MCPReply.initialize(events: false), MCPReply.initialized,
            MCPReply.tool(id: 2, text: "From JSON", events: false))

        let diagnosis = try await diagnose(with: RailwayMCPClient(session: server.session))

        #expect(diagnosis == .available("From JSON"))
    }

    @Test("The next call with the same token uses the same session")
    func sessionStays() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized, MCPReply.tool(id: 2),
            MCPReply.tool(id: 3, text: "Second"))
        let client = RailwayMCPClient(session: server.session)

        _ = try await diagnose(with: client)
        let second = try await diagnose(with: client)

        #expect(second == .available("Second"))
        #expect(
            server.requests.map(\.rpcMethod) == [
                "initialize", "notifications/initialized", "tools/call", "tools/call",
            ])
        #expect(server.requests.last?.mcpSessionID == "s1")
    }

    @Test("A new token opens a new session")
    func newTokenNewSession() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized, MCPReply.tool(id: 2),
            MCPReply.initialize(id: 3, sessionID: "s2"), MCPReply.initialized,
            MCPReply.tool(id: 4))
        let client = RailwayMCPClient(session: server.session)

        _ = try await diagnose(with: client, token: "one")
        _ = try await diagnose(with: client, token: "two")

        let requests = server.requests
        let initializeCount = requests.filter { $0.rpcMethod == "initialize" }.count
        #expect(initializeCount == 2)
        #expect(requests[3].authorization == "Bearer two")
        #expect(requests[3].mcpSessionID == nil)
        #expect(requests.last?.mcpSessionID == "s2")
    }

    @Test(
        "A session that the server ended opens again one time",
        arguments: [
            StubReply(status: 404, body: ""),
            StubReply(
                status: 400,
                body: #"{"jsonrpc":"2.0","id":null,"error":{"code":-32000,"#
                    + #""message":"Bad Request: No valid session ID provided"}}"#),
        ])
    func endedSessionOpensAgain(ended: StubReply) async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized, ended,
            MCPReply.initialize(id: 3, sessionID: "s2"), MCPReply.initialized,
            MCPReply.tool(id: 4, text: "After reopen"))

        let diagnosis = try await diagnose(with: RailwayMCPClient(session: server.session))

        #expect(diagnosis == .available("After reopen"))
        #expect(
            server.requests.map(\.rpcMethod) == [
                "initialize", "notifications/initialized", "tools/call",
                "initialize", "notifications/initialized", "tools/call",
            ])
        #expect(server.requests.last?.mcpSessionID == "s2")
    }

    @Test("A session that ends again after it opened again is an error")
    func endedSessionTwice() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized, StubReply(status: 404, body: ""),
            MCPReply.initialize(id: 3, sessionID: "s2"), MCPReply.initialized,
            StubReply(status: 404, body: ""))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        guard case .httpStatus(404, _) = error else {
            Issue.record("Unexpected error: \(error)")
            return
        }
        #expect(server.requests.count == 6)
    }

    @Test("A bad request that is not about the session does not open a new session")
    func badRequest() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized,
            StubReply(
                status: 400,
                body:
                    #"{"jsonrpc":"2.0","id":2,"error":{"code":-32602,"message":"Invalid params"}}"#)
        )

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        guard case .httpStatus(400, let message) = error else {
            Issue.record("Unexpected error: \(error)")
            return
        }
        #expect(message == "Invalid params")
        #expect(server.requests.count == 3)
    }

    @Test("A 401 answer is an unauthorized error, so the app refreshes the token")
    func unauthorized() async throws {
        let server = StubServer(
            StubReply(
                status: 401,
                headers: [
                    "WWW-Authenticate": #"Bearer error="invalid_token", scope="workspace:member""#
                ],
                body: ""))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        #expect(error.isTokenRejected)
        #expect(server.requests.count == 1)
    }

    @Test("A 401 answer in a session is an unauthorized error and does not open a new session")
    func unauthorizedInSession() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized, StubReply(status: 401, body: ""))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        #expect(error.isTokenRejected)
        #expect(server.requests.count == 3)
    }

    @Test("A 429 answer gives the Retry-After value")
    func rateLimited() async throws {
        let server = StubServer(StubReply(status: 429, headers: ["Retry-After": "30"], body: ""))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        guard case .rateLimited(let retryAfter) = error else {
            Issue.record("Unexpected error: \(error)")
            return
        }
        #expect(retryAfter == "30")
    }

    @Test("A JSON-RPC error gives the message of Railway")
    func rpcError() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized,
            MCPReply.reply(
                #"{"jsonrpc":"2.0","id":2,"error":{"code":-32602,"message":"Unknown tool"}}"#,
                events: true))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        #expect(error.errorDescription == "Railway sent an error: Unknown tool")
    }

    @Test("The client reads only the response to its request in an event stream")
    func otherMessagesInStream() async throws {
        let stream = """
            event: message
            data: {"jsonrpc":"2.0","method":"notifications/progress","params":{"progress":1}}

            event: message
            data: {"jsonrpc":"2.0","id":2,"method":"ping"}

            event: message
            data: {"jsonrpc":"2.0","id":2,"result":{"content":[{"type":"text","text":"Answer"}]}}


            """
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized,
            StubReply(headers: ["Content-Type": "text/event-stream"], body: stream))

        let diagnosis = try await diagnose(with: RailwayMCPClient(session: server.session))

        #expect(diagnosis == .available("Answer"))
    }

    @Test("An event stream with no response to the request is an error")
    func noResponseInStream() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized,
            MCPReply.reply(#"{"jsonrpc":"2.0","method":"notifications/message"}"#, events: true))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        guard case .unknown = error else {
            Issue.record("Unexpected error: \(error)")
            return
        }
    }

    @Test("A cancelled request is a cancellation, not a failure to report")
    func cancelled() async throws {
        let server = StubServer(StubReply(body: "", failure: URLError(.cancelled)))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        guard case .cancelled = error else {
            Issue.record("Unexpected error: \(error)")
            return
        }
    }

    @Test("Ask Railway sends the scope, the message and no thread for a new conversation")
    func agentArguments() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized, MCPReply.tool(id: 2, text: "Done"))
        let request = AgentRequest(
            scope: AgentScope(projectId: "p1", environmentId: "e1", serviceId: "s1"),
            message: "Why does it crash?", threadId: nil)

        let reply = try await RailwayMCPClient(session: server.session)
            .askAgent(request, token: "secret")

        #expect(reply.text == "Done")
        let call = try #require(server.requests.last)
        #expect(
            call.rpcParamsJSON
                == #"{"arguments":{"environmentId":"e1","message":"Why does it crash?","#
                + #""projectId":"p1","serviceId":"s1"},"name":"railway-agent"}"#)
        // The agent can work for 4 minutes before it answers.
        #expect(call.timeout > 240)
    }

    @Test("A follow-up sends the thread, and a scope with no service sends no service")
    func agentFollowUpArguments() async throws {
        let server = StubServer(MCPReply.initialize(), MCPReply.initialized, MCPReply.tool(id: 2))
        let request = AgentRequest(
            scope: AgentScope(projectId: "p1", environmentId: "e1", serviceId: nil),
            message: "And now?", threadId: "t1")

        _ = try await RailwayMCPClient(session: server.session).askAgent(request, token: "secret")

        #expect(
            server.requests.last?.rpcParamsJSON
                == #"{"arguments":{"environmentId":"e1","message":"And now?","projectId":"p1","#
                + #""threadId":"t1"},"name":"railway-agent"}"#)
    }

    @Test(
        "A JSON body with another ID or with a method is not the response",
        arguments: [
            #"{"jsonrpc":"2.0","id":7,"result":{"content":[],"isError":false}}"#,
            #"{"jsonrpc":"2.0","id":2,"method":"ping","result":{"content":[]}}"#,
        ])
    func jsonBodyForAnotherRequest(body: String) async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized, MCPReply.reply(body, events: false))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        guard case .unknown = error else {
            Issue.record("Unexpected error: \(error)")
            return
        }
    }

    @Test("A JSON body with the ID of the request as text is the response")
    func jsonBodyWithTextID() async throws {
        let server = StubServer(
            MCPReply.initialize(), MCPReply.initialized,
            MCPReply.reply(
                #"{"jsonrpc":"2.0","id":"2","result":{"content":[{"type":"text","text":"Fix"}]}}"#,
                events: false))

        let diagnosis = try await diagnose(with: RailwayMCPClient(session: server.session))

        #expect(diagnosis == .available("Fix"))
    }

    @Test("A session that ends during the handshake opens again one time")
    func sessionEndsInHandshake() async throws {
        let server = StubServer(
            MCPReply.initialize(), StubReply(status: 404, body: ""),
            MCPReply.initialize(id: 2, sessionID: "s2"), MCPReply.initialized,
            MCPReply.tool(id: 3, text: "After reopen"))

        let diagnosis = try await diagnose(with: RailwayMCPClient(session: server.session))

        #expect(diagnosis == .available("After reopen"))
        #expect(
            server.requests.map(\.rpcMethod) == [
                "initialize", "notifications/initialized",
                "initialize", "notifications/initialized", "tools/call",
            ])
        #expect(server.requests.last?.mcpSessionID == "s2")
    }

    @Test("A handshake that ends its session two times is a Railway error")
    func sessionEndsInHandshakeTwice() async throws {
        let server = StubServer(
            MCPReply.initialize(), StubReply(status: 404, body: ""),
            MCPReply.initialize(id: 2, sessionID: "s2"), StubReply(status: 404, body: ""))

        let error = try #require(
            await #expect(throws: RailwayError.self) {
                _ = try await diagnose(with: RailwayMCPClient(session: server.session))
            })

        guard case .httpStatus(404, _) = error else {
            Issue.record("Unexpected error: \(error)")
            return
        }
        #expect(server.requests.count == 4)
    }
}
