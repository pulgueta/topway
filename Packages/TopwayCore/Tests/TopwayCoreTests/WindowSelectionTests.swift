import Testing
import TopwayCore

struct WindowSelectionTests {
    private let projects = [
        Project(
            id: "p1",
            name: "shop",
            services: ServiceConnection(edges: [
                ServiceEdge(node: Service(id: "s1", name: "web")),
                ServiceEdge(node: Service(id: "s2", name: "worker")),
            ]),
            environments: EnvironmentConnection(edges: [])
        ),
        Project(
            id: "p2",
            name: "blog",
            services: ServiceConnection(edges: [ServiceEdge(node: Service(id: "s3", name: "api"))]),
            environments: EnvironmentConnection(edges: [])
        ),
    ]

    @Test("A service that is still in its project stays selected")
    func keepsService() {
        let selection = WindowSelection.service(projectId: "p1", serviceId: "s2")
        #expect(WindowSelection.reconciled(selection, projects: projects) == selection)
    }

    @Test("A deleted service gives no selection")
    func deletedService() {
        let selection = WindowSelection.service(projectId: "p1", serviceId: "s9")
        #expect(WindowSelection.reconciled(selection, projects: projects) == nil)
    }

    @Test("A service of a deleted project gives no selection")
    func deletedProject() {
        let selection = WindowSelection.service(projectId: "p9", serviceId: "s1")
        #expect(WindowSelection.reconciled(selection, projects: projects) == nil)
    }

    @Test("A service is found only in its own project")
    func otherProject() {
        let selection = WindowSelection.service(projectId: "p2", serviceId: "s1")
        #expect(WindowSelection.reconciled(selection, projects: projects) == nil)
    }

    @Test("The usage belongs to the workspace, so it stays also with no projects")
    func keepsUsage() {
        #expect(WindowSelection.reconciled(.usage, projects: projects) == .usage)
        #expect(WindowSelection.reconciled(.usage, projects: []) == .usage)
    }

    @Test("With no selection, there is no selection")
    func noSelection() {
        #expect(WindowSelection.reconciled(nil, projects: projects) == nil)
    }
}
