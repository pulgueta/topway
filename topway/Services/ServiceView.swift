import SwiftUI
import TopwayCore

/// One service in one environment. The Variables, Deployments and Metrics tabs are always
/// visible.
/// This view owns the steps below the projects list: the tabs, the variable editor and the logs.
struct ServiceView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.windowKind) private var windowKind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let service: Service
    let project: Project
    /// Goes back to the projects. `nil` removes the back button, in the detail area of the
    /// Topway window, where the sidebar selects the service.
    let onDismiss: (() -> Void)?
    let onDeleteService: () async -> Void

    @State private var destination: ServiceDestination = .overview
    @State private var tab: ServiceTab = .variables
    @State private var selectedEnvironmentId: String?
    @State private var variables: [EnvironmentVariable] = []
    /// The variables of all services and the shared variables, to check references.
    @State private var projectVariables: ProjectVariables?
    @State private var isLoading = true
    @State private var areVariablesKnown = false
    @State private var latestLoadID = UUID()
    @State private var isRedeploying = false
    /// A new value makes the Deployments tab load again.
    @State private var deploymentsVersion = 0

    init(
        service: Service,
        project: Project,
        onDismiss: (() -> Void)?,
        onDeleteService: @escaping () async -> Void
    ) {
        self.service = service
        self.project = project
        self.onDismiss = onDismiss
        self.onDeleteService = onDeleteService
        _selectedEnvironmentId = State(initialValue: project.environmentList.first?.id)
    }

    private var environments: [RailwayEnvironment] {
        project.environmentList
    }

    private var selectedEnvironmentName: String {
        environments.first { $0.id == selectedEnvironmentId }?.name ?? ""
    }

    /// The answers of Railway's agent about this service in the selected environment.
    private var agentReplyCount: Int {
        guard let environmentId = selectedEnvironmentId else { return 0 }
        let scope = AgentScope(
            projectId: project.id, environmentId: environmentId, serviceId: service.id)
        return appState.agentConversation(in: scope).replyCount
    }

    var body: some View {
        ZStack {
            switch destination {
            case .overview:
                overview
                    .transition(.opacity)
            case .editVariable(let variable):
                EditVariableView(
                    projectId: project.id,
                    environmentId: selectedEnvironmentId ?? "",
                    serviceId: service.id,
                    serviceName: service.name,
                    environmentName: selectedEnvironmentName,
                    existingVariable: variable,
                    existingNames: areVariablesKnown ? Set(variables.map(\.name)) : nil,
                    sealedNames: Set(variables.filter(\.isSealed).map(\.name)),
                    services: project.serviceList,
                    projectVariables: projectVariables,
                    onDismiss: { show(.overview) },
                    onSave: {
                        Task { await loadVariables() }
                    }
                )
                .transition(.screen(reduceMotion: reduceMotion))
            case .logs(let deployment):
                LogsView(
                    service: service,
                    deployment: deployment,
                    onDismiss: {
                        appState.clearError()
                        show(.overview)
                    }
                )
                .transition(.screen(reduceMotion: reduceMotion))
            case .explainFailure(let deployment):
                ExplainFailureView(
                    service: service,
                    projectId: project.id,
                    deployment: deployment,
                    onDismiss: {
                        appState.clearError()
                        show(.overview)
                    },
                    onViewLogs: {
                        appState.clearError()
                        show(.logs(deployment))
                    }
                )
                .transition(.screen(reduceMotion: reduceMotion))
            case .askRailway:
                AskRailwayView(
                    service: service,
                    project: project,
                    environmentId: selectedEnvironmentId ?? "",
                    environmentName: selectedEnvironmentName,
                    onDismiss: {
                        appState.clearError()
                        show(.overview)
                    }
                )
                .transition(.screen(reduceMotion: reduceMotion))
            case .settings:
                ServiceSettingsView(
                    service: service,
                    environmentId: selectedEnvironmentId ?? "",
                    environmentName: selectedEnvironmentName,
                    onDismiss: {
                        appState.clearError()
                        show(.overview)
                    }
                )
                .transition(.screen(reduceMotion: reduceMotion))
            case .domains:
                DomainsView(
                    service: service,
                    projectId: project.id,
                    environmentId: selectedEnvironmentId ?? "",
                    environmentName: selectedEnvironmentName,
                    onDismiss: {
                        appState.clearError()
                        show(.overview)
                    }
                )
                .transition(.screen(reduceMotion: reduceMotion))
            }
        }
        // Runs at the start and for each new environment.
        .task(id: selectedEnvironmentId) {
            // The variables of the earlier environment must not show for the new one.
            variables = []
            projectVariables = nil
            await loadVariables()
        }
        // Railway's agent can change the variables and deploy, so they load again after each
        // answer, also while Ask Railway shows. A rejected token gets no retry.
        .onChange(of: agentReplyCount) { oldCount, newCount in
            guard newCount > oldCount, !appState.isTokenRejected else { return }
            Task { await loadVariables() }
            deploymentsVersion += 1
        }
        // The project reload after an answer of Railway's agent waits while Ask Railway shows,
        // so a removed environment or service does not close the answer.
        .onChange(of: destination) { oldDestination, newDestination in
            if newDestination == .askRailway {
                appState.agentScreenOpened(in: windowKind)
            } else if oldDestination == .askRailway {
                appState.agentScreenClosed(in: windowKind)
            }
        }
        // A reload can remove the selected environment, for example after a delete.
        .onChange(of: environments.map(\.id)) { _, ids in
            selectAvailableEnvironment(in: ids)
        }
        // Escape goes back one step.
        .onExitCommand {
            if appState.pendingConfirmation(in: windowKind) != nil {
                appState.cancelConfirmation()
            } else if destination != .overview {
                appState.clearError()
                show(.overview)
            } else {
                onDismiss?()
            }
        }
    }

    // MARK: - Overview

    private var overview: some View {
        // The header is above the tab, not on it, so no row can scroll under it.
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                ScreenHeader(title: service.name, backTitle: "Projects", onBack: onDismiss) {
                    ServiceMenu(
                        serviceName: service.name,
                        isRedeploying: isRedeploying,
                        hasEnvironment: selectedEnvironmentId != nil,
                        onShowSettings: {
                            appState.clearError()
                            show(.settings)
                        },
                        onShowDomains: {
                            appState.clearError()
                            show(.domains)
                        },
                        onRedeploy: { confirmRedeploy() },
                        onAskRailway: {
                            appState.clearError()
                            show(.askRailway)
                        },
                        onRequestDelete: { confirmDeleteService() }
                    )
                }

                ServiceContextBar(
                    projectName: project.name,
                    environments: environments,
                    selectedEnvironmentId: $selectedEnvironmentId,
                    tab: $tab
                )
            }
            if selectedEnvironmentId == nil {
                ContentUnavailableView(
                    "No environments",
                    systemImage: "square.stack.3d.up",
                    description: Text(noEnvironmentsMessage)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Group {
                    switch tab {
                    case .variables:
                        VariablesTab(
                            variables: variables,
                            serviceId: service.id,
                            services: project.serviceList,
                            projectVariables: projectVariables,
                            isLoading: isLoading,
                            areVariablesKnown: areVariablesKnown,
                            onRetry: {
                                Task { await loadVariables() }
                            },
                            onAdd: { show(.editVariable(nil)) },
                            onEdit: { variable in show(.editVariable(variable)) }
                        )
                    case .deployments:
                        DeploymentsView(
                            service: service,
                            project: project,
                            environmentId: selectedEnvironmentId ?? "",
                            reloadVersion: deploymentsVersion,
                            onViewLogs: { deployment in
                                appState.clearError()
                                show(.logs(deployment))
                            },
                            onExplain: { deployment in
                                appState.clearError()
                                show(.explainFailure(deployment))
                            }
                        )
                        // The deployments of the earlier environment must not show for the new one.
                        .id(selectedEnvironmentId)
                    case .metrics:
                        MetricsView(service: service, environmentId: selectedEnvironmentId ?? "")
                            // The metrics of the earlier environment must not show for the new one.
                            .id(selectedEnvironmentId)
                    }
                }
            }
        }
        .onChange(of: tab) {
            // The error of one list does not belong to the other list.
            appState.clearError()
            // A failed load left no variables, so the tab tries again.
            if tab == .variables, !areVariablesKnown, !isLoading {
                Task { await loadVariables() }
            }
        }
    }

    /// The Topway window has no Manage menu for the project, so its text names the menu bar
    /// window.
    private var noEnvironmentsMessage: String {
        switch windowKind {
        case .menuBar:
            "This project has no environments. Go back to Projects and select "
                + "Manage > Environments."
        case .topway:
            "This project has no environments. To add one, open Topway in the menu bar and "
                + "select Manage > Environments for this project."
        }
    }

    // MARK: - Actions

    private func show(_ newDestination: ServiceDestination) {
        withAnimation(.screenChange) {
            destination = newDestination
        }
    }

    /// When the selected environment is gone, its loads and its data stop, and the first
    /// available environment loads. The steps and a dialog of this screen name the earlier
    /// environment, so they close.
    private func selectAvailableEnvironment(in ids: [String]) {
        let selection = EnvironmentSelection.reconciled(selectedEnvironmentId, available: ids)
        guard selection != selectedEnvironmentId else { return }
        // A load that is in progress belongs to the earlier environment.
        latestLoadID = UUID()
        variables = []
        projectVariables = nil
        areVariablesKnown = false
        // A dialog of the other window belongs to that window.
        if appState.pendingConfirmation(in: windowKind) != nil {
            appState.cancelConfirmation()
        }
        destination = .overview
        selectedEnvironmentId = selection
    }

    private func loadVariables() async {
        guard let environmentId = selectedEnvironmentId else {
            isLoading = false
            return
        }

        let loadID = UUID()
        latestLoadID = loadID
        isLoading = true
        areVariablesKnown = false
        let fetched = await appState.fetchVariables(
            projectId: project.id,
            environmentId: environmentId,
            serviceId: service.id
        )
        // Only the latest call may update the screen.
        guard loadID == latestLoadID else { return }
        variables = fetched ?? []
        areVariablesKnown = fetched != nil
        isLoading = false
        guard fetched != nil else { return }

        // The targets of the references. The list stays if this load fails.
        var serviceIds = project.serviceList(in: environmentId).map(\.id)
        if !serviceIds.contains(service.id) {
            serviceIds.append(service.id)
        }
        let loadedProjectVariables = await appState.fetchProjectVariables(
            projectId: project.id, environmentId: environmentId, serviceIds: serviceIds)
        guard loadID == latestLoadID else { return }
        projectVariables = loadedProjectVariables
    }

    private func confirmRedeploy() {
        appState.confirm(
            ConfirmationRequest(
                harm: .medium,
                title: "Redeploy \(service.name) in \(selectedEnvironmentName)?",
                message: "Railway builds and starts a new deployment of this service.",
                actionTitle: "Redeploy",
                environmentName: selectedEnvironmentName,
                perform: { await redeployService() }
            ), in: windowKind)
    }

    private func confirmDeleteService() {
        appState.confirm(
            ConfirmationRequest(
                harm: .high,
                title: "Delete \(service.name)?",
                message:
                    "This removes the service and its deployments from all environments. "
                    + "You cannot undo this.",
                actionTitle: "Delete service",
                isDestructive: true,
                targetName: service.name,
                environmentName: project.productionEnvironmentName,
                perform: { await onDeleteService() }
            ), in: windowKind)
    }

    /// Starts a redeploy, then shows the Deployments tab with the new deployment.
    private func redeployService() async {
        guard let environmentId = selectedEnvironmentId, !isRedeploying else { return }
        isRedeploying = true
        defer { isRedeploying = false }
        let didStart = await appState.redeployService(
            environmentId: environmentId, serviceId: service.id)
        if didStart {
            tab = .deployments
            deploymentsVersion += 1
        }
    }
}

#Preview {
    let service = Service(id: "1", name: "web-app")
    let project = Project(
        id: "1",
        name: "My Project",
        services: ServiceConnection(edges: [ServiceEdge(node: service)]),
        environments: EnvironmentConnection(edges: [
            EnvironmentEdge(node: RailwayEnvironment(id: "env1", name: "production"))
        ])
    )

    ServiceView(service: service, project: project, onDismiss: {}, onDeleteService: {})
        .environment(AppState())
        .frame(width: Layout.windowWidth, height: Layout.windowHeight)
}
