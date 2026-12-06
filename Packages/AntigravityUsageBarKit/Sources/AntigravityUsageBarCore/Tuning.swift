/// Every number someone might want to tweak, in one place (`designing-core-logic`).
public struct Tuning: Sendable, Equatable {
    /// The shipped values, in seconds; the properties below say why each is what it is.
    private enum ShippedSeconds {
        static let refreshInterval = 60
        static let requestTimeout = 30
    }

    /// Every value as shipped.
    public static let `default` = Self(
        refreshInterval: .seconds(ShippedSeconds.refreshInterval),
        requestTimeout: .seconds(ShippedSeconds.requestTimeout),
    )

    /// How long the menu bar waits between refreshes. One minute keeps the number
    /// fresh enough for a weekly and a five-hour window; each refresh runs `agy usage`
    /// once, which takes about three seconds and one request of its own.
    public var refreshInterval: Duration

    /// How long one `agy usage` run may take before it is stopped and counts as timed
    /// out. Shorter than the refresh interval, so a hung run never overlaps the next one.
    public var requestTimeout: Duration

    public init(refreshInterval: Duration, requestTimeout: Duration) {
        self.refreshInterval = refreshInterval
        self.requestTimeout = requestTimeout
    }
}
