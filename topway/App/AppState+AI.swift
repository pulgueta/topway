import TopwayCore

/// Railway AI, through the Railway MCP server. Each request uses the token of the sign-in
/// through `run`, so a rejected token is refreshed one time, as for the GraphQL API.
extension AppState {
    /// Gets the diagnosis that Railway made for a failed deployment. Returns `nil` and shows
    /// the error when the request fails. Returns `nil` and sends nothing when Railway AI is
    /// off, and while the token is rejected: a retry would clear the rejected state.
    func explainFailure(projectId: String, deploymentId: String) async
        -> DeploymentDiagnosis?
    {
        guard isAIEnabled, !isTokenRejected else { return nil }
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
    /// - Returns: `false` when no request started: Railway AI is off, a request of the scope
    ///   waits, or the token is rejected. A retry would clear the rejected state.
    @discardableResult
    func askAgent(_ message: String, in scope: AgentScope) -> Bool {
        guard isAIEnabled, !isTokenRejected, agentTasks[scope] == nil else { return false }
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
                // The agent can add or remove services and environments. The sidebar and the
                // environment picker read the projects, so load them again. The agent can also
                // remove the environment or the service of an open Ask Railway screen, and the
                // reload then closes the screen with the answer. So the reload waits until no
                // Ask Railway screen is open. A failed request does not load: it would send a
                // rejected token again.
                if agentProjectReload.answerArrived(), !isTokenRejected {
                    await loadProjects(keepingError: true)
                }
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
        return true
    }

    /// An Ask Railway screen opened in the window. The project reload after an answer waits
    /// until the screen closes.
    func agentScreenOpened(in window: WindowKind) {
        agentProjectReload.screenOpened(in: window)
    }

    /// The user left the Ask Railway screen of the window, or the window shows another service.
    /// A closed menu bar window keeps its screen, so closing the window does not count. When no
    /// Ask Railway screen stays open, the reload that waits runs.
    func agentScreenClosed(in window: WindowKind) {
        guard agentProjectReload.screenClosed(in: window), isConfigured, !isTokenRejected
        else { return }
        Task { await loadProjects(keepingError: true) }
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
