import Testing

@testable import TopwayCore

struct PendingProjectReloadTests {
    private enum Window: Hashable, Sendable {
        case menuBar
        case topway
    }

    @Test("With no Ask Railway screen open, an answer loads the projects at once")
    func noScreen() {
        var reload = PendingProjectReload<Window>()

        let reloadsNow = reload.answerArrived()

        #expect(reloadsNow)
    }

    @Test("An open screen makes the reload wait until the last screen closes, one time")
    func waitsForLastScreen() {
        var reload = PendingProjectReload<Window>()
        reload.screenOpened(in: .menuBar)
        reload.screenOpened(in: .topway)

        let firstAnswer = reload.answerArrived()
        let secondAnswer = reload.answerArrived()
        let menuBarClosed = reload.screenClosed(in: .menuBar)
        let topwayClosed = reload.screenClosed(in: .topway)
        let topwayClosedAgain = reload.screenClosed(in: .topway)
        let laterAnswer = reload.answerArrived()

        #expect(!firstAnswer)
        #expect(!secondAnswer)
        #expect(!menuBarClosed)
        #expect(topwayClosed)
        #expect(!topwayClosedAgain)
        #expect(laterAnswer)
    }

    @Test("A screen that closes with no answer does not load the projects")
    func closeWithNoAnswer() {
        var reload = PendingProjectReload<Window>()
        reload.screenOpened(in: .menuBar)

        let reloadsNow = reload.screenClosed(in: .menuBar)

        #expect(!reloadsNow)
    }

    @Test("A window has one Ask Railway screen, so a second open counts one time")
    func oneScreenPerWindow() {
        var reload = PendingProjectReload<Window>()
        reload.screenOpened(in: .menuBar)
        reload.screenOpened(in: .menuBar)

        let reloadsAtAnswer = reload.answerArrived()
        let reloadsAtClose = reload.screenClosed(in: .menuBar)

        #expect(!reloadsAtAnswer)
        #expect(reloadsAtClose)
    }
}
