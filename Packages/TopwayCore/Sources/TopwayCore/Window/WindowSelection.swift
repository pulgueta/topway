/// The item that is selected in the sidebar of the Topway window.
public enum WindowSelection: Hashable, Sendable {
    /// The usage and the cost of the workspace.
    case usage
    /// One service of one project.
    case service(projectId: String, serviceId: String)

    /// Keeps the selection valid when the projects load again, for example after a delete.
    /// Gives the selection when its project still has the service, or else `nil`, so the
    /// window shows no detail. The usage belongs to the workspace, so it always stays.
    public static func reconciled(_ selection: WindowSelection?, projects: [Project])
        -> WindowSelection?
    {
        switch selection {
        case .usage:
            return .usage
        case .service(let projectId, let serviceId):
            let project = projects.first { $0.id == projectId }
            let isAvailable = project?.serviceList.contains { $0.id == serviceId } ?? false
            return isAvailable ? selection : nil
        case nil:
            return nil
        }
    }
}
