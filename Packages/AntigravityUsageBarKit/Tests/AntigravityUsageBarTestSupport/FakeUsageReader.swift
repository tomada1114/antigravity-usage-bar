import AntigravityUsageBarCore
import os

/// The one fake of ``AntigravityUsageBarCore/UsageReading``, shared by every test target.
///
/// Answers from the results a test hands it and counts the calls, so a test can see how
/// often the view model asked. `UsageReadingContract` holds it to the same promises as
/// the real adapter.
package final class FakeUsageReader: UsageReading {
    /// How many times ``readUsage()`` has been asked so far.
    package var callCount: Int {
        calls.withLock { $0 }
    }

    private let answers: [Result<UsageReport, UsageError>]
    private let calls = OSAllocatedUnfairLock(initialState: 0)

    /// Answers each call in order, repeating the last one once they run out; no answers
    /// at all means every call throws ``UsageError/cliNotFound``.
    package init(answering answers: [Result<UsageReport, UsageError>]) {
        self.answers = answers.isEmpty ? [.failure(.cliNotFound)] : answers
    }

    package func readUsage() throws(UsageError) -> UsageReport {
        let index = calls.withLock { count in
            defer { count += 1 }
            return min(count, answers.count - 1)
        }
        return try answers[index].get()
    }
}
