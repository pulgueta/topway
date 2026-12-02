import SwiftUI

/// The window that shows a view. Both windows share one `AppState`, so a confirmation keeps
/// the window where the user asked for it, and only that window shows the dialog.
enum WindowKind {
    /// The menu bar window, a `MenuBarExtra` with the `.window` style.
    case menuBar
    /// The Topway window, with the sidebar (`TopwayWindow`).
    case topway
}

extension EnvironmentValues {
    /// The window of the view. Only `TopwayWindow` sets it, so the menu bar window uses the
    /// default.
    @Entry var windowKind: WindowKind = .menuBar
}
