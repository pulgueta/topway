import SwiftUI

/// The picture on the stage of a page: a part of Topway. Pages 1 to 3 show a bundled image,
/// made from invented data. The last page shows a copy of the start screen, made with the views
/// of the app. It is a picture, not a control: the pointer, the keyboard and VoiceOver cannot
/// use the controls in it, and VoiceOver reads one short description.
struct WelcomeFragment: View {
    let page: WelcomePage

    var body: some View {
        content
            .allowsHitTesting(false)
            // Tab does not stop on the controls in the copy when keyboard navigation is on.
            // `.disabled(true)` also does this, but it dims the buttons.
            .focusable(false)
            // `.ignore`, not `.combine`: a combined element gets the actions of the buttons
            // in the copy, and VoiceOver then offers them.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(page.pictureDescription)
            .accessibilityAddTraits(.isImage)
    }

    /// Each image has a light and a dark variant, because it shows the stage around the copy.
    @ViewBuilder
    private var content: some View {
        switch page {
        case .welcome: Image(.welcomeProjects)
        case .health: Image(.welcomeHealth)
        case .actions: Image(.welcomeDeployments)
        case .start:
            StartFragment()
                // The copies are dark in all appearances, as in the App Store screenshots.
                // Only the copy gets this value: the images must keep the appearance of
                // the window to show the variant with the correct stage.
                .environment(\.colorScheme, .dark)
        }
    }
}
