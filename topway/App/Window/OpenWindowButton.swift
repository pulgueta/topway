import SwiftUI

/// Opens the Topway window, or brings it to the front when it is open.
struct OpenWindowButton: View {
    @Environment(\.openWindow) private var openWindow

    /// Menu items use title-style capitalization, so the command gives "Open Window".
    var title = "Open window"

    var body: some View {
        Button(title, systemImage: "macwindow") {
            openWindow(id: TopwayWindow.id)
            // Topway is an accessory app, so the window can open behind other windows.
            NSApp.activate()
        }
        .help("Open the projects and services in a window with a sidebar (⌘0)")
    }
}
