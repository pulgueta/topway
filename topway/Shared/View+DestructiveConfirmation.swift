import SwiftUI

extension View {
    /// Shows a Liquid Glass confirmation above this view, and stops input to this view
    /// while the dialog is open. Use it on a view that fills its window, so the dimmed
    /// backdrop covers all content. Each window shows only its own confirmation
    /// (`AppState.pendingConfirmation(in:)`).
    func destructiveConfirmation(
        request: ConfirmationRequest?,
        isLoading: Bool = false,
        reduceMotion: Bool,
        onConfirm: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) -> some View {
        disabled(request != nil)
            // VoiceOver and Voice Control must not get to the content behind the dialog.
            .accessibilityHidden(request != nil)
            .overlay {
                if let request {
                    GlassConfirmationDialog(
                        request: request,
                        isLoading: isLoading,
                        onConfirm: onConfirm,
                        onCancel: onCancel
                    )
                    .id(request.id)
                    // With Reduce Motion, the dialog only fades.
                    .transition(
                        reduceMotion ? .opacity : .scale(scale: 0.96).combined(with: .opacity))
                }
            }
            .animation(.screenChange, value: request?.id)
    }
}
