import SwiftUI
import TopwayCore

/// "Ask Railway": a conversation with Railway's agent about one service in one environment.
/// The agent can change the environment as the user, so a warning shows before the first
/// message of each conversation, and a short note stays below the top bar.
struct AskRailwayView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.windowKind) private var windowKind
    /// `false` while the window is closed. A closed window must not speak.
    @Environment(\.appearsActive) private var appearsActive

    let service: Service
    let project: Project
    let environmentId: String
    let environmentName: String
    let onDismiss: () -> Void

    @State private var draft = ""
    /// What VoiceOver must say about the last answer or failure. It waits while the window is
    /// closed.
    @State private var pendingAnnouncement: String?

    private var scope: AgentScope {
        AgentScope(projectId: project.id, environmentId: environmentId, serviceId: service.id)
    }

    private var conversation: AgentConversation {
        appState.agentConversation(in: scope)
    }

    private var message: String {
        draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        ScreenLayout {
            content
        } top: {
            ScreenHeader(title: "Ask Railway", backTitle: service.name, onBack: { onDismiss() })
            contextView
        } bottom: {
            if appState.isAIEnabled {
                if let error = appState.errorMessage {
                    ErrorBanner(
                        // A failed Sign in again shows with the rejected-token message.
                        message: [error, appState.signInAgainError].compactMap { $0 }
                            .joined(separator: " "),
                        onDismiss: { appState.clearError() },
                        recoveryActions: appState.isTokenRejected ? appState.recoveryActions : [])
                }
                messageField
            }
            footer
        }
        // The answer shows away from the message field, so VoiceOver must say it. An answer
        // that came while the window was closed is said one time, when the window opens.
        .onChange(of: conversation.entries.last) { _, entry in
            pendingAnnouncement = entry?.announcement
        }
        .task(id: appearsActive ? pendingAnnouncement : nil) {
            guard appearsActive, let announcement = pendingAnnouncement else { return }
            AccessibilityNotification.Announcement(announcement).post()
            pendingAnnouncement = nil
        }
    }

    // MARK: - Context

    private var contextView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(project.name) · \(environmentName)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Label {
                Text(
                    "Railway's agent can change your project. It acts as you. Railway charges for each request."
                )
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            .font(.footnote)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Layout.contentInset)
        .padding(.bottom, 8)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if !appState.isAIEnabled {
            AIConsentView()
        } else if conversation.entries.isEmpty {
            ContentUnavailableView {
                Label("Ask about \(service.name)", systemImage: "bubble.left.and.text.bubble.right")
            } description: {
                Text(
                    "Ask a question or describe a task. Railway's agent reads the settings, logs and metrics of this service, and it can make changes."
                )
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(conversation.entries) { entry in
                        AgentEntryView(entry: entry)
                    }

                    if conversation.isWaiting {
                        workingView
                    }
                }
                .padding(Layout.contentInset)
            }
            // A new message or answer shows at the bottom.
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
        }
    }

    private var workingView: some View {
        HStack(alignment: .firstTextBaseline, spacing: Layout.controlSpacing) {
            ProgressView()
                .controlSize(.small)

            Text("Railway's agent is working. An answer can take up to 4 minutes.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Message

    private var messageField: some View {
        TextField("Ask a question or describe a task", text: $draft, axis: .vertical)
            .lineLimit(1...4)
            .textFieldStyle(.roundedBorder)
            .disabled(conversation.isWaiting)
            .onSubmit { send() }
            .accessibilityLabel("Message to Railway's agent")
            .padding(.horizontal, Layout.barPadding)
            .padding(.top, 8)
    }

    private var footer: some View {
        ActionBar {
            EmptyView()
        } actions: {
            if !appState.isAIEnabled {
                TurnOnAIButton()
            } else {
                Button("New conversation") { appState.startNewConversation(in: scope) }
                    .buttonStyle(.glass)
                    .disabled(conversation.entries.isEmpty || conversation.isWaiting)
                    .help("Clear this conversation. The next message starts a new one.")

                if conversation.isWaiting {
                    Button("Stop waiting") { appState.stopAgent(in: scope) }
                        .buttonStyle(.glass)
                        .help(
                            "Stop waiting for the answer. Railway's agent can continue the task on Railway."
                        )
                } else {
                    // A rejected token offers only Sign in again, in the banner.
                    Button("Send") { send() }
                        .buttonStyle(.glassProminent)
                        .disabled(message.isEmpty || appState.isTokenRejected)
                        .keyboardShortcut(.return, modifiers: .command)
                        .help("Send your message to Railway's agent (Command-Return).")
                }
            }
        }
    }

    // MARK: - Actions

    /// The first message of a conversation waits for the change warning. Return and
    /// Command-Return also come here, so the checks of **Send** are here too.
    private func send() {
        let text = message
        guard !text.isEmpty, appState.isAIEnabled, !appState.isTokenRejected,
            !conversation.isWaiting
        else { return }
        guard conversation.needsChangeWarning else {
            start(text)
            return
        }
        appState.confirm(
            ConfirmationRequest(
                harm: .medium,
                title: "Send to Railway's agent?",
                message:
                    "Railway's agent can change your project. It can add or remove services, "
                    + "change variables, deploy and open pull requests. It acts as you. "
                    + "Railway charges for each request to its agent. The cost depends on the AI model.",
                actionTitle: "Send",
                environmentName: environmentName,
                // The request runs in `AppState`, so the dialog closes at once.
                perform: { start(text) }
            ), in: windowKind)
    }

    /// The message stays in the field when no request starts.
    private func start(_ text: String) {
        if appState.askAgent(text, in: scope) {
            draft = ""
        }
    }
}
