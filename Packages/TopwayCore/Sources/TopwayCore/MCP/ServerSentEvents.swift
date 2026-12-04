/// Reads a body of server-sent events (the `text/event-stream` format of the HTML standard).
/// The MCP server sends its responses as events of the type `message`.
enum ServerSentEvents {
    /// The data of each `message` event, in order. The data lines of one event join with a
    /// line break. Comments and the fields `id` and `retry` give nothing.
    static func messages(in text: String) -> [String] {
        var messages: [String] = []
        var data: [String] = []
        var eventType = ""

        func dispatch() {
            if !data.isEmpty, eventType.isEmpty || eventType == "message" {
                messages.append(data.joined(separator: "\n"))
            }
            data = []
            eventType = ""
        }

        // One byte order mark can start the stream. A mark in the data stays.
        var text = Substring(text)
        if text.unicodeScalars.first == "\u{FEFF}" {
            text = Substring(text.unicodeScalars.dropFirst())
        }

        // A line ends with CRLF, CR or LF. Swift keeps "\r\n" as one character. Other line
        // separators can be in the JSON text of the data.
        let lines = text.split(omittingEmptySubsequences: false) {
            $0 == "\n" || $0 == "\r" || $0 == "\r\n"
        }
        for line in lines {
            if line.isEmpty {
                dispatch()
                continue
            }
            if line.hasPrefix(":") { continue }

            let field: Substring
            var value: Substring = ""
            if let colon = line.firstIndex(of: ":") {
                field = line[..<colon]
                value = line[line.index(after: colon)...]
                if value.hasPrefix(" ") {
                    value = value.dropFirst()
                }
            } else {
                field = line
            }

            switch field {
            case "data": data.append(String(value))
            case "event": eventType = String(value)
            default: break
            }
        }
        // The server can close the stream with no blank line after the last event.
        dispatch()
        return messages
    }
}
