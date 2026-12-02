import SwiftUI
import TopwayCore

/// The first failing services of the medium widget, each with its project.
struct FailingServicesView: View {
    /// The medium widget has space for three rows and the "more" line.
    private static let shownCount = 3

    let snapshot: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if snapshot.failing.isEmpty {
                Text("No failing services")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                let shown = snapshot.failing.prefix(Self.shownCount)
                ForEach(shown.indices, id: \.self) { index in
                    HStack(spacing: 4) {
                        Text(shown[index].serviceName)
                            .fontWeight(.medium)
                            .layoutPriority(1)
                        Text(shown[index].projectName)
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline)
                    .lineLimit(1)
                    .accessibilityElement(children: .combine)
                }
                if let more = snapshot.moreFailingText(shown: Self.shownCount) {
                    Text(more)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
