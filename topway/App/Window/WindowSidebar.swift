import SwiftUI
import TopwayCore

/// The sidebar of the Topway window: **Usage and cost**, then one section for each project
/// with its services. The arrow keys move the selection, and the detail area shows it.
struct WindowSidebar: View {
    @Environment(AppState.self) private var appState
    @Binding var selection: WindowSelection?

    var body: some View {
        List(selection: $selection) {
            // The usage belongs to the workspace, not to one project.
            Label("Usage and cost", systemImage: "chart.bar")
                .tag(WindowSelection.usage)

            ForEach(appState.projects) { project in
                Section(project.name) {
                    ForEach(project.serviceList) { service in
                        Label(service.name, systemImage: "cube")
                            .tag(
                                WindowSelection.service(
                                    projectId: project.id, serviceId: service.id)
                            )
                            // Two projects can have services with the same name.
                            .accessibilityLabel("\(service.name), \(project.name)")
                            .accessibilityInputLabels([service.name])
                    }

                    if project.serviceList.isEmpty {
                        Text("This project has no services.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationSplitViewColumnWidth(
            min: Layout.sidebarMinWidth, ideal: Layout.sidebarIdealWidth
        )
        .toolbar {
            // A rejected token shows the error screen, so it has no sidebar.
            Button("Refresh", systemImage: "arrow.clockwise") {
                Task { await appState.loadProjects() }
            }
            .labelStyle(.titleAndIcon)
            .disabled(appState.isLoading)
            .help("Load the projects again (⌘R)")
        }
    }
}
