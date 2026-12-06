import Foundation

extension UsagePresentation {
    private static var cliNotFoundLine: LocalizedStringResource {
        LocalizedStringResource(
            "failure.cliNotFound",
            defaultValue: "The agy command isn’t installed",
            bundle: .module,
            comment: """
            Menu line when the Antigravity command-line tool, agy, is not found on this Mac. agy is a command \
            name; do not translate it.
            """,
        )
    }

    private static var notSignedInLine: LocalizedStringResource {
        LocalizedStringResource(
            "failure.notSignedIn",
            defaultValue: "Not signed in — run agy in Terminal to sign in",
            bundle: .module,
            comment: """
            Menu line when the Antigravity command-line tool, agy, has no signed-in account. agy is a command \
            name; do not translate it.
            """,
        )
    }

    private static var cliFailedLine: LocalizedStringResource {
        LocalizedStringResource(
            "failure.cliFailed",
            defaultValue: "Couldn’t get the usage from agy",
            bundle: .module,
            comment: """
            Menu line when the agy command failed, for example while offline. agy is a command name; do not \
            translate it.
            """,
        )
    }

    private static var timedOutLine: LocalizedStringResource {
        LocalizedStringResource(
            "failure.timedOut",
            defaultValue: "agy took too long to answer",
            bundle: .module,
            comment: """
            Menu line when the agy command did not finish in time and was stopped. agy is a command name; do not \
            translate it.
            """,
        )
    }

    private static var unexpectedOutputLine: LocalizedStringResource {
        LocalizedStringResource(
            "failure.unexpectedOutput",
            defaultValue: "Unexpected output from agy",
            bundle: .module,
            comment: """
            Menu line when the agy command printed something the app cannot read. agy is a command name; do not \
            translate it.
            """,
        )
    }

    /// The menu line for `error`, or `nil` for a cancellation, which is not a failure.
    static func line(for error: UsageError) -> LocalizedStringResource? {
        switch error {
        case .cancelled:
            nil

        case .cliNotFound:
            cliNotFoundLine

        case .notSignedIn:
            notSignedInLine

        case .cliFailed:
            cliFailedLine

        case .timedOut:
            timedOutLine

        case .unexpectedOutput:
            unexpectedOutputLine
        }
    }
}
