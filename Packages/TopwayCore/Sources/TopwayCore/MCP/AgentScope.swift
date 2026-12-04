/// What Railway's agent works on: one environment of a project, and one service when it is
/// set.
public struct AgentScope: Hashable, Sendable {
    public let projectId: String
    public let environmentId: String
    public let serviceId: String?

    public init(projectId: String, environmentId: String, serviceId: String?) {
        self.projectId = projectId
        self.environmentId = environmentId
        self.serviceId = serviceId
    }
}
