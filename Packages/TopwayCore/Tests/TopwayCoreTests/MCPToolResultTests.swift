import Foundation
import Testing

@testable import TopwayCore

/// Decodes the `result` of a `tools/call` answer.
func toolResult(_ json: String) throws -> MCPToolResult {
    try JSONDecoder().decode(MCPToolResult.self, from: Data(json.utf8))
}

struct DeploymentDiagnosisTests {
    @Test("The text of Railway is the diagnosis")
    func available() throws {
        let result = try toolResult(
            #"{"content":[{"type":"text","text":"Root cause: a missing variable."}],"isError":false}"#
        )

        #expect(DeploymentDiagnosis(result) == .available("Root cause: a missing variable."))
    }

    @Test("Text parts join with a blank line, and parts that are not text are left out")
    func joinedText() throws {
        let result = try toolResult(
            """
            {"content":[{"type":"text","text":"Analysis"},{"type":"image","data":"AAAA"},
            {"type":"text","text":"Suggested fixes"}]}
            """)

        #expect(DeploymentDiagnosis(result) == .available("Analysis\n\nSuggested fixes"))
    }

    @Test("A tool error means that Railway has no diagnosis, with the message of Railway")
    func toolError() throws {
        let result = try toolResult(
            #"{"content":[{"type":"text","text":"No diagnosis found"}],"isError":true}"#)

        #expect(DeploymentDiagnosis(result) == .unavailable(message: "No diagnosis found"))
    }

    @Test(
        "No text means that Railway has no diagnosis",
        arguments: [
            #"{"content":[]}"#,
            #"{"content":[{"type":"text","text":"  \n"}]}"#,
            #"{"content":[],"isError":true}"#,
        ])
    func noText(json: String) throws {
        #expect(DeploymentDiagnosis(try toolResult(json)) == .unavailable(message: nil))
    }
}

struct AgentReplyTests {
    @Test("The thread comes from the structured content")
    func structuredThread() throws {
        let result = try toolResult(
            """
            {"content":[{"type":"text","text":"I restarted the service."}],
             "structuredContent":{"threadId":"thread-42","status":"done"}}
            """)

        let reply = AgentReply(result)

        #expect(reply.text == "I restarted the service.")
        #expect(reply.threadId == "thread-42")
        #expect(!reply.isError)
    }

    @Test("The thread comes from text that is a JSON object")
    func jsonTextThread() throws {
        let result = try toolResult(
            #"{"content":[{"type":"text","text":"{\"threadId\":\"abc_1\",\"status\":\"working\"}"}]}"#
        )

        #expect(AgentReply(result).threadId == "abc_1")
    }

    @Test(
        "The thread comes from a line in the text",
        arguments: [
            ("The agent is still working.\nthreadId: 9f2c-77aa", "9f2c-77aa"),
            ("Still working. Thread ID: `t_123`", "t_123"),
            ("**threadId**: abc-def", "abc-def"),
            ("Continue with threadId=xyz9", "xyz9"),
        ])
    func textThread(text: String, threadId: String) throws {
        let json = try JSONEncoder().encode(["type": "text", "text": text])
        let result = try toolResult(
            #"{"content":[\#(String(decoding: json, as: UTF8.self))]}"#)

        #expect(AgentReply(result).threadId == threadId)
    }

    @Test(
        "A line with a placeholder in place of a thread gives no thread",
        arguments: [
            "threadId: none", #"Done. "threadId":null"#, "Thread ID: NULL",
            "threadId = undefined", "**threadId**: nil",
        ])
    func placeholderThread(text: String) throws {
        let json = try JSONEncoder().encode(["type": "text", "text": text])
        let result = try toolResult(
            #"{"content":[\#(String(decoding: json, as: UTF8.self))]}"#)

        #expect(AgentReply(result).threadId == nil)
    }

    @Test("A reply with no thread has no thread")
    func noThread() throws {
        let result = try toolResult(
            #"{"content":[{"type":"text","text":"Your service uses 3 replicas."}]}"#)

        #expect(AgentReply(result).threadId == nil)
    }

    @Test("A tool error is a problem, with the text of Railway")
    func toolError() throws {
        let result = try toolResult(
            #"{"content":[{"type":"text","text":"Environment not found"}],"isError":true}"#)

        let reply = AgentReply(result)

        #expect(reply.isError)
        #expect(reply.text == "Environment not found")
    }
}
