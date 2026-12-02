/// The overall health of the projects.
public enum Health: String, Codable, Sendable {
    /// No service fails, and no build or deploy runs.
    case healthy
    /// A build or a deploy runs, and no service fails.
    case inProgress
    /// One or more services failed or crashed.
    case failing

    /// The SF Symbol of the menu bar icon. The widget shows the same symbol. When it changes,
    /// make the image `WelcomeHealth` of the welcome window again.
    public var symbolName: String {
        switch self {
        case .healthy: "tram.fill"
        case .inProgress: "arrow.triangle.2.circlepath"
        case .failing: "exclamationmark.triangle.fill"
        }
    }
}
