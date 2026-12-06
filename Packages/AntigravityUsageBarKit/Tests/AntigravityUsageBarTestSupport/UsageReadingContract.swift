import AntigravityUsageBarCore
import Testing

/// The promises ``AntigravityUsageBarCore/UsageReading`` makes, checked against any
/// implementation of it (`.claude/rules/testing.md` › One Contract Suite per Port).
///
/// `AntigravityUsageBarCoreTests` runs ``check(_:)`` against ``FakeUsageReader`` on every
/// `just test`; `AntigravityUsageBarPlatformTests` runs it against `AgyCLIUsageReader`
/// under `.requiresLocalMachine` (`just test-local`). Every clause is one the port's `///`
/// states; a new clause is stated there first.
package enum UsageReadingContract {
    /// How many times ``violations(of:)`` asks: the usage is read afresh on every
    /// refresh, so a promise kept only by the first answer is not kept.
    static let askCount = 2

    /// A description of every broken promise, empty when `reader` keeps them all.
    package static func violations(of reader: some UsageReading) async -> [String] {
        var broken: [String] = []
        for ask in 1 ... askCount {
            do throws(UsageError) {
                // Any exit status is an answer, so a report breaks nothing.
                _ = try await reader.readUsage()
            } catch {
                switch error {
                case .cancelled, .cliFailed(status: nil), .cliNotFound, .timedOut:
                    break

                case .cliFailed, .notSignedIn, .unexpectedOutput:
                    broken.append("answer \(ask) of \(askCount) throws \(error)")
                }
            }
        }
        return broken
    }

    /// Records an issue for every promise `reader` breaks.
    package static func check(_ reader: some UsageReading) async {
        let broken = await violations(of: reader)
        #expect(broken.isEmpty, "\(type(of: reader)) breaks the UsageReading contract: \(broken)")
    }
}
