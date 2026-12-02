import Foundation
import TopwayCore
import WidgetKit

/// Reads the snapshot that Topway writes to the defaults of the App Group. The widget has no
/// network access and no token. WidgetKit calls it outside the main actor.
nonisolated struct HealthTimelineProvider: TimelineProvider {
    /// Topway reloads the widget when the health changes. When it does not change, WidgetKit
    /// reads the snapshot again after this time, so the widget shows a near "Updated" time.
    private static let refreshInterval: TimeInterval = 15 * 60

    func placeholder(in context: Context) -> HealthEntry {
        HealthEntry(
            date: .now,
            snapshot: WidgetSnapshot(
                health: .healthy, serviceCount: 8, failing: [], workspaceName: nil, date: .now))
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (HealthEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(
        in context: Context, completion: @escaping @Sendable (Timeline<HealthEntry>) -> Void
    ) {
        let entry = currentEntry()
        let next = entry.date.addingTimeInterval(Self.refreshInterval)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func currentEntry() -> HealthEntry {
        let defaults = UserDefaults(suiteName: WidgetSnapshot.appGroupID)
        return HealthEntry(date: .now, snapshot: defaults.flatMap(WidgetSnapshot.load(from:)))
    }
}
