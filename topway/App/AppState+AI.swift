import TopwayCore

/// Railway AI, through the Railway MCP server. Each request uses the token of the sign-in
/// through `run`, so a rejected token is refreshed one time, as for the GraphQL API.
extension AppState {
    /// Gets the diagnosis that Railway made for a failed deployment. Returns `nil` and shows
    /// the error when the request fails, and when Railway AI is off.
    func explainFailure(projectId: String, deploymentId: String) async
        -> DeploymentDiagnosis?
    {
        guard isAIEnabled else { return nil }
        let client = mcpClient
        return await run { _, token in
            try await client.deploymentDiagnosis(
                projectId: projectId, deploymentId: deploymentId, token: token)
        }
    }
}
