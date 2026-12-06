# ADR-0004: Usage from the Antigravity CLI's `agy usage --json`

- **Status:** Proposed
- **Date:** 2026-12-05
- **Deciders:** the owner
- **Supersedes:** [ADR-0003](0003-usage-data-source.md)

## Context

This app started as a copy of a Claude Code usage bar, whose data source (ADR-0003) was
Claude Code's keychain token and Anthropic's OAuth usage endpoint. This app shows the
quota of Google Antigravity instead. Google publishes no API for a subscriber's own
quota, but the Antigravity CLI, `agy`, prints it: `agy usage --json` (observed with
`agy` 1.5.25 on 2026-12-05) writes one JSON object whose `command.data.groups` list the
model groups that share a quota — "Gemini Models" and "Claude and GPT models" — each with
a weekly and a five-hour bucket (`id` `gemini-weekly`, `gemini-5h`, `3p-weekly`, `3p-5h`)
carrying `remaining_fraction` (0–1) and `reset_time` (RFC 3339, `Z`).

## Decision drivers

- No sign-in or setup of the app's own: reuse what `agy` already holds.
- Read nothing secret: the app should never see a token.
- Keep the adapter translation-only, with every decision testable in Core.
- Distribution is to the owner's own Mac; the Mac App Store is a non-goal.

## Considered options

1. **Run `agy usage --json` as a child process** and parse its JSON.
2. **Call the server `agy` calls directly** (`daily-cloudcode-pa.googleapis.com`, seen in
   an offline error message), with `agy`'s stored credentials.
3. **Parse `agy usage`'s plain-text table** instead of the JSON.

## Decision

Option 1.

- **Port.** One Core port replaces ADR-0003's two: `UsageReading.readUsage()` returns a
  `UsageReport` — the exit status, standard output, and standard error, untouched. Its
  fake is `FakeUsageReader`, its contract `UsageReadingContract`.
- **Adapter.** `AgyCLIUsageReader` runs the first executable of
  `AgyCLI.candidatePaths(home:)` — `~/.local/bin/agy`, `/opt/homebrew/bin/agy`,
  `/usr/local/bin/agy` — with `usage --json`, standard input from `/dev/null`. A menu-bar
  app opened from Finder inherits no shell `PATH`, so the lookup uses absolute paths. A
  run past `Tuning.requestTimeout` (30 s; a run takes about 3 s) or a cancelled refresh
  terminates the child.
- **Meaning, in Core.** `UsageReport.snapshot()` decides: exit 0 with `status`
  `SUCCESS` decodes the four buckets by `id`; a non-zero exit whose standard error asks
  to sign in is `notSignedIn`; any other non-zero exit is `cliFailed`; anything else
  unreadable is `unexpectedOutput`. The menu shows the share **used**,
  `(1 − remaining_fraction) × 100`, the same direction as the original app. A
  `reset_time` at the Unix epoch, which `agy` sends for a bucket nothing has been charged
  to yet, means no reset to show.
- **Polling** stays at one run a minute.

Option 2 lost because it needs `agy`'s credentials, which the app would then hold, and
an undocumented server API on top of an undocumented CLI output. Option 3 lost because
the JSON carries the same numbers with stable bucket ids, while the table is meant for
people.

## Consequences

**Positive**

- The app never reads a credential: `agy` does its own sign-in and its own request.
- Every decision, including the sign-in and epoch cases, is a Core unit test.

**Negative**

- The app depends on `agy` being installed at a known path and on the JSON layout of an
  undocumented subcommand; a changed layout shows "Unexpected output from agy" or drops
  a line, not wrong numbers.
- Each refresh starts a 250 MB executable for about three seconds.
- The App Sandbox stays off ([ADR-0002](0002-sandbox-posture.md)), now because a
  sandboxed app cannot run an executable from the user's home folder rather than to read
  a keychain item.

## Open questions

- Unverified: how `agy` reports an expired sign-in as opposed to no sign-in; only the
  latter was observed ("Please sign in to view account usage.", exit 1).
- Unverified: whether one `agy usage` run a minute counts against any rate limit.

## Facts

- Observed 2026-12-05 with `agy` 1.5.25 at `~/.local/bin/agy`: `agy usage --json` exits 0
  and prints the object described in Context; with `HOME` pointed at an empty folder it
  exits 1, prints nothing on standard output, and writes "Error: Please sign in to view
  account usage. Launch the CLI without arguments to sign in." to standard error; with a
  dead HTTPS proxy it exits 1 with "Error: retrieving quota summary: …" on standard error.
  It runs with only `HOME` set in its environment.
