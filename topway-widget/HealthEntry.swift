import TopwayCore
import WidgetKit

/// One state of the widget. WidgetKit reads it outside the main actor.
nonisolated struct HealthEntry: TimelineEntry {
    let date: Date
    /// `nil` when Topway wrote no snapshot: there is no sign-in, or no load yet.
    let snapshot: WidgetSnapshot?
}
