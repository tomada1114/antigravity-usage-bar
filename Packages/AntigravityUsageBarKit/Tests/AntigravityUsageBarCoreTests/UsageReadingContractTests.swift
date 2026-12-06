import AntigravityUsageBarCore
import AntigravityUsageBarTestSupport
import Foundation
import Testing

/// The fake half of the `UsageReading` contract suite.
@Suite("UsageReading contract, against the fake")
struct UsageReadingContractTests {
    static let keptAnswers: [[Result<UsageReport, UsageError>]] = [
        [.success(UsageReport(exitStatus: 0, output: Data()))],
        [.success(UsageReport(exitStatus: 1, output: Data()))],
        [.failure(.cliNotFound)],
        [.failure(.cliFailed(status: nil))],
        [.failure(.timedOut)],
        [.failure(.cancelled)],
        [],
    ]

    @Test(arguments: keptAnswers)
    func `the fake keeps the contract`(answers: [Result<UsageReport, UsageError>]) async {
        await UsageReadingContract.check(FakeUsageReader(answering: answers))
    }

    @Test
    func `the contract asks more than once`() async {
        let reader = FakeUsageReader(answering: [])
        await UsageReadingContract.check(reader)
        #expect(reader.callCount == 2)
    }

    @Test(arguments: [
        UsageError.notSignedIn,
        .cliFailed(status: 1),
        .unexpectedOutput,
    ])
    func `an error the read must leave to Core is reported`(error: UsageError) async {
        let reader = FakeUsageReader(answering: [.failure(error)])
        #expect(await UsageReadingContract.violations(of: reader).count == 2)
    }
}
