import SwiftUI
import TopwayCore

/// Shows before the first load, after a sign-out, and while a new sign-in or workspace loads:
/// Topway removes the snapshot then.
struct NoSnapshotView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: Health.healthy.symbolName)
                .font(.title2)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text("Open Topway")
                .font(.headline)
            Text("Sign in and choose a workspace to see the health of your services.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
