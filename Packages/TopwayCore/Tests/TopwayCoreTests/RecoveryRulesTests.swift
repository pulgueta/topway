import Foundation
import Testing
import TopwayCore

struct RecoveryRulesTests {
    @Test("A rejected token offers only Sign in again, and no retry")
    func rejectedToken() {
        let actions = RecoveryRules.actions(isTokenRejected: true)

        #expect(actions == [.signIn])
    }

    @Test("Other failures offer a retry first, then Settings")
    func otherFailure() {
        let actions = RecoveryRules.actions(isTokenRejected: false)

        #expect(actions == [.retry, .openSettings])
    }

    @Test("Only the unauthorized error means that Railway rejected the token")
    func tokenRejectedErrors() {
        #expect(RailwayError.unauthorized.isTokenRejected)

        let otherErrors: [RailwayError] = [
            .invalidURL,
            .networkError(URLError(.notConnectedToInternet)),
            .decodingError(URLError(.cannotParseResponse)),
            .graphQLError("Not found"),
            .rateLimited(retryAfter: nil),
            .httpStatus(500, message: nil),
            .cancelled,
            .unknown,
        ]
        for error in otherErrors {
            #expect(!error.isTokenRejected, "\(error)")
        }
    }
}
