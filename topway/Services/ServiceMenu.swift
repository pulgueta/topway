import SwiftUI

/// The actions of one service, behind a button with a text label.
/// Redeploy and delete ask for a confirmation.
struct ServiceMenu: View {
    let serviceName: String
    let isRedeploying: Bool
    /// `false` when the project has no environment. Settings, domains and a redeploy need one.
    let hasEnvironment: Bool
    let onShowSettings: () -> Void
    let onShowDomains: () -> Void
    let onRedeploy: () -> Void
    let onAskRailway: () -> Void
    let onRequestDelete: () -> Void

    var body: some View {
        Menu("Manage") {
            Button("Settings", systemImage: "gearshape") { onShowSettings() }
                .disabled(!hasEnvironment)

            Button("Domains", systemImage: "globe") { onShowDomains() }
                .disabled(!hasEnvironment)

            Button("Redeploy", systemImage: "arrow.triangle.2.circlepath") { onRedeploy() }
                .disabled(isRedeploying || !hasEnvironment)

            Button("Ask Railway", systemImage: "bubble.left.and.text.bubble.right") {
                onAskRailway()
            }
            .disabled(!hasEnvironment)

            Divider()

            Button("Delete service…", systemImage: "trash", role: .destructive) {
                onRequestDelete()
            }
        }
        .buttonStyle(.glass)
        .fixedSize()
        .help(
            "Change the settings or the domains of \(serviceName), redeploy it, ask Railway about it or delete it."
        )
        .accessibilityLabel("Manage \(serviceName)")
        .accessibilityInputLabels(["Manage", "Manage \(serviceName)"])
    }
}
