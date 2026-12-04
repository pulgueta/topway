import SwiftUI
import TopwayCore

/// The root of the Topway window: a sidebar with the projects and their services, and the
/// selected service in the detail area. It shares `AppState` with the menu bar window, and it
/// shows the same start screen, workspace list and error screens.
struct TopwayWindow: View {
    /// The ID of the window scene.
    static let id = "topway"

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selection: WindowSelection?

    var body: some View {
        VStack(spacing: 0) {
            // No animation, so the banner needs no Reduce Motion rule.
            if let incident = appState.visibleIncident {
                IncidentBanner(
                    incident: incident,
                    onHide: { appState.hideIncident() },
                    shouldAnnounce: { appState.shouldAnnounceIncident(id: incident.id) }
                )
            }

            content
        }
        .frame(
            minWidth: Layout.sidebarMinWidth + Layout.windowWidth,
            minHeight: Layout.windowHeight
        )
        .environment(\.windowKind, .topway)
        .destructiveConfirmation(
            request: appState.pendingConfirmation(in: .topway),
            isLoading: appState.isRunningConfirmation,
            reduceMotion: reduceMotion,
            onConfirm: { appState.runPendingConfirmation() },
            onCancel: { appState.cancelConfirmation() }
        )
        // Runs each time the window opens, to load the projects when the list is empty.
        .task {
            if appState.isConfigured && appState.projects.isEmpty {
                await appState.loadProjects()
            }
        }
        // Runs each time the window opens. A project load does not always run then.
        .task {
            await appState.refreshIncident()
        }
        // A reload can remove the selected service or its project, for example after a delete.
        .onChange(of: appState.projects) {
            selection = WindowSelection.reconciled(selection, projects: appState.projects)
        }
        // A new selection removes the service screen, and with it an open Ask Railway screen.
        .onChange(of: selection) {
            appState.agentScreenClosed(in: .topway)
        }
        // The selection and a pending confirmation belong to the earlier workspace or sign-in.
        // The usage of the earlier workspace must not stay on the screen.
        .onChange(of: appState.workspaceId) {
            appState.cancelConfirmation()
            selection = nil
        }
        .onChange(of: appState.isSignedIn) {
            appState.cancelConfirmation()
            selection = nil
        }
        .onChange(of: appState.completedSignIns) {
            selection = nil
        }
        .onExitCommand {
            if appState.pendingConfirmation(in: .topway) != nil {
                appState.cancelConfirmation()
            }
        }
        // A closed window cannot show its dialog, so a waiting confirmation must not come back
        // when the window opens again. An action that already runs still ends. A closed window
        // also shows no Ask Railway answer, so a project reload that waits for it can run.
        .onDisappear {
            if appState.pendingConfirmation(in: .topway) != nil {
                appState.cancelConfirmation()
            }
            appState.agentScreenClosed(in: .topway)
        }
    }

    @ViewBuilder
    private var content: some View {
        if appState.needsWorkspace {
            WorkspacePickerView()
        } else if !appState.isConfigured {
            StartView()
        } else if let error = appState.errorMessage,
            appState.isTokenRejected || (appState.projects.isEmpty && appState.projectLoadFailed)
        {
            // A rejected token fails again on each load, so the screen offers only Sign in
            // again, not an empty sidebar. Other errors, such as a usage error after an empty
            // project list loaded, stay in their own screen.
            ErrorStateView(title: "Projects did not load", message: error) {
                Task { await appState.loadProjects() }
            }
        } else if appState.projects.isEmpty && appState.isLoading && selection == nil {
            // With a selection, the split view stays, so a refresh keeps the loaded usage.
            LoadingStateView(title: "Loading projects…")
        } else {
            NavigationSplitView {
                WindowSidebar(selection: $selection)
            } detail: {
                WindowDetail(selection: $selection)
                    .navigationSplitViewColumnWidth(
                        min: Layout.windowWidth,
                        ideal: Layout.topwayWindowWidth - Layout.sidebarIdealWidth
                    )
            }
        }
    }
}

#Preview {
    TopwayWindow()
        .environment(AppState())
        .frame(width: Layout.topwayWindowWidth, height: Layout.topwayWindowHeight)
}
