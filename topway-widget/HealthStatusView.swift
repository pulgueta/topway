import SwiftUI
import TopwayCore
import WidgetKit

/// The symbol of the menu bar icon, the health in words, and the time of the snapshot.
struct HealthStatusView: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                // The title says the health, so the color is not the only sign.
                Image(systemName: snapshot.health.symbolName)
                    .font(.title2)
                    .foregroundStyle(color)
                    .widgetAccentable()
                    .accessibilityHidden(true)
                Spacer(minLength: 4)
                if let workspaceName = snapshot.workspaceName {
                    Text(workspaceName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Text(snapshot.title)
                .font(.headline)
            Text(snapshot.detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text("Updated \(Text(.currentDate, format: updatedFormat))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// The colors of the deployment status in the app.
    private var color: Color {
        switch snapshot.health {
        case .healthy: .green
        case .inProgress: .yellow
        case .failing: .red
        }
    }

    /// "now", "5 minutes ago", "yesterday". The text changes by itself as the time goes.
    private var updatedFormat: SystemFormatStyle.DateReference {
        .reference(to: snapshot.date, allowedFields: [.minute, .hour, .day], maxFieldCount: 1)
    }
}
