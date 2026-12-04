import SwiftUI

/// Text that Railway AI wrote. Inline Markdown, such as bold text, code and links, shows with
/// its style, and the line breaks stay. The user can select and copy the text.
struct RailwayAIText: View {
    let text: String

    var body: some View {
        Text(Self.styled(text))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func styled(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}
