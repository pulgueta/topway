import SwiftUI
import TopwayCore

/// One entry of a conversation with Railway's agent: a message of the user, an answer, a
/// problem that the agent reported, or a note of Topway.
struct AgentEntryView: View {
    let entry: AgentConversation.Entry

    private var title: String? {
        switch entry.role {
        case .question: "You"
        case .answer: "Railway's agent"
        case .problem: "Railway's agent did not complete the task"
        case .note: nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let title {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            switch entry.role {
            case .question:
                Text(entry.text)
                    .fontWeight(.medium)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            case .answer:
                RailwayAIText(text: entry.text)
            case .problem:
                Label {
                    RailwayAIText(text: entry.text)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            case .note:
                Text(entry.text)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // VoiceOver reads who wrote the text, then the text.
        .accessibilityElement(children: .combine)
    }
}
