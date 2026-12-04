import SwiftUI
import TopwayCore

/// One entry of a conversation with Railway's agent: a message of the user, an answer, a
/// problem that the agent reported, a failed request, or a note of Topway.
struct AgentEntryView: View {
    let entry: AgentConversation.Entry

    private var title: String? {
        switch entry.role {
        case .question: "You"
        case .answer: "Railway's agent"
        case .problem: "Railway's agent did not complete the task"
        case .failure: "No answer from Railway's agent"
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
            case .failure:
                // The text is the error of Topway, not of Railway AI.
                Label {
                    Text(entry.text)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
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
