import SwiftUI

/// A copy of `ProjectsHeader` as the start screen shows it, with no **Refresh**, for the copy
/// of the start screen in the welcome window. `ProjectsHeader` reads `AppState`, and the
/// welcome window must not make one, because `AppState.init` changes the Keychain and
/// `UserDefaults`. This copy has the same parts. When you change `ProjectsHeader`, change this
/// copy too.
struct FragmentProjectsHeader: View {
    var body: some View {
        GlassEffectContainer(spacing: Layout.controlSpacing) {
            HStack(spacing: Layout.controlSpacing) {
                Label {
                    Text("Topway")
                } icon: {
                    Image(systemName: "tram.fill")
                        .foregroundStyle(.tint)
                }
                .font(.headline)

                Spacer(minLength: Layout.controlSpacing)

                SettingsButton()
            }
        }
        .padding(.horizontal, Layout.barPadding)
        .padding(.vertical, 10)
    }
}
