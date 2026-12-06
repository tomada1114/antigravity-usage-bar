import AntigravityUsageBarCore
import AntigravityUsageBarTestSupport
import Foundation
import Testing

/// What a refresh does to the menu's state, and how the polling loop paces refreshes.
/// The wording that state renders as is `UsagePresentationTests`'.
@MainActor
@Suite("UsageMenuViewModel")
struct UsageMenuViewModelTests {
    struct Harness {
        let reader: FakeUsageReader
        let terminator = FakeApplicationTerminator()

        var ports: UsageMenuViewModel.Ports {
            UsageMenuViewModel.Ports(usageReader: reader, terminator: terminator)
        }
    }

    static let fixedNow = Date(timeIntervalSince1970: 1_790_769_600)
    static let weeklyRemaining = 0.24
    static let fiveHourRemaining = 0.81
    static let output = Data("""
    {"status":"SUCCESS","command":{"data":{"groups":[{"buckets":[\
    {"id":"gemini-weekly","remaining_fraction":\(weeklyRemaining)},\
    {"id":"gemini-5h","remaining_fraction":\(fiveHourRemaining)}]}]}}}
    """.utf8)
    static let report = UsageReport(exitStatus: 0, output: output)
    static let snapshot = UsageSnapshot(
        fiveHour: UsageWindow(utilization: (1 - fiveHourRemaining) * 100, resetsAt: nil),
        sevenDay: UsageWindow(utilization: (1 - weeklyRemaining) * 100, resetsAt: nil),
    )

    static func harness(_ answers: [Result<UsageReport, UsageError>]) -> Harness {
        Harness(reader: FakeUsageReader(answering: answers))
    }

    static func harness() -> Harness {
        harness([.success(report)])
    }

    static func model(_ harness: Harness) -> UsageMenuViewModel {
        model(harness, clock: ContinuousClock(), tuning: .default)
    }

    static func model(_ harness: Harness, clock: any Clock<Duration>) -> UsageMenuViewModel {
        model(harness, clock: clock, tuning: .default)
    }

    static func model(_ harness: Harness, tuning: Tuning) -> UsageMenuViewModel {
        model(harness, clock: ContinuousClock(), tuning: tuning)
    }

    static func model(
        _ harness: Harness,
        clock: any Clock<Duration>,
        tuning: Tuning,
    ) -> UsageMenuViewModel {
        let fixed = fixedNow
        return UsageMenuViewModel(
            ports: harness.ports,
            clock: clock,
            now: { fixed },
            tuning: tuning,
        )
    }

    // MARK: - Refresh

    @Test
    func `construction asks no port`() {
        let harness = Self.harness()
        let model = Self.model(harness)
        #expect(model.state == UsageState())
        #expect(harness.reader.callCount == 0)
        #expect(harness.terminator.terminateCount == 0)
    }

