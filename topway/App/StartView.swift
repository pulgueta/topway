import SwiftUI

/// The start screen. It shows when Topway has no sign-in. In a build with no OAuth client ID,
/// **Sign in with Railway** is not available, and a link opens the guide that tells how to add
/// a client ID.
struct StartView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL
    /// `false` while the window is closed. A closed window must not speak.
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        // The sign-in window takes the focus, so the menu bar window can close. When it
        // opens again, VoiceOver says the result.
        let announcement = appState.signInError ?? appState.sessionNotice

        ContentUnavailableView {
            Label("Connect Topway to Railway", systemImage: "key")
        } description: {
            VStack(spacing: Layout.controlSpacing) {
                Text(description)
                if !appState.canSignIn {
                    Button("Read the build guide") { openBuildGuide() }
                        .buttonStyle(.link)
                        .help("Open the guide on GitHub in your browser.")
                }
                if let error = appState.signInError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }
        } actions: {
            SignInButton(
                title: appState.signInError == nil ? "Sign in with Railway" : "Try again"
            )
            .buttonStyle(.glassProminent)
            .disabled(!appState.canSignIn)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: appearsActive ? announcement : nil) {
            guard appearsActive, let announcement else { return }
            AccessibilityNotification.Announcement(announcement).post()
        }
    }

    private var description: String {
        if !appState.canSignIn {
            "This build has no Railway OAuth client ID, so it cannot sign in. To sign in, add a client ID and build Topway again."
        } else if appState.isSigningIn {
            "Complete the sign-in in the browser window."
        } else if let notice = appState.sessionNotice {
            notice
        } else {
            "Sign in with your Railway account, and select the workspaces that Topway can use. Topway keeps the sign-in in the Keychain of this Mac."
        }
    }

    private func openBuildGuide() {
        if let url = URL(
            string: "https://github.com/pulgueta/topway/blob/main/docs/own-your-build.md")
        {
            openURL(url)
        }
    }
}

#Preview {
    StartView()
        .environment(AppState())
        .frame(width: Layout.windowWidth, height: Layout.windowHeight)
}
