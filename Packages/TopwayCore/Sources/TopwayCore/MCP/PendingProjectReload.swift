/// When the projects load again after an answer of Railway's agent. The agent can remove the
/// environment or the service of an open Ask Railway screen, and a reload then closes that
/// screen with the answer. So the reload waits while an Ask Railway screen is open in a window,
/// and runs one time when the last one closes.
public struct PendingProjectReload<Window: Hashable> {
    private var openScreens: Set<Window> = []
    private var isWaiting = false

    public init() {}

    /// - Returns: `true` when the projects must load now.
    public mutating func answerArrived() -> Bool {
        guard openScreens.isEmpty else {
            isWaiting = true
            return false
        }
        return true
    }

    public mutating func screenOpened(in window: Window) {
        openScreens.insert(window)
    }

    /// - Returns: `true` when the reload that waits must run now.
    public mutating func screenClosed(in window: Window) -> Bool {
        openScreens.remove(window)
        guard openScreens.isEmpty, isWaiting else { return false }
        isWaiting = false
        return true
    }
}
