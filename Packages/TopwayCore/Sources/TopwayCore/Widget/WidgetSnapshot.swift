import Foundation

/// The health that the widget shows. After each project load, the app writes it to the
/// defaults of the App Group. The widget reads it there: the widget never calls Railway and
/// has no token.
///
/// The snapshot has names only: the failing services, their projects and the workspace. It has
/// no ID, no variable and no token.
public struct WidgetSnapshot: Codable, Sendable, Equatable {
    /// A service with a failed or crashed latest deployment.
    public struct FailingService: Codable, Sendable, Equatable {
        public let serviceName: String
        public let projectName: String

        public init(serviceName: String, projectName: String) {
            self.serviceName = serviceName
            self.projectName = projectName
        }
    }

    /// The App Group of the app and the widget. A macOS app group ID that starts with the
    /// Team ID needs no provisioning profile.
    public static let appGroupID = "7QNFW3929Z.com.pulgueta.topway"
    /// The key of the snapshot in the defaults of the App Group.
    public static let defaultsKey = "widgetSnapshot"

    public let health: Health
    /// The services with a deployment. A service counts one time in each environment, as in
    /// `HealthSummary`.
    public let serviceCount: Int
    /// In the order of the projects.
    public let failing: [FailingService]
    /// `nil` before the account loads.
    public let workspaceName: String?
    /// The time of the project load.
    public let date: Date

    public init(
        health: Health, serviceCount: Int, failing: [FailingService], workspaceName: String?,
        date: Date
    ) {
        self.health = health
        self.serviceCount = serviceCount
        self.failing = failing
        self.workspaceName = workspaceName
        self.date = date
    }

    public init(projects: [Project], workspaceName: String?, date: Date) {
        let summary = HealthSummary(projects: projects)
        self.init(
            health: summary.health,
            serviceCount: projects.flatMap(\.serviceStatuses).count,
            failing: summary.failing.map {
                FailingService(serviceName: $0.serviceName, projectName: $0.projectName)
            },
            workspaceName: workspaceName,
            date: date)
    }

    /// `true` for the first snapshot, and when the widget shows something different. A new
    /// time alone gives `false`, because WidgetKit limits the reloads. The widget reads the
    /// snapshot again on its own schedule, so its time stays near.
    public func needsReload(after earlier: WidgetSnapshot?) -> Bool {
        guard let earlier else { return true }
        return health != earlier.health || serviceCount != earlier.serviceCount
            || failing != earlier.failing || workspaceName != earlier.workspaceName
    }

    // MARK: - Storage

    public func save(to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }

    /// `nil` when there is no snapshot, or when the data is not a snapshot.
    public static func load(from defaults: UserDefaults) -> WidgetSnapshot? {
        guard let data = defaults.data(forKey: defaultsKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    public static func remove(from defaults: UserDefaults) {
        defaults.removeObject(forKey: defaultsKey)
    }

    // MARK: - Wording

    public var title: String {
        switch health {
        case .healthy: "Healthy"
        case .inProgress: "In progress"
        case .failing: "Failing"
        }
    }

    /// The words of `HealthSummary.statusDescription`, which the menu bar icon says. When all
    /// is healthy, the number of services.
    public var detail: String {
        switch health {
        case .healthy:
            serviceCount == 0
                ? "No services" : "\(serviceCount) service\(serviceCount == 1 ? "" : "s")"
        case .inProgress:
            "Build or deploy in progress"
        case .failing:
            "\(failing.count) service\(failing.count == 1 ? "" : "s") failing"
        }
    }

    /// The text below a list that shows the first `shown` failing services, for example
    /// "2 more". `nil` when the list shows all of them.
    public func moreFailingText(shown: Int) -> String? {
        let hidden = failing.count - shown
        return hidden > 0 ? "\(hidden) more" : nil
    }
}
