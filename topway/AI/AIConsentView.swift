import SwiftUI

/// Tells the user what Railway AI sends and where, before Topway sends anything. The screen
/// that shows it has **Turn on Railway AI** in its bottom bar. It is content, not a sheet,
/// because a sheet closes the menu bar window.
struct AIConsentView: View {
    /// The Railway page with the price of the agent. Settings links to it too.
    static let agentPricingAddress = "https://docs.railway.com/pricing#railway-agent"

    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Turn on Railway AI")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                Text(
                    "Railway AI explains failed deployments and answers questions about your services."
                )

                Text(
                    "Topway sends your question and the IDs of the project, environment, service and deployment to Railway, through the Railway MCP server. Only Railway gets this data. Railway processes it under its own terms. Topway collects no data."
                )

                Label {
                    Text("Ask Railway can change your Railway resources. It acts as you.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }

                Text(
                    "Railway charges for each request to its agent, also when the agent changes nothing. The cost depends on the AI model."
                )

                Button("Railway Agent pricing") { open(Self.agentPricingAddress) }
                    .buttonStyle(.link)
                    .help("Open the Railway Agent pricing in your browser.")

                Text("To turn Railway AI off, go to Settings > Railway AI.")
                    .foregroundStyle(.secondary)

                Button("Read the Railway privacy policy") {
                    open("https://railway.com/legal/privacy")
                }
                .buttonStyle(.link)
                .help("Open the Railway privacy policy in your browser.")
            }
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Layout.contentInset)
        }
    }

    private func open(_ address: String) {
        if let url = URL(string: address) {
            openURL(url)
        }
    }
}

#Preview {
    AIConsentView()
        .frame(width: Layout.windowWidth, height: Layout.windowHeight)
}