    @Test
    func `a successful refresh publishes the snapshot and when it arrived`() async {
        let harness = Self.harness()
        let model = Self.model(harness)
        await model.refresh()
        #expect(model.state == UsageState(
            snapshot: Self.snapshot,
            failure: nil,
            lastUpdated: Self.fixedNow,
        ))
        #expect(model.state.snapshot?.sevenDay?.percent == 76)
        #expect(harness.reader.callCount == 1)
    }

    @Test(arguments: [UsageError.cliNotFound, .timedOut, .notSignedIn, .cliFailed(status: nil)])
    func `a reader error is published`(error: UsageError) async {
        let model = Self.model(Self.harness([.failure(error)]))
        await model.refresh()
        #expect(model.state == UsageState(snapshot: nil, failure: error, lastUpdated: nil))
    }

    @Test(arguments: [
        (
            UsageReport(exitStatus: 1, output: Data(), errorOutput: Data("Please sign in".utf8)),
            UsageError.notSignedIn,
        ),
        (
            UsageReport(exitStatus: 1, output: Data(), errorOutput: Data("network".utf8)),
            .cliFailed(status: 1),
        ),
        (UsageReport(exitStatus: 0, output: Data("oops".utf8)), .unexpectedOutput),
    ])
    func `a report that is not usage is published as its failure`(
        report: UsageReport,
        expected: UsageError,
    ) async {
        let model = Self.model(Self.harness([.success(report)]))
        await model.refresh()
        #expect(model.state.failure == expected)
        #expect(model.state.snapshot == nil)
        #expect(model.state.lastUpdated == nil)
    }

    @Test
    func `a failure after a success keeps the last good numbers and their time`() async {
        let model = Self.model(Self.harness([.success(Self.report), .failure(.timedOut)]))
        await model.refresh()
        await model.refresh()
        #expect(model.state == UsageState(
            snapshot: Self.snapshot,
            failure: .timedOut,
            lastUpdated: Self.fixedNow,
        ))
    }

    @Test
    func `a success after a failure clears the failure`() async {
        let model = Self.model(Self.harness([.failure(.timedOut), .success(Self.report)]))
        await model.refresh()
        #expect(model.state.failure == .timedOut)
        await model.refresh()
        #expect(model.state == UsageState(
            snapshot: Self.snapshot,
            failure: nil,
            lastUpdated: Self.fixedNow,
        ))
    }

    @Test
    func `a cancelled refresh changes nothing`() async {
        let harness = Self.harness([.success(Self.report), .failure(.cancelled)])
        let model = Self.model(harness)
        await model.refresh()
        let before = model.state
        await model.refresh()
        #expect(model.state == before)
        #expect(harness.reader.callCount == 2)
    }

    @Test
    func `a cancelled first refresh leaves the empty state`() async {
        let model = Self.model(Self.harness([.failure(.cancelled)]))
        await model.refresh()
        #expect(model.state == UsageState())
    }

    // MARK: - Polling

    @Test
    func `run refreshes, then sleeps the refresh interval, until the sleep is cancelled`() async {
        let harness = Self.harness()
        let clock = StepClock(sleepsBeforeStopping: 2)
        let model = Self.model(harness, clock: clock)
        await model.run()
        #expect(harness.reader.callCount == 3)
        #expect(clock.sleeps == [.seconds(60), .seconds(60), .seconds(60)])
    }

    @Test
    func `run paces itself by the tuning it was given`() async {
        let clock = StepClock(sleepsBeforeStopping: 0)
        let tuning = Tuning(refreshInterval: .seconds(5), requestTimeout: .seconds(1))
        let model = Self.model(Self.harness(), clock: clock, tuning: tuning)
        await model.run()
        #expect(clock.sleeps == [.seconds(5)])
    }

    @Test
    func `run keeps polling after a failed refresh`() async {
        let harness = Self.harness([.failure(.notSignedIn)])
        let model = Self.model(harness, clock: StepClock(sleepsBeforeStopping: 1))
        await model.run()
        #expect(harness.reader.callCount == 2)
    }

    @Test
    func `starting to poll twice runs one loop`() async {
        let harness = Self.harness()
        let model = Self.model(harness, clock: StepClock(sleepsBeforeStopping: 1))
        let first = model.startPolling()
        let second = model.startPolling()
        #expect(first == second)
        await first.value
        #expect(harness.reader.callCount == 2)
    }

    @Test
    func `stopping ends the loop, and polling can start again afterwards`() async {
        let tuning = Tuning(refreshInterval: .seconds(100_000), requestTimeout: .seconds(1))
        let model = Self.model(Self.harness(), tuning: tuning)
        let first = model.startPolling()
        model.stopPolling()
        await first.value
        #expect(first.isCancelled)
        let second = model.startPolling()
        #expect(second != first)
        model.stopPolling()
        await second.value
    }

    @Test
    func `stopping when nothing polls does nothing`() {
        let model = Self.model(Self.harness())
        model.stopPolling()
        #expect(model.state == UsageState())
    }

    // MARK: - Quit

    @Test
    func `quit asks the terminator once`() {
        let harness = Self.harness()
        Self.model(harness).quit()
        #expect(harness.terminator.terminateCount == 1)
    }

    @Test
    func `the presentation renders the current state`() async {
        let model = Self.model(Self.harness())
        #expect(model.presentation.badgeText == "--")
        await model.refresh()
        #expect(model.presentation.badgeText == "76")
    }

    // MARK: - Badge window

    @Test
    func `the badge shows the weekly window until another is chosen`() async {
        let model = Self.model(Self.harness())
        #expect(model.badgeWindow == .weekly)
        await model.refresh()
        model.showInMenuBar(.fiveHour)
        #expect(model.badgeWindow == .fiveHour)
        #expect(model.presentation.badgeText == "19")
        model.showInMenuBar(.weekly)
        #expect(model.presentation.badgeText == "76")
    }
}
