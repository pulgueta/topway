import SwiftUI
import TopwayCore

/// The menu bar icon. It shows the overall health of the projects.
struct MenuBarLabel: View {
    let health: HealthSummary

    var body: some View {
        // The menu bar shows only the icon. The title stays the accessibility label.
        Label(accessibilityText, systemImage: health.health.symbolName)
    }

    private var accessibilityText: String {
        health.statusDescription.map { "Topway, \($0)" } ?? "Topway"
    }
}

#Preview {
    MenuBarLabel(health: HealthSummary(projects: []))
}
