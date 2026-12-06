/// The Antigravity CLI command this app runs, and where it looks for it.
///
/// A menu-bar app launched from Finder or `open` inherits no shell `PATH`, so a bare
/// `agy` would not be found there; the app tries these absolute paths in order instead.
public enum AgyCLI {
    /// The arguments that make `agy` print the account's quota as one JSON object.
    public static let arguments = ["usage", "--json"]

    /// Where `agy` may be installed, most likely first: the installer's
    /// `~/.local/bin`, then the Homebrew prefixes for Apple silicon and Intel.
    public static func candidatePaths(home: String) -> [String] {
        [
            home + "/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
        ]
    }
}
