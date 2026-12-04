import Testing

@testable import TopwayCore

struct AgentConversationTests {
    private let scope = AgentScope(projectId: "p1", environmentId: "e1", serviceId: "s1")

    @Test("A new conversation needs the change warning before the first message")
    func warningBeforeFirstMessage() {
        var conversation = AgentConversation()
        #expect(conversation.needsChangeWarning)

        _ = conversation.ask("Why does it crash?", in: scope)

        #expect(!conversation.needsChangeWarning)
    }

    @Test("The first message starts a new thread and waits for the answer")
    func firstMessage() {
        var conversation = AgentConversation()

        let request = conversation.ask("Why does it crash?", in: scope)

        #expect(
            request
                == AgentRequest(scope: scope, message: "Why does it crash?", threadId: nil))
        #expect(conversation.isWaiting)
        #expect(conversation.entries.map(\.role) == [.question])
    }

    @Test("A follow-up continues the thread of the last answer")
    func followUp() {
        var conversation = AgentConversation()
        _ = conversation.ask("Why does it crash?", in: scope)
        conversation.receive(AgentReply(text: "Still working.", threadId: "t1", isError: false))

        let request = conversation.ask("And now?", in: scope)

        #expect(request.threadId == "t1")
        #expect(conversation.entries.map(\.role) == [.question, .answer, .question])
        #expect(conversation.entries[1].text == "Still working.")
    }

    @Test("An answer with no thread keeps the earlier thread")
    func threadStays() {
        var conversation = AgentConversation()
        _ = conversation.ask("One", in: scope)
        conversation.receive(AgentReply(text: "A", threadId: "t1", isError: false))
        _ = conversation.ask("Two", in: scope)
        conversation.receive(AgentReply(text: "B", threadId: nil, isError: false))

        #expect(conversation.ask("Three", in: scope).threadId == "t1")
    }

    @Test("A tool error shows as a problem")
    func problem() {
        var conversation = AgentConversation()
        _ = conversation.ask("Delete the cache", in: scope)

        conversation.receive(AgentReply(text: "Not permitted", threadId: nil, isError: true))

        #expect(conversation.entries.last?.role == .problem)
        #expect(!conversation.isWaiting)
    }

    @Test("An answer with no text says so")
    func emptyAnswer() {
        var conversation = AgentConversation()
        _ = conversation.ask("Hello", in: scope)

        conversation.receive(AgentReply(text: "", threadId: nil, isError: false))

        #expect(conversation.entries.last?.text == "Railway's agent sent no text.")
    }

    @Test("A failed request ends the wait and keeps the error in the conversation")
    func failedRequest() {
        var conversation = AgentConversation()
        _ = conversation.ask("Hello", in: scope)
        conversation.receive(AgentReply(text: "A", threadId: "t1", isError: false))
        _ = conversation.ask("Again", in: scope)

        conversation.fail("The request timed out.")

        #expect(!conversation.isWaiting)
        #expect(conversation.entries.map(\.role) == [.question, .answer, .question, .failure])
        #expect(conversation.entries.last?.text == "The request timed out.")
        #expect(conversation.ask("Next", in: scope).threadId == "t1")
    }

    @Test("Stop ends the wait with a note, and a late answer or failure changes nothing")
    func stop() {
        var conversation = AgentConversation()
        _ = conversation.ask("Hello", in: scope)

        conversation.stop()
        conversation.receive(AgentReply(text: "Late", threadId: "t9", isError: false))
        conversation.fail("Late failure")

        #expect(!conversation.isWaiting)
        #expect(conversation.entries.map(\.role) == [.question, .note])
        #expect(
            conversation.entries.last?.text
                == "You stopped waiting. Railway's agent can continue the task on Railway.")
        #expect(conversation.ask("Again", in: scope).threadId == nil)
    }

    @Test("Each entry has its own ID")
    func entryIDs() {
        var conversation = AgentConversation()
        _ = conversation.ask("One", in: scope)
        conversation.receive(AgentReply(text: "A", threadId: nil, isError: false))
        _ = conversation.ask("Two", in: scope)

        #expect(Set(conversation.entries.map(\.id)).count == 3)
    }

    @Test("Answers and problems count as replies; failures and stops do not")
    func replyCount() {
        var conversation = AgentConversation()
        #expect(conversation.replyCount == 0)

        _ = conversation.ask("One", in: scope)
        conversation.receive(AgentReply(text: "A", threadId: nil, isError: false))
        _ = conversation.ask("Two", in: scope)
        conversation.receive(AgentReply(text: "Not permitted", threadId: nil, isError: true))
        _ = conversation.ask("Three", in: scope)
        conversation.fail("No connection")
        _ = conversation.ask("Four", in: scope)
        conversation.stop()

        #expect(conversation.replyCount == 2)
    }

    @Test("Answers, problems and failures have an announcement; questions and notes do not")
    func announcements() {
        var conversation = AgentConversation()
        _ = conversation.ask("One", in: scope)
        #expect(conversation.entries.last?.announcement == nil)

        conversation.receive(AgentReply(text: "A", threadId: nil, isError: false))
        #expect(conversation.entries.last?.announcement == "Railway's agent answered.")

        _ = conversation.ask("Two", in: scope)
        conversation.receive(AgentReply(text: "Not permitted", threadId: nil, isError: true))
        #expect(
            conversation.entries.last?.announcement
                == "Railway's agent did not complete the task.")

        _ = conversation.ask("Three", in: scope)
        conversation.fail("No connection.")
        #expect(
            conversation.entries.last?.announcement
                == "No answer from Railway's agent. No connection.")

        _ = conversation.ask("Four", in: scope)
        conversation.stop()
        #expect(conversation.entries.last?.announcement == nil)
    }
}
