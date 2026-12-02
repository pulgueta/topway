import SwiftUI
import TopwayCore
import WidgetKit

/// The small widget shows the health. The medium widget also names the failing services.
struct HealthWidgetView: View {
    @Environment(\.widgetFamily) private var family

    let snapshot: WidgetSnapshot?

    var body: some View {
        if let snapshot {
            if family == .systemMedium {
                HStack(alignment: .top, spacing: 16) {
                    HealthStatusView(snapshot: snapshot)
                    FailingServicesView(snapshot: snapshot)
                }
            } else {
                HealthStatusView(snapshot: snapshot)
            }
        } else {
            NoSnapshotView()
        }
    }
}

#Preview("Failing", as: .systemMedium) {
    HealthWidget()
} timeline: {
    HealthEntry(
        date: .now,
        snapshot: WidgetSnapshot(
            health: .failing, serviceCount: 9,
            failing: [
                .init(serviceName: "api", projectName: "shop"),
                .init(serviceName: "worker", projectName: "shop"),
                .init(serviceName: "web", projectName: "blog"),
                .init(serviceName: "cron", projectName: "blog"),
            ],
            workspaceName: "Example", date: .now.addingTimeInterval(-300)))
}

#Preview("No snapshot", as: .systemSmall) {
    HealthWidget()
} timeline: {
    HealthEntry(date: .now, snapshot: nil)
}
