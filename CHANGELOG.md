# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Initial project scaffold from [macos-app-template](https://github.com/tomada1114/macos-app-template)
- A menu-bar agent that shows the share of the Google Antigravity Gemini weekly quota
  used as a rounded percentage inside a template-tinted rounded rectangle (`--` until
  the first refresh)
- A menu with the Gemini weekly and five-hour usage, the Claude and GPT models' weekly
  and five-hour usage, their local reset times, the time of the last update, a line
  naming why the last refresh failed, and Quit (⌘Q)
- Refresh at launch and every minute by running the Antigravity CLI's
  `agy usage --json`
- A "Show in Menu Bar" choice in the menu that switches the badge between the Gemini
  weekly and five-hour usage, starting on weekly at every launch
- An app icon: a white quota gauge around an upward arrow on a blue-violet rounded
  square

### Removed

- The template's example counter screen and frontmost-application example

[Unreleased]: https://github.com/tomada1114/antigravity-usage-bar/commits/main
