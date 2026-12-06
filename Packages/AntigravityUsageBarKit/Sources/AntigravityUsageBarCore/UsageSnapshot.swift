import Foundation

/// One quota window as `agy usage` reports it, turned into the share used.
public struct UsageWindow: Equatable, Sendable {
    /// The largest percent the menu bar shows: three digits is what the badge is sized
    /// for, and a value past it is already "over the limit" to a reader.
    public static let maximumPercent = 999

    /// How much of the window is used, in percent (0–100 in practice; not clamped here).
    public let utilization: Double
    /// When the window resets, or `nil` when `agy` did not say, said something
    /// unreadable, or sent the epoch for a window nothing has been charged to.
    public let resetsAt: Date?

    /// The whole percent a reader sees: rounded half away from zero, and kept within
    /// `0 ... maximumPercent` so a negative, huge, or non-finite value can neither show
    /// a minus sign nor trap in the `Int` conversion.
    public var percent: Int {
        let bounded = min(max(utilization.rounded(), 0), Double(Self.maximumPercent))
        return bounded.isNaN ? 0 : Int(bounded)
    }

    public init(utilization: Double, resetsAt: Date?) {
        self.utilization = utilization
        self.resetsAt = resetsAt
    }
}

/// The windows this app shows, from one successful read.
///
/// `agy` groups models that share a quota: the Gemini models, and the Claude and GPT
/// models. Each group has a weekly and a five-hour window.
public struct UsageSnapshot: Equatable, Sendable {
    /// The Gemini models' five-hour window (`gemini-5h`).
    public let fiveHour: UsageWindow?
    /// The Gemini models' weekly window (`gemini-weekly`) — the menu bar's number by
    /// default.
    public let sevenDay: UsageWindow?
    /// The Claude and GPT models' five-hour window (`3p-5h`).
    public let thirdPartyFiveHour: UsageWindow?
    /// The Claude and GPT models' weekly window (`3p-weekly`).
    public let thirdPartyWeekly: UsageWindow?

    public init(
        fiveHour: UsageWindow?,
        sevenDay: UsageWindow?,
        thirdPartyFiveHour: UsageWindow? = nil,
        thirdPartyWeekly: UsageWindow? = nil,
    ) {
        self.fiveHour = fiveHour
        self.sevenDay = sevenDay
        self.thirdPartyFiveHour = thirdPartyFiveHour
        self.thirdPartyWeekly = thirdPartyWeekly
    }
}
