import Testing

@testable import TopwayCore

struct ServerSentEventsTests {
    @Test("A message event gives its data")
    func oneEvent() {
        let text = "event: message\ndata: {\"id\":1}\n\n"

        #expect(ServerSentEvents.messages(in: text) == [#"{"id":1}"#])
    }

    @Test("Each event gives its data, in order")
    func eventsInOrder() {
        let text = "event: message\ndata: first\n\nevent: message\ndata: second\n\n"

        #expect(ServerSentEvents.messages(in: text) == ["first", "second"])
    }

    @Test("The data lines of one event join with a line break")
    func multiLineData() {
        let text = "data: {\"a\":\ndata: 1}\n\n"

        #expect(ServerSentEvents.messages(in: text) == ["{\"a\":\n1}"])
    }

    @Test("Carriage returns end lines, as line feeds do")
    func carriageReturns() {
        let text = "event: message\r\ndata: one\r\n\r\nevent: message\rdata: two\r\r"

        #expect(ServerSentEvents.messages(in: text) == ["one", "two"])
    }

    @Test("Comments, IDs and retry fields give no data")
    func ignoredFields() {
        let text = ": keepalive\nid: 7\nretry: 1000\ndata: payload\n\n: another comment\n\n"

        #expect(ServerSentEvents.messages(in: text) == ["payload"])
    }

    @Test("An event of another type gives no message")
    func otherEventType() {
        let text = "event: ping\ndata: ignored\n\nevent: message\ndata: kept\n\n"

        #expect(ServerSentEvents.messages(in: text) == ["kept"])
    }

    @Test("The last event counts also when no blank line ends it")
    func lastEventWithNoBlankLine() {
        #expect(ServerSentEvents.messages(in: "data: last") == ["last"])
    }

    @Test("Only the first space after the colon goes away")
    func valueSpacing() {
        #expect(
            ServerSentEvents.messages(in: "data:  two spaces\n\ndata:none\n\n") == [
                " two spaces", "none",
            ])
    }

    @Test("One byte order mark at the start is removed, and a mark in the data stays")
    func byteOrderMark() {
        let text = "\u{FEFF}data: first\n\ndata: a\u{FEFF}b\n\n"

        #expect(ServerSentEvents.messages(in: text) == ["first", "a\u{FEFF}b"])
    }
}
