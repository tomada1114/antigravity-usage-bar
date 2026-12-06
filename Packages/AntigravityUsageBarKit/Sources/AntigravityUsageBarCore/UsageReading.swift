/// A port: "what does `agy usage --json` print right now?"
///
/// `AntigravityUsageBarPlatform`'s `AgyCLIUsageReader` runs the command ``AgyCLI``
/// describes; tests substitute `FakeUsageReader`. The adapter only carries the answer
/// across: what an exit status or the printed JSON means is
/// ``UsageReport/snapshot()``'s decision, in Core.
public protocol UsageReading: Sendable {
    /// Runs the command once and hands back whatever it printed and how it exited.
    ///
    /// Any exit status is an answer, not an error — a failed sign-in check included. The
    /// only errors are about getting no answer at all: ``UsageError/cliNotFound`` when no
    /// `agy` executable is installed where ``AgyCLI/candidatePaths(home:)`` looks,
    /// ``UsageError/cliFailed(status:)`` with a `nil` status when it could not be started,
    /// ``UsageError/timedOut``, and ``UsageError/cancelled``.
    ///
    /// `UsageReadingContract` in `AntigravityUsageBarTestSupport` checks these clauses
    /// against the fake (`just test`) and the real adapter (`just test-local`); a new
    /// clause is stated here first, then added there.
    func readUsage() async throws(UsageError) -> UsageReport
}
