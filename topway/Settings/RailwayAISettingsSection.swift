import SwiftUI

/// The Railway AI setting. It is off until the user agrees, here or on a Railway AI screen.
struct RailwayAISettingsSection: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState

        Section {
            Toggle("Use Railway AI", isOn: $appState.isAIEnabled)
        } header: {
            Text("Railway AI")
        } footer: {
            Text(
                "Explain this failure and Ask Railway send your question and the IDs of the project, environment, service and deployment to the Railway MCP server. Only Railway gets this data, and Railway processes it under its own terms. Topway collects no data. Ask Railway can change your Railway resources."
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }
}
