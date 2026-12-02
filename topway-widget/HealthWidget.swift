import SwiftUI
import WidgetKit

/// The health of the Railway services, from the snapshot that Topway writes after each load.
/// A click opens Topway.
@main
struct HealthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HealthWidget", provider: HealthTimelineProvider()) { entry in
            HealthWidgetView(snapshot: entry.snapshot)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Service health")
        .description("Shows the health of the services in your Railway workspace.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
