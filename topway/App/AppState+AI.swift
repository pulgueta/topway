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

// MARK: - Ask Railway

extension AppState {
    func agentConversation(in scope: AgentScope) -> AgentConversation {
        agentConversations[scope] ?? AgentConversation()
    }

    /// Sends a message to Railway's agent and adds its answer to the conversation. The agent
    /// can change the environment as the user, so the screen shows a warning before the first
    /// message of a conversation. A failed request shows its error, as other actions do.
    func askAgent(_ message: String, in scope: AgentScope) {
        guard isAIEnabled, agentTasks[scope] == nil else { return }
        var conversation = agentConversation(in: scope)
        let request = conversation.ask(message, in: scope)
        agentConversations[scope] = conversation

        let client = mcpClient
        agentTasks[scope] = Task {
            let reply = await run { _, token in
                try await client.askAgent(request, token: token)
            }
            // A stop, a new conversation or the end of the session already ended the request.
            guard !Task.isCancelled else { return }
            agentTasks[scope] = nil
            if let reply {
                agentConversations[scope]?.receive(reply)
            } else {
                // The conversation keeps the error, so it shows when the user comes back to it,
                // and not on another screen. A rejected token stays shared: each screen must
                // offer Sign in again.
                agentConversations[scope]?.fail(
                    errorMessage ?? "The request stopped before Railway's agent answered.")
                if !isTokenRejected {
                    errorMessage = nil
                }
            }
        }
    }

    /// Stops the wait for an answer. Railway's agent can continue the task on Railway.
    func stopAgent(in scope: AgentScope) {
        agentTasks.removeValue(forKey: scope)?.cancel()
        agentConversations[scope]?.stop()
    }

    /// Removes the conversation, so the next message starts a new thread.
    func startNewConversation(in scope: AgentScope) {
        agentTasks.removeValue(forKey: scope)?.cancel()
        agentConversations[scope] = nil
    }

    /// Stops all requests to Railway's agent and removes all conversations.
    func endAgentConversations() {
        for task in agentTasks.values {
            task.cancel()
        }
        agentTasks = [:]
        agentConversations = [:]
    }
}
