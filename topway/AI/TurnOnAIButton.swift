import SwiftUI

/// The prominent button of a Railway AI screen while the user did not agree to Railway AI.
/// The screen shows `AIConsentView` above it.
struct TurnOnAIButton: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Button("Turn on Railway AI") { appState.isAIEnabled = true }
            .buttonStyle(.glassProminent)
            .help("Agree to send data to Railway for Railway AI. You can turn it off in Settings.")
    }
}
