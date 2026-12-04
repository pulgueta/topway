import SwiftUI
import TopwayCore

/// "Explain this failure": the diagnosis that Railway made for a failed deployment, with the
/// root cause, the analysis and the suggested fixes. The request reads only.
struct ExplainFailureView: View {
    @Environment(AppState.self) private var appState
    /// `false` while the window is closed. A closed window must not speak.
    @Environment(\.appearsActive) private var appearsActive

    let service: Service
    let projectId: String
    let deployment: Deployment
    let onDismiss: () -> Void
    let onViewLogs: () -> Void

    @State private var diagnosis: DeploymentDiagnosis?
    @State private var isLoading = false
    @State private var didFail = false
    @State private var attempt = 0
    /// What VoiceOver must say about the result. It waits while the window is closed.
    @State private var pendingAnnouncement: String?

    /// A new value loads the diagnosis: after the user agrees, and for **Refresh**.
    private struct LoadID: Equatable {
        let isAIEnabled: Bool
        let attempt: Int
    }

    var body: some View {
        ScreenLayout {
            content
        } top: {
            ScreenHeader(title: "Diagnosis", backTitle: "Deployments", onBack: { onDismiss() })
            infoView
        } bottom: {
            // A request of the other window can fail, for example with a rejected token, while
            // the diagnosis shows. The diagnosis stays, and the banner gives Sign in again.
            // Without a diagnosis, `ErrorStateView` shows the error.
            if appState.isAIEnabled, diagnosis != nil, let error = appState.errorMessage {
                ErrorBanner(
                    // A failed Sign in again shows with the rejected-token message.
                    message: [error, appState.signInAgainError].compactMap { $0 }
                        .joined(separator: " "),
                    onDismiss: { appState.clearError() },
                    recoveryActions: appState.isTokenRejected ? appState.recoveryActions : [])
            }
            footer
        }
        .task(id: LoadID(isAIEnabled: appState.isAIEnabled, attempt: attempt)) {
            await load()
        }
        // A result that came while the window was closed is said one time, when the window
        // opens.
        .task(id: appearsActive ? pendingAnnouncement : nil) {
            guard appearsActive, let announcement = pendingAnnouncement else { return }
            AccessibilityNotification.Announcement(announcement).post()
            pendingAnnouncement = nil
        }
    }

    // MARK: - Deployment Info

    private var infoView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(service.name)
                .fontWeight(.medium)
                .lineLimit(1)

            Text("\(deployment.statusDisplay) · \(deployment.formattedDate)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Layout.contentInset)
        .padding(.bottom, 8)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if !appState.isAIEnabled {
            AIConsentView()
        } else if let diagnosis {
            switch diagnosis {
            case .available(let text):
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        RailwayAIText(text: text)

                        Text("Railway AI wrote this text. Check it before you change your project.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(Layout.contentInset)
                }
            case .unavailable(let message):
                ContentUnavailableView {
                    Label("No diagnosis yet", systemImage: "text.magnifyingglass")
                } description: {
                    VStack(spacing: Layout.controlSpacing) {
                        Text(
                            "Railway has no diagnosis for this deployment yet. View the logs to find the cause, or try again later."
                        )
                        if let message {
                            Text("Railway says: \(message)")
                                .textSelection(.enabled)
                        }
                    }
                }
            }
        } else if didFail {
            ErrorStateView(
                title: "The diagnosis did not load",
                message: appState.errorMessage ?? "Select Try again to ask Railway again."
            ) {
                refresh()
            }
        } else {
            LoadingStateView(title: "Asking Railway…")
        }
    }

    // MARK: - Footer

    private var footer: some View {
        ActionBar {
            if case .available = diagnosis {
                Text("From Railway AI")
            }
        } actions: {
            Button("View logs") { onViewLogs() }
                .buttonStyle(.glass)
                .help("Show the build log and the deploy log of this deployment.")

            if !appState.isAIEnabled {
                TurnOnAIButton()
            } else if !appState.isTokenRejected {
                // A rejected token fails again on each retry, so only Sign in again shows.
                Button("Refresh", systemImage: "arrow.clockwise") { refresh() }
                    .buttonStyle(.glass)
                    .disabled(isLoading)
                    .help("Ask Railway for the diagnosis again.")
            }
        }
    }

    // MARK: - Actions

    private func refresh() {
        diagnosis = nil
        didFail = false
        attempt += 1
    }

    private func load() async {
        // A loaded diagnosis stays when the window opens again.
        guard appState.isAIEnabled, diagnosis == nil else { return }
        isLoading = true
        didFail = false
        let result = await appState.explainFailure(
            projectId: projectId, deploymentId: deployment.id)
        // A closed window or a new load stopped this one. The next load shows its result.
        guard !Task.isCancelled else { return }
        isLoading = false
        diagnosis = result
        didFail = result == nil
        // The text replaces the progress indicator, so VoiceOver must say it.
        if let result {
            pendingAnnouncement =
                switch result {
                case .available: "Railway sent the diagnosis."
                case .unavailable: "Railway has no diagnosis for this deployment yet."
                }
        }
    }
}
