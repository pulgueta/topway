import Foundation

/// The two tools of the Railway MCP server that Topway uses.
extension RailwayMCPClient {
    /// Railway answers from a diagnosis that it made when the deployment failed.
    static let diagnosisTimeout: TimeInterval = 60
    /// The agent works for up to 4 minutes before it answers, so the request waits longer.
    static let agentTimeout: TimeInterval = 300

    /// Gets the diagnosis that Railway made for a failed deployment: the root cause, an
    /// analysis and suggested fixes. The tool reads only.
    public func deploymentDiagnosis(projectId: String, deploymentId: String, token: String)
        async throws -> DeploymentDiagnosis
    {
        let result = try await callTool(
            "get-deployment-diagnosis",
            arguments: ["projectId": .string(projectId), "deploymentId": .string(deploymentId)],
            token: token, timeout: Self.diagnosisTimeout)
        return DeploymentDiagnosis(result)
    }

    /// Sends a message to Railway's agent. The agent can change the environment as the user.
    /// When it works for more than 4 minutes, it answers early with a thread, and the next
    /// message with that thread continues the conversation.
    public func askAgent(_ request: AgentRequest, token: String) async throws -> AgentReply {
        let result = try await callTool(
            "railway-agent", arguments: request.arguments, token: token,
            timeout: Self.agentTimeout)
        return AgentReply(result)
    }
}
