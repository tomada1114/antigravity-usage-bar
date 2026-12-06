/// Why the usage numbers could not be refreshed — the menu shows a different line for
/// each case, which is why this is an enum and not a message string.
///
/// Every port in the usage story throws exactly this type (`throws(UsageError)`), so the
/// view model's `switch` over it is exhaustive and a new case is a compile error at each
/// place that has to decide what it means. No case carries the command's output or
/// anything else `agy` printed.
public enum UsageError: Error, Equatable, Sendable {
    /// The refresh was cancelled before it finished. Not a failure: the caller keeps
    /// whatever it showed before, and nothing is logged.
    case cancelled
    /// `agy` could not be started (`status` is `nil`), or exited with a non-zero `status`
    /// for a reason other than sign-in — offline, or a server error. `status` is for logs
    /// only.
    case cliFailed(status: Int32?)
    /// No `agy` executable was found at any of ``AgyCLI/candidatePaths(home:)``.
    case cliNotFound
    /// `agy` ran but no account is signed in to it.
    case notSignedIn
    /// `agy` did not finish within ``Tuning/requestTimeout`` and was stopped.
    case timedOut
    /// `agy` exited successfully but printed something other than the JSON object this
    /// app expects.
    case unexpectedOutput
}
