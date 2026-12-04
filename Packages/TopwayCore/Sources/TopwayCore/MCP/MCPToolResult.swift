/// The result of a `tools/call` request: the content items and a flag for a failed tool.
public struct MCPToolResult: Decodable, Equatable, Sendable {
    struct Content: Decodable, Equatable, Sendable {
        let type: String
        let text: String?
    }

    let content: [Content]
    /// `true` when the tool failed. The text then says why.
    public let isError: Bool
    let structuredContent: JSONValue?

    private enum CodingKeys: String, CodingKey {
        case content, isError, structuredContent
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        content = try container.decodeIfPresent([Content].self, forKey: .content) ?? []
        isError = try container.decodeIfPresent(Bool.self, forKey: .isError) ?? false
        structuredContent = try container.decodeIfPresent(
            JSONValue.self, forKey: .structuredContent)
    }

    /// The text items, in order, with a blank line between them. Other items, such as
    /// images, are left out.
    public var text: String {
        content.filter { $0.type == "text" }.compactMap(\.text).joined(separator: "\n\n")
    }
}
