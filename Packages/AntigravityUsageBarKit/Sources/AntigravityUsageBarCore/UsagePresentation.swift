import Foundation

/// Every word and number the menu bar and its menu show for one ``UsageState``.
///
/// A value built from the state and a formatter, so a view renders it without deciding
/// anything and a preview builds any state without a port. Each line is a whole
/// sentence from Core's String Catalog (`localizing-the-app`), built afresh on every read.
public struct UsagePresentation: Sendable {
    /// What the badge and the menu show where a number is unknown.
    public static let unknownValue = "--"

    /// The menu's last item.
    public static var quitTitle: LocalizedStringResource {
        LocalizedStringResource(
            "menu.quit",
            defaultValue: "Quit AntigravityUsageBar",
            bundle: .module,
            comment: "Menu item that quits the app. AntigravityUsageBar is the app's name.",
        )
    }

    /// The heading above the badge window choice in the menu.
    public static var badgeWindowHeading: LocalizedStringResource {
        LocalizedStringResource(
            "menu.badgeWindow.heading",
            defaultValue: "Show in Menu Bar",
            bundle: .module,
            comment: "Menu heading above the choice of which usage window the menu bar shows.",
        )
    }

    /// The state rendered.
    public let state: UsageState
    /// The locale and time zone the numbers and times are written in.
    public let formatter: UsageFormatter
    /// The window whose percentage the badge shows.
    public let badgeWindow: BadgeWindow

    /// The menu bar text: ``badgeWindow``'s percentage as a bare number, with no `%`, so
    /// the badge stays as narrow as an icon; ``unknownValue`` without one.
    public var badgeText: String {
        badgePercent.map(String.init) ?? Self.unknownValue
    }

    /// What VoiceOver reads for the badge, which on its own is a number without context.
    public var badgeAccessibilityLabel: LocalizedStringResource {
        switch badgeWindow {
        case .weekly:
            weeklyBadgeAccessibilityLabel

        case .fiveHour:
            fiveHourBadgeAccessibilityLabel
        }
    }

    private var weeklyBadgeAccessibilityLabel: LocalizedStringResource {
        guard let percent = weeklyPercent else {
            return LocalizedStringResource(
                "badge.accessibility.unavailable",
                defaultValue: "Gemini weekly usage unavailable",
                bundle: .module,
                comment: "VoiceOver label for the menu bar item when the Gemini models' weekly usage is not known yet.",
            )
        }
        return LocalizedStringResource(
            "badge.accessibility",
            defaultValue: "Gemini weekly usage \(percent) percent",
            bundle: .module,
            comment: """
            VoiceOver label for the menu bar item. The argument is the Gemini models' weekly usage, a whole \
            percentage.
            """,
        )
    }

    private var fiveHourBadgeAccessibilityLabel: LocalizedStringResource {
        guard let percent = fiveHourPercent else {
            return LocalizedStringResource(
                "badge.accessibility.fiveHour.unavailable",
                defaultValue: "Gemini 5-hour usage unavailable",
                bundle: .module,
                comment: """
                VoiceOver label for the menu bar item when the Gemini models' five-hour usage is not known yet.
                """,
            )
        }
        return LocalizedStringResource(
            "badge.accessibility.fiveHour",
            defaultValue: "Gemini 5-hour usage \(percent) percent",
            bundle: .module,
            comment: """
            VoiceOver label for the menu bar item. The argument is the Gemini models' five-hour usage, a whole \
            percentage.
            """,
        )
    }

    /// The Gemini weekly window's line, such as `Gemini weekly: 76%`.
    public var weeklyUsage: LocalizedStringResource {
        guard let percent = weeklyPercent else {
            return LocalizedStringResource(
                "menu.weekly.unavailable",
                defaultValue: "Gemini weekly: --",
                bundle: .module,
                comment: "Menu line for the Gemini models' weekly usage limit when its value is not known yet.",
            )
        }
        let value = formatter.percent(percent)
        return LocalizedStringResource(
            "menu.weekly",
            defaultValue: "Gemini weekly: \(value)",
            bundle: .module,
            comment: """
            Menu line for the Gemini models' weekly usage limit. The argument is a formatted percentage, such as \
            76%.
            """,
        )
    }

    /// When the Gemini weekly window resets, such as `Resets Wed 21:00`; `nil` when unknown.
    public var weeklyReset: LocalizedStringResource? {
        state.snapshot?.sevenDay?.resetsAt.map { Self.resets(formatter.weekdayAndTime($0)) }
    }

