import SwiftUI
import TopwayCore

/// The detail area of the Topway window: the selected service with the screens of the menu
/// bar window, the usage, or an empty state. The sidebar selects the item, so the screens have
/// no back button to the projects.
struct WindowDetail: View {
    @Environment(AppState.self) private var appState
    @Binding var selection: WindowSelection?

    var body: some View {
        switch selection {
        case .usage:
            SpendView(onDismiss: nil)
        case .service(let projectId, let serviceId):
            // The loaded project has the new name of the service and the new environments.
            // When the service is gone, `TopwayWindow` clears the selection.
            if let project = appState.projects.first(where: { $0.id == projectId }),
                let service = project.serviceList.first(where: { $0.id == serviceId })
            {
                ServiceView(
                    service: service,
                    project: project,
                    onDismiss: nil,
                    onDeleteService: {
                        // The user can select a different item while the delete runs.
                        if await appState.deleteService(serviceId: serviceId),
                            selection == .service(projectId: projectId, serviceId: serviceId)
                        {
                            selection = nil
                        }
                    }
                )
                // Each service starts with its own tab, environment and steps.
                .id(selection)
            } else {
                emptyState
            }
        case nil:
            emptyState
        }
    }

    private var emptyState: some View {
        ScreenLayout {
            if appState.projects.isEmpty {
                ContentUnavailableView {
                    Label("No projects", systemImage: "folder")
                } description: {
                    Text(
                        "This workspace has no projects. To create one, open Topway in the menu bar and select New project."
                    )
                }
            } else {
                ContentUnavailableView {
                    Label("No service selected", systemImage: "sidebar.left")
                } description: {
                    Text(
                        "Select a service in the sidebar to see its variables, deployments and metrics."
                    )
                }
            }
        } top: {
            EmptyView()
        } bottom: {
            // For example, a failed background refresh. The sidebar keeps the projects.
            if let error = appState.errorMessage {
                ErrorBanner(message: error) { appState.clearError() }
            }
        }
    }
}
