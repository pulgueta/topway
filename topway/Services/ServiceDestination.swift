import TopwayCore

/// The steps of `ServiceView`. Escape and the back button go to `overview`.
enum ServiceDestination: Equatable {
    /// The tabs: variables and deployments.
    case overview
    /// The variable editor. `nil` adds a variable.
    case editVariable(EnvironmentVariable?)
    case logs(Deployment)
    /// The diagnosis of Railway for a failed deployment.
    case explainFailure(Deployment)
    /// A conversation with Railway's agent about the service in the selected environment.
    case askRailway
    /// The name of the service and its settings in the selected environment.
    case settings
    /// The domains of the service in the selected environment.
    case domains
}
