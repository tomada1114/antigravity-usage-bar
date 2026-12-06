import AntigravityUsageBarCore
import AntigravityUsageBarPlatform
import AntigravityUsageBarTestSupport
import Foundation
import Testing

/// `AgyCLIUsageReader` against real executables, which a CI runner does not have.
///
/// The signed-in test needs `agy` installed where `AgyCLI.candidatePaths(home:)` looks,
/// signed in, and online. The others run stand-in system tools, so they need neither.
@Suite("AgyCLIUsageReader against real executables", .requiresLocalMachine)
struct AgyCLIUsageReaderTests {
    static let timeout = Tuning.default.requestTimeout

    @Test
    func `the signed-in agy gives a snapshot with a Gemini weekly window`() async throws {
        let report = try await AgyCLIUsageReader(timeout: Self.timeout).readUsage()
        let snapshot = try report.snapshot()
        let weekly = try #require(snapshot.sevenDay, "the output has no gemini-weekly bucket")
        #expect((0 ... 100).contains(weekly.utilization))
        #expect(weekly.resetsAt != nil)
    }

    @Test
    func `no executable at any candidate is cliNotFound`() async {
        let reader = AgyCLIUsageReader(timeout: Self.timeout, candidates: ["/nonexistent/agy"])
        await #expect(throws: UsageError.cliNotFound) {
            try await reader.readUsage()
        }
    }

    @Test
    func `a non-zero exit is an answer, not a thrown error`() async throws {
        let reader = AgyCLIUsageReader(timeout: Self.timeout, candidates: ["/usr/bin/false"])
        let report = try await reader.readUsage()
        #expect(report.exitStatus != 0)
    }

    @Test
    func `a run past the timeout is stopped and is timedOut`() async {
        let reader = AgyCLIUsageReader(
            timeout: .seconds(1),
            candidates: ["/bin/sleep"],
            arguments: ["10"],
        )
        let start = ContinuousClock.now
        await #expect(throws: UsageError.timedOut) {
            try await reader.readUsage()
        }
        #expect(ContinuousClock.now - start < .seconds(5))
    }

    @Test
    func `keeps the UsageReading contract the fake is held to`() async {
        await UsageReadingContract.check(AgyCLIUsageReader(timeout: Self.timeout))
    }
}
