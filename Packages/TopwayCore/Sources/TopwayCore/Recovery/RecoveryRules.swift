public enum RecoveryRules {
    /// The actions for a failed load. The most useful action is first.
    ///
    /// A rejected token fails again on each retry, so the user gets no retry. The user signs in
    /// again, and can select other workspaces on the Railway consent page.
    public static func actions(isTokenRejected: Bool) -> [RecoveryAction] {
        if isTokenRejected {
            return [.signIn]
        }
        return [.retry, .openSettings]
    }
}
