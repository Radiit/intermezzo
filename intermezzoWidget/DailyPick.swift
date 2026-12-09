//
//  DailyPick.swift
//  intermezzo
//
//  Which fact is "today's fact", shared by the app, the widget and notifications.
//  Lives in intermezzoWidget/ so both targets compile it. Pure functions: no
//  Calendar.current, no clock, so every rule here is unit-testable.
//

import Foundation

/// A calendar day with no time zone: "2026-12-01".
///
/// Facts are released under a day label, not an instant. Everyone gets the
/// 1 December fact at their own local midnight on 1 December, in every time zone.
public nonisolated struct Day: Comparable, Hashable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The user's local day for `date`.
    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    /// Reads the date part of an ISO 8601 string:
    /// "2026-12-01T07:00:00+08:00" -> 2026-12-01. nil when it does not start with YYYY-MM-DD.
    public init?(isoPrefix text: String) {
        let parts = text.prefix(10).split(separator: "-", omittingEmptySubsequences: false)
        guard text.prefix(10).count == 10, parts.count == 3,
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              (1...12).contains(m), (1...31).contains(d) else { return nil }
        self.init(year: y, month: m, day: d)
    }

    public static func < (a: Day, b: Day) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    /// Sorts before every real day.
    public static let distantPast = Day(year: 1, month: 1, day: 1)

    /// Whole days from `other` to this day (negative when this day is earlier).
    /// Proleptic Gregorian arithmetic, independent of any time zone.
    public func days(since other: Day) -> Int {
        Day.daysFromCivil(year, month, day) - Day.daysFromCivil(other.year, other.month, other.day)
    }

    public func adding(days n: Int) -> Day {
        let (y, m, d) = Day.civilFromDays(Day.daysFromCivil(year, month, day) + n)
        return Day(year: y, month: m, day: d)
    }

    /// "2026-12-01"
    public var iso: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// Noon on this day in `calendar`, for formatting and for building notification triggers.
    public func date(in calendar: Calendar = .current) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    // Howard Hinnant's civil-calendar algorithms (public domain).
    private static func daysFromCivil(_ y0: Int, _ m: Int, _ d: Int) -> Int {
        let y = m <= 2 ? y0 - 1 : y0
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    private static func civilFromDays(_ z0: Int) -> (Int, Int, Int) {
        let z = z0 + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
    }
}