    /// The Gemini five-hour window's line, such as `Gemini 5-hour: 19%`.
    public var fiveHourUsage: LocalizedStringResource {
        guard let percent = fiveHourPercent else {
            return LocalizedStringResource(
                "menu.fiveHour.unavailable",
                defaultValue: "Gemini 5-hour: --",
                bundle: .module,
                comment: "Menu line for the Gemini models' five-hour usage limit when its value is not known yet.",
            )
        }
        let value = formatter.percent(percent)
        return LocalizedStringResource(
            "menu.fiveHour",
            defaultValue: "Gemini 5-hour: \(value)",
            bundle: .module,
            comment: """
            Menu line for the Gemini models' five-hour usage limit. The argument is a formatted percentage, such as \
            19%.
            """,
        )
    }

    /// When the Gemini five-hour window resets, such as `Resets 22:00`; `nil` when unknown.
    public var fiveHourReset: LocalizedStringResource? {
        state.snapshot?.fiveHour?.resetsAt.map { Self.resets(formatter.time($0)) }
    }

    /// The Claude and GPT models' weekly line, such as `Claude & GPT weekly: 6%`; `nil`
    /// when `agy` reported no such window, so the menu shows no empty line for it.
    public var thirdPartyWeeklyUsage: LocalizedStringResource? {
        state.snapshot?.thirdPartyWeekly.map { window in
            let value = formatter.percent(window.percent)
            return LocalizedStringResource(
                "menu.thirdParty.weekly",
                defaultValue: "Claude & GPT weekly: \(value)",
                bundle: .module,
                comment: """
                Menu line for the Claude and GPT models' shared weekly usage limit. The argument is a formatted \
                percentage, such as 6%.
                """,
            )
        }
    }

    /// When the Claude and GPT weekly window resets; `nil` when unknown or not started.
    public var thirdPartyWeeklyReset: LocalizedStringResource? {
        state.snapshot?.thirdPartyWeekly?.resetsAt.map { Self.resets(formatter.weekdayAndTime($0)) }
    }

    /// The Claude and GPT models' five-hour line, such as `Claude & GPT 5-hour: 2%`; `nil`
    /// when `agy` reported no such window.
    public var thirdPartyFiveHourUsage: LocalizedStringResource? {
        state.snapshot?.thirdPartyFiveHour.map { window in
            let value = formatter.percent(window.percent)
            return LocalizedStringResource(
                "menu.thirdParty.fiveHour",
                defaultValue: "Claude & GPT 5-hour: \(value)",
                bundle: .module,
                comment: """
                Menu line for the Claude and GPT models' shared five-hour usage limit. The argument is a formatted \
                percentage, such as 2%.
                """,
            )
        }
    }

    /// When the Claude and GPT five-hour window resets; `nil` when unknown or not started.
    public var thirdPartyFiveHourReset: LocalizedStringResource? {
        state.snapshot?.thirdPartyFiveHour?.resetsAt.map { Self.resets(formatter.time($0)) }
    }

    /// Why the last refresh failed, or `nil` when it did not.
    public var failure: LocalizedStringResource? {
        state.failure.flatMap(Self.line(for:))
    }

    /// When the numbers shown arrived, such as `Updated 14:05`; `nil` before any did.
    public var updated: LocalizedStringResource? {
        guard let lastUpdated = state.lastUpdated else {
            return nil
        }
        let time = formatter.time(lastUpdated)
        return LocalizedStringResource(
            "menu.updated",
            defaultValue: "Updated \(time)",
            bundle: .module,
            comment: "Menu line saying when the usage was last read. The argument is a time of day.",
        )
    }

    private var weeklyPercent: Int? {
        state.snapshot?.sevenDay?.percent
    }

    private var fiveHourPercent: Int? {
        state.snapshot?.fiveHour?.percent
    }

    private var badgePercent: Int? {
        switch badgeWindow {
        case .weekly:
            weeklyPercent

        case .fiveHour:
            fiveHourPercent
        }
    }

    public init(state: UsageState, formatter: UsageFormatter, badgeWindow: BadgeWindow = .weekly) {
        self.state = state
        self.formatter = formatter
        self.badgeWindow = badgeWindow
    }

    /// The menu item that puts `window` in the menu bar.
    public static func title(for window: BadgeWindow) -> LocalizedStringResource {
        switch window {
        case .weekly:
            LocalizedStringResource(
                "menu.badgeWindow.weekly",
                defaultValue: "Gemini Weekly",
                bundle: .module,
                comment: "Menu item that makes the menu bar show the Gemini models' weekly usage limit.",
            )

        case .fiveHour:
            LocalizedStringResource(
                "menu.badgeWindow.fiveHour",
                defaultValue: "Gemini 5-hour",
                bundle: .module,
                comment: "Menu item that makes the menu bar show the Gemini models' five-hour usage limit.",
            )
        }
    }

    private static func resets(_ when: String) -> LocalizedStringResource {
        LocalizedStringResource(
            "menu.resets",
            defaultValue: "Resets \(when)",
            bundle: .module,
            comment: "Line saying when a usage limit resets. The argument is a time, or a weekday and a time.",
        )
    }
}
