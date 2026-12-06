//
//  DebugClock.swift
//  intermezzo
//
//  A pretend date for testing on a real phone. The debug menu (About, tap Version
//  seven times) moves "today" by whole days, and the app, widget and collection all
//  follow it through `Day.today()`. Only Debug builds (installed from Xcode) may set
//  it: the app writes `allowedKey` at every launch, and any other build writes false
//  and clears the rest, so a pretend date can never reach a real install.
//  Notifications keep the real date, since they are scheduled on the real clock.
//

import Foundation

public nonisolated enum DebugClock {
    public static let allowedKey = "debug.allowed"
    public static let offsetKey = "debug.dayOffset"

    private static var defaults: UserDefaults { WidgetState.defaults }

    /// True when this build may use the debug menu (set by the app at launch).
    public static var isAllowed: Bool { defaults.bool(forKey: allowedKey) }

    /// Days added to the real date. 0 unless the build allows debugging.
    public static var offset: Int {
        guard isAllowed else { return 0 }
        return defaults.integer(forKey: offsetKey)
    }

    public static func setOffset(_ days: Int) {
        guard isAllowed else { return }
        defaults.set(days, forKey: offsetKey)
    }
}

public extension Day {
    /// The person's day, moved by the debug offset in builds that allow it.
    /// Use this instead of `Day(.now)` everywhere a "today" decides what shows.
    nonisolated static func today(_ now: Date = .now) -> Day {
        Day(now).adding(days: DebugClock.offset)
    }
}
