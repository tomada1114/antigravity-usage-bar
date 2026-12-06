import AntigravityUsageBarCore
import Foundation
import Testing

/// What one run of `agy usage --json` means: a snapshot, or which failure.
@Suite("UsageReport")
struct UsageReportTests {
    /// Real output of `agy` 1.5.25 (2026-12-05), with the long descriptions trimmed; the
    /// keys the app ignores are kept to prove it does.
    static let sample = """
    {"conversation_id":"","status":"SUCCESS",
    "response":"Gemini Models\\tWeekly Limit Remaining\\t95%\\t2026-12-12T23:53:21Z\\n",
    "duration_seconds":0,"num_turns":0,"usage":{"input_tokens":0,"total_tokens":0},
    "command":{"name":"usage","data":{"description":"Within each group, models share a limit.",
    "groups":[{"name":"Gemini Models","description":"Models within this group: Gemini 4 Neon",
    "buckets":[{"id":"gemini-weekly","name":"Weekly Limit Remaining","window":"weekly",
    "remaining_fraction":0.9482642412185669,"reset_time":"2026-12-12T23:53:21Z"},
    {"id":"gemini-5h","name":"Five Hour Limit Remaining","window":"5h",
    "remaining_fraction":0.8130571246147156,"reset_time":"2026-12-06T04:53:21Z"}]},
    {"name":"Claude and GPT models","description":"Models within this group: Claude Opus 5.5",
    "buckets":[{"id":"3p-weekly","name":"Weekly Limit Remaining","window":"weekly",
    "remaining_fraction":1,"reset_time":"1970-01-01T00:00:00Z"},
    {"id":"3p-5h","name":"Five Hour Limit Remaining","window":"5h",
    "remaining_fraction":1,"reset_time":"1970-01-01T00:00:00Z"}]}]}}}
    """

    static func ok(_ json: String) -> UsageReport {
        UsageReport(exitStatus: 0, output: Data(json.utf8))
    }

    static func buckets(_ entries: String) -> UsageReport {
        ok(#"{"status":"SUCCESS","command":{"data":{"groups":[{"buckets":[\#(entries)]}]}}}"#)
    }

    @Test
    func `decodes all four windows from real output, as the share used`() throws {
        let snapshot = try Self.ok(Self.sample).snapshot()
        let weekly = try #require(snapshot.sevenDay)
        let fiveHour = try #require(snapshot.fiveHour)
        #expect(abs(weekly.utilization - 5.17357587814331) < 1e-9)
        #expect(abs(fiveHour.utilization - 18.69428753852844) < 1e-9)
        #expect(weekly.percent == 5)
        #expect(fiveHour.percent == 19)
        // 2026-12-12T23:53:21Z and 2026-12-06T04:53:21Z, from `date -j -u … +%s`.
        #expect(weekly.resetsAt?.timeIntervalSince1970 == 1_797_119_601)
        #expect(fiveHour.resetsAt?.timeIntervalSince1970 == 1_796_532_801)
        #expect(snapshot.thirdPartyWeekly?.percent == 0)
        #expect(snapshot.thirdPartyFiveHour?.percent == 0)
    }

    @Test
    func `the epoch reset time of an unused window is no reset at all`() throws {
        let snapshot = try Self.ok(Self.sample).snapshot()
        #expect(snapshot.thirdPartyWeekly?.resetsAt == nil)
        #expect(snapshot.thirdPartyFiveHour?.resetsAt == nil)
    }

    @Test
    func `a bucket without a remaining fraction is absent`() throws {
        let report = Self.buckets(#"{"id":"gemini-weekly","reset_time":"2026-12-12T23:53:21Z"}"#)
        #expect(try report.snapshot().sevenDay == nil)
    }

    @Test
    func `an unreadable reset time keeps the number and drops the reset`() throws {
        let report = Self
            .buckets(#"{"id":"gemini-5h","remaining_fraction":0.5,"reset_time":"soon"}"#)
        #expect(try report.snapshot().fiveHour == UsageWindow(utilization: 50, resetsAt: nil))
    }

    @Test
    func `a malformed bucket spoils only itself`() throws {
        let report = Self.buckets("""
        "not a bucket", {"id":42}, {"id":"gemini-weekly","remaining_fraction":"lots"},
        {"id":"gemini-5h","remaining_fraction":0.25}
        """)
        let snapshot = try report.snapshot()
        #expect(snapshot.sevenDay == nil)
        #expect(snapshot.fiveHour == UsageWindow(utilization: 75, resetsAt: nil))
    }

    @Test
    func `unknown bucket ids are ignored`() throws {
        let report = Self.buckets(#"{"id":"gemini-monthly","remaining_fraction":0.1}"#)
        #expect(try report.snapshot() == UsageSnapshot(fiveHour: nil, sevenDay: nil))
    }

    @Test(arguments: [
        #"{"status":"SUCCESS"}"#,
        #"{"status":"SUCCESS","command":null}"#,
        #"{"status":"SUCCESS","command":{"data":{"groups":"none"}}}"#,
    ])
    func `success without groups is an empty snapshot`(json: String) throws {
        #expect(try Self.ok(json).snapshot() == UsageSnapshot(fiveHour: nil, sevenDay: nil))
    }

    @Test(arguments: [
        "",
        "oops",
        "[]",
        #"{"status":"ERROR","command":{"data":{"groups":[]}}}"#,
        #"{"command":{"data":{"groups":[]}}}"#,
    ])
    func `output that is not a successful JSON object is unexpected`(output: String) {
        #expect(throws: UsageError.unexpectedOutput) {
            try Self.ok(output).snapshot()
        }
    }

    @Test
    func `a failed run that asks to sign in is notSignedIn`() {
        let report = UsageReport(
            exitStatus: 1,
            output: Data(),
            errorOutput: Data("Error: Please sign in to view account usage.\n".utf8),
        )
        #expect(throws: UsageError.notSignedIn) {
            try report.snapshot()
        }
    }

    @Test(arguments: [Int32(1), 2, 127])
    func `any other failed run is cliFailed with its status`(status: Int32) {
        let report = UsageReport(
            exitStatus: status,
            output: Data(Self.sample.utf8),
            errorOutput: Data("Error: retrieving quota summary: connection refused".utf8),
        )
        #expect(throws: UsageError.cliFailed(status: status)) {
            try report.snapshot()
        }
    }
}
