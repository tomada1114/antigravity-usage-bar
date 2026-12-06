import Foundation

/// One quota bucket; each field is read on its own so one bad field spoils only itself.
private struct BucketPayload: Decodable {
    private enum CodingKeys: String, CodingKey {
        case id
        case remainingFraction = "remaining_fraction"
        case resetTime = "reset_time"
    }

    let id: String?
    let remainingFraction: Double?
    let resetTime: String?

    /// `nil` without a remaining fraction: a bucket with no number has nothing to show.
    var window: UsageWindow? {
        guard let remainingFraction else {
            return nil
        }
        return UsageWindow(
            utilization: (1 - remainingFraction) * UsageReport.percentPerWhole,
            resetsAt: resetTime.flatMap(UsageTimestamp.date(from:)).flatMap(UsageReport.resetDate),
        )
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try? container.decodeIfPresent(String.self, forKey: .id)
        remainingFraction = try? container.decodeIfPresent(Double.self, forKey: .remainingFraction)
        resetTime = try? container.decodeIfPresent(String.self, forKey: .resetTime)
    }
}

/// One model group, read only for its buckets.
private struct GroupPayload: Decodable {
    private enum CodingKeys: String, CodingKey {
        case buckets
    }

    let buckets: [BucketPayload]

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lossy = try? container.decodeIfPresent([Lossy<BucketPayload>].self, forKey: .buckets)
        buckets = (lossy ?? []).compactMap(\.value)
    }
}

/// `command.data`: the groups.
private struct DataPayload: Decodable {
    private enum CodingKeys: String, CodingKey {
        case groups
    }

    let groups: [GroupPayload]

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lossy = try? container.decodeIfPresent([Lossy<GroupPayload>].self, forKey: .groups)
        groups = (lossy ?? []).compactMap(\.value)
    }
}

/// `command`: the subcommand's structured result.
private struct CommandPayload: Decodable {
    private enum CodingKeys: String, CodingKey {
        case data
    }

    let data: DataPayload?

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        data = try? container.decodeIfPresent(DataPayload.self, forKey: .data)
    }
}

/// The keys of the printed JSON object this app reads.
private struct Payload: Decodable {
    private enum CodingKeys: String, CodingKey {
        case status
        case command
    }

    let status: String?
    let command: CommandPayload?

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = try? container.decodeIfPresent(String.self, forKey: .status)
        command = try? container.decodeIfPresent(CommandPayload.self, forKey: .command)
    }
}

/// Decodes to `nil` instead of throwing, so one malformed array element does not fail
/// the whole array.
private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) {
        value = try? Value(from: decoder)
    }
}

/// What one run of `agy usage --json` came to, as the reading adapter hands it over.
///
/// The adapter only translates the finished process into this value; what an exit status
/// or the output *means* is decided in ``snapshot()``, where a test can reach every branch.
public struct UsageReport: Equatable, Sendable {
    /// The bucket ids this app shows, as `agy` 1.5 names them.
    enum BucketID {
        static let geminiWeekly = "gemini-weekly"
        static let geminiFiveHour = "gemini-5h"
        static let thirdPartyWeekly = "3p-weekly"
        static let thirdPartyFiveHour = "3p-5h"
    }

    /// The value of the top-level `status` key on a successful read.
    static let successStatus = "SUCCESS"
    /// What `agy` writes to standard error, in part, when no account is signed in
    /// (observed with `agy` 1.5.25: "Please sign in to view account usage.").
    static let signInHint = "sign in"
    static let percentPerWhole: Double = 100

    /// The command's exit status.
    public let exitStatus: Int32
    /// Its standard output, unparsed.
    public let output: Data
    /// Its standard error, unparsed. Read only for ``signInHint``; never logged.
    public let errorOutput: Data

    public init(exitStatus: Int32, output: Data, errorOutput: Data = Data()) {
        self.exitStatus = exitStatus
        self.output = output
        self.errorOutput = errorOutput
    }

    /// A bucket's reset time, or `nil` for the Unix epoch, which `agy` sends for a bucket
    /// nothing has been charged to yet: such a bucket has no reset to show.
    static func resetDate(_ date: Date) -> Date? {
        date.timeIntervalSince1970 > 0 ? date : nil
    }

    /// The usage this run reports.
    ///
    /// Decoding is lenient on purpose: the JSON is undocumented and carries many keys this
    /// app ignores, so a missing, `null`, or wrongly typed bucket or field makes only that
    /// part absent. Usage is shown as the share *used*, `1 − remaining_fraction`.
    ///
    /// - Throws: ``UsageError/notSignedIn`` for a failed run whose standard error asks to
    ///   sign in, ``UsageError/cliFailed(status:)`` for any other non-zero exit, and
    ///   ``UsageError/unexpectedOutput`` for output that is not a JSON object with a
    ///   `SUCCESS` status.
    public func snapshot() throws(UsageError) -> UsageSnapshot {
        guard exitStatus == 0 else {
            let message = String(bytes: errorOutput, encoding: .utf8) ?? ""
            if message.range(of: Self.signInHint, options: .caseInsensitive) != nil {
                throw .notSignedIn
            }
            throw .cliFailed(status: exitStatus)
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: output),
              payload.status == Self.successStatus
        else {
            throw .unexpectedOutput
        }
        let buckets = (payload.command?.data?.groups ?? []).flatMap(\.buckets)
        func window(_ id: String) -> UsageWindow? {
            buckets.first { $0.id == id }?.window
        }
        return UsageSnapshot(
            fiveHour: window(BucketID.geminiFiveHour),
            sevenDay: window(BucketID.geminiWeekly),
            thirdPartyFiveHour: window(BucketID.thirdPartyFiveHour),
            thirdPartyWeekly: window(BucketID.thirdPartyWeekly),
        )
    }
}
