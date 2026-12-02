import Foundation
import Testing

@testable import TopwayCore

struct WidgetSnapshotTests {
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("A snapshot has the health, the service count and the failing services of the projects")
    func fromProjects() {
        let snapshot = WidgetSnapshot(
            projects: [
                makeProject("shop", statuses: ["SUCCESS", "CRASHED"]),
                makeProject("blog", statuses: ["FAILED", "BUILDING"]),
            ],
            workspaceName: "Acme", date: date)

        #expect(snapshot.health == .failing)
        #expect(snapshot.serviceCount == 4)
        #expect(
            snapshot.failing == [
                WidgetSnapshot.FailingService(serviceName: "s1", projectName: "shop"),
                WidgetSnapshot.FailingService(serviceName: "s0", projectName: "blog"),
            ])
        #expect(snapshot.workspaceName == "Acme")
        #expect(snapshot.date == date)
    }

    @Test("No projects give a healthy snapshot with no services")
    func noProjects() {
        let snapshot = WidgetSnapshot(projects: [], workspaceName: nil, date: date)

        #expect(snapshot.health == .healthy)
        #expect(snapshot.serviceCount == 0)
        #expect(snapshot.failing.isEmpty)
    }

    @Test("A saved snapshot loads with the same values, and a removed one loads as nil")
    func storage() throws {
        let suite = "WidgetSnapshotTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let snapshot = WidgetSnapshot(
            projects: [makeProject("shop", statuses: ["FAILED"])], workspaceName: "Acme",
            date: date)

        #expect(WidgetSnapshot.load(from: defaults) == nil)
        snapshot.save(to: defaults)
        #expect(WidgetSnapshot.load(from: defaults) == snapshot)
        WidgetSnapshot.remove(from: defaults)
        #expect(WidgetSnapshot.load(from: defaults) == nil)
    }

    @Test("Data that is not a snapshot loads as nil")
    func invalidData() throws {
        let suite = "WidgetSnapshotTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set(Data("{\"health\":\"unknown\"}".utf8), forKey: WidgetSnapshot.defaultsKey)

        #expect(WidgetSnapshot.load(from: defaults) == nil)
    }

    @Test("The first snapshot reloads the widget")
    func firstSnapshot() {
        let snapshot = WidgetSnapshot(projects: [], workspaceName: nil, date: date)

        #expect(snapshot.needsReload(after: nil))
    }

    @Test("A new time alone does not reload the widget")
    func newTimeOnly() {
        let projects = [makeProject("shop", statuses: ["SUCCESS", "FAILED"])]
        let earlier = WidgetSnapshot(projects: projects, workspaceName: "Acme", date: date)
        let later = WidgetSnapshot(
            projects: projects, workspaceName: "Acme", date: date.addingTimeInterval(3600))

        #expect(!later.needsReload(after: earlier))
    }

    @Test(
        "A change of what the widget shows reloads the widget",
        arguments: [
            // The health changes.
            (["SUCCESS", "BUILDING"], "Acme"),
            // The number of services changes.
            (["SUCCESS", "SUCCESS", "SUCCESS"], "Acme"),
            // A different service fails.
            (["FAILED", "SUCCESS"], "Acme"),
            // The workspace changes.
            (["SUCCESS", "FAILED"], "Other"),
        ])
    func contentChange(statuses: [String], workspaceName: String) {
        let earlier = WidgetSnapshot(
            projects: [makeProject("shop", statuses: ["SUCCESS", "FAILED"])],
            workspaceName: "Acme", date: date)
        let later = WidgetSnapshot(
            projects: [makeProject("shop", statuses: statuses)], workspaceName: workspaceName,
            date: date)

        #expect(later.needsReload(after: earlier))
    }

    @Test(
        "The title and the detail say the health with the words of the menu bar",
        arguments: [
            ([String](), "Healthy", "No services"),
            (["SUCCESS"], "Healthy", "1 service"),
            (["SUCCESS", "SLEEPING"], "Healthy", "2 services"),
            (["SUCCESS", "DEPLOYING"], "In progress", "Build or deploy in progress"),
            (["CRASHED", "SUCCESS"], "Failing", "1 service failing"),
            (["CRASHED", "FAILED", "BUILDING"], "Failing", "2 services failing"),
        ])
    func wording(statuses: [String], title: String, detail: String) {
        let snapshot = WidgetSnapshot(
            projects: [makeProject("shop", statuses: statuses)], workspaceName: nil, date: date)

        #expect(snapshot.title == title)
        #expect(snapshot.detail == detail)
    }

    @Test(
        "The text after a short list of failing services gives the number of the others",
        arguments: [
            (2, 3, String?.none),
            (3, 3, nil),
            (4, 3, "1 more"),
            (6, 3, "3 more"),
        ])
    func moreFailing(failingCount: Int, shown: Int, expected: String?) {
        let statuses = Array(repeating: "FAILED", count: failingCount)
        let snapshot = WidgetSnapshot(
            projects: [makeProject("shop", statuses: statuses)], workspaceName: nil, date: date)

        #expect(snapshot.moreFailingText(shown: shown) == expected)
    }

    /// Makes a project with one production environment and one service for each status.
    private func makeProject(_ name: String, statuses: [String]) -> Project {
        let services = statuses.indices.map { Service(id: "\(name)-s\($0)", name: "s\($0)") }
        let environment = RailwayEnvironment(
            id: "\(name)-production", name: "production",
            instances: zip(services, statuses).enumerated().map { index, pair in
                ServiceInstance(
                    serviceId: pair.0.id,
                    latestDeployment: Deployment(
                        id: "\(name)-d\(index)", status: pair.1, staticUrl: nil,
                        createdAt: "2026-11-10T10:00:00Z"))
            })
        return Project(
            id: name, name: name,
            services: ServiceConnection(edges: services.map { ServiceEdge(node: $0) }),
            environments: EnvironmentConnection(edges: [EnvironmentEdge(node: environment)]))
    }
}