public nonisolated enum DailyPick {
    /// Fixed start of the fallback cycle. Never change it after release: doing so
    /// reshuffles which fact is shown on every day for every user.
    public static let anchor = Day(year: 2026, month: 1, day: 1)

    /// Earliest release label of a fact. nil = no `deliveredAt`: released at once,
    /// but never "the fact of" a particular day.
    public static func releaseDay(_ fact: Fact) -> Day? {
        fact.deliveredAt.compactMap(Day.init(isoPrefix:)).min()
    }

    /// Facts released on or before `today` (undated facts always count), in file order.
    public static func released(_ facts: [Fact], today: Day) -> [Fact] {
        facts.filter { (releaseDay($0) ?? .distantPast) <= today }
    }

    /// The fact for `day`:
    /// 1. the released fact labelled with `day` (lowest id if several), else
    /// 2. a stable cycle over the released pool, sorted by (release day, id) and
    ///    indexed by days since `anchor`, so it neither resets on 1 January nor
    ///    changes when tomorrow's fact is added, else
    /// 3. nil when nothing is released.
    ///
    /// Pass every fact in the file (including future ones) to plan ahead, for
    /// example for notifications: facts labelled after `day` are ignored.
    public static func fact(for day: Day, in facts: [Fact]) -> Fact? {
        let pool = released(facts, today: day)
        guard !pool.isEmpty else { return nil }
        return labelled(for: day, in: pool) ?? cycled(for: day, in: pool)
    }

    /// The fact for `day`, kept for the whole day once chosen.
    ///
    /// Same rules as `fact(for:in:)`, except the fallback cycle: its index depends on
    /// the size of the pool, so facts that arrive during the day (the backfill adds
    /// undated facts that are visible at once) would otherwise swap today's fact,
    /// and an answer given earlier would stop counting. The first fallback pick for
    /// a day is stored in `pins` and reused while that fact still exists.
    ///
    /// ```
    ///   labelled with `day`? ──yes──> that fact (never pinned: already stable)
    ///          │ no
    ///   pinned for `day` and still released? ──yes──> the pinned fact
    ///          │ no
    ///   cycle over the pool ──> pin it ──> that fact
    /// ```
    public static func fact(for day: Day, in facts: [Fact], pins: inout DayPins) -> Fact? {
        let pool = released(facts, today: day)
        guard !pool.isEmpty else { return nil }
        if let labelled = labelled(for: day, in: pool) { return labelled }
        if let id = pins.id(for: day), let pinned = pool.first(where: { $0.id == id }) {
            return pinned
        }
        let pick = cycled(for: day, in: pool)
        pins.pin(pick.id, for: day)
        return pick
    }

    /// The fact for `day`, using and updating the pins shared through the App Group,
    /// so the app, every widget and the notifications agree for the whole day.
    public static func pinnedFact(for day: Day, in facts: [Fact], today: Day = Day.today()) -> Fact? {
        #if DEBUG
        // Screenshots: `-debugTodayFact <id>` makes that fact today's everywhere in the app,
        // so answering it and collecting it work as on a real day. Ignored by the widget.
        if day == today, let id = UserDefaults.standard.string(forKey: "debugTodayFact"),
           let fact = facts.first(where: { $0.id == id }) { return fact }
        #endif
        var pins = DayPins.stored
        let before = pins
        let result = fact(for: day, in: facts, pins: &pins)
        pins.prune(today: today)
        if pins != before { pins.store() }
        return result
    }

    /// The released fact labelled with `day` (lowest id if several).
    private static func labelled(for day: Day, in pool: [Fact]) -> Fact? {
        pool.filter { releaseDay($0) == day }.min(by: { $0.id < $1.id })
    }

    /// Stable cycle over a non-empty pool, sorted by (release day, id).
    private static func cycled(for day: Day, in pool: [Fact]) -> Fact {
        let ordered = pool.sorted {
            let a = releaseDay($0) ?? .distantPast
            let b = releaseDay($1) ?? .distantPast
            return a == b ? $0.id < $1.id : a < b
        }
        let n = ordered.count
        let index = ((day.days(since: anchor) % n) + n) % n
        return ordered[index]
    }
}

/// Which fact was picked by the fallback cycle on each day, keyed by `Day.iso`.
/// Pure value type, so the rules are unit-tested without UserDefaults.
public nonisolated struct DayPins: Codable, Equatable, Sendable {
    /// Days kept before today. Pins ahead of today (planned notifications) are kept too.
    public static let keepDays = 14

    public private(set) var ids: [String: String] = [:]

    public init(ids: [String: String] = [:]) {
        self.ids = ids
    }

    public func id(for day: Day) -> String? { ids[day.iso] }

    public mutating func pin(_ factID: String, for day: Day) {
        ids[day.iso] = factID
    }

    /// Drops pins more than `keepDays` before `today`.
    public mutating func prune(today: Day) {
        ids = ids.filter { key, _ in
            guard let day = Day(isoPrefix: key) else { return false }
            return today.days(since: day) <= Self.keepDays
        }
    }

    // MARK: Persistence (App Group)

    private static let key = "dailyPick.pins"

    public static var stored: DayPins {
        guard let data = WidgetState.defaults.data(forKey: key),
              let pins = try? JSONDecoder().decode(DayPins.self, from: data) else { return DayPins() }
        return pins
    }

    public func store() {
        if let data = try? JSONEncoder().encode(self) {
            WidgetState.defaults.set(data, forKey: Self.key)
        }
    }
}

extension Fact {
    /// Day label this fact is released under. See `DailyPick.releaseDay`.
    public nonisolated var releaseDay: Day? { DailyPick.releaseDay(self) }
}
