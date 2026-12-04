//
//  PastFacts.swift
//  intermezzo
//
//  The "Past facts" archive: facts that were the fact of an earlier day, newest
//  first, grouped by month. Undated facts (backfilled to fill the pool) have no
//  release day and are not listed: they were never "the fact of" a day.
//  Facts labelled before `launchDay` (the March and June 2026 seed batches) are
//  not listed either: nobody saw them as the fact of that day.
//  With collections, days whose fact the person didn't collect are listed as
//  locked: the row shows the day was missed, not the fact.
//

import Foundation

public nonisolated enum PastFacts {
    public struct MonthSection: Equatable, Sendable {
        /// First day of the month, used as the section identity and for its title.
        public let month: Day
        public let facts: [Fact]
        /// Ids among `facts` that are not collected: shown as missed days.
        public var locked: Set<String> = []
    }

    /// The first day the app was on the App Store. The archive starts here.
    public static let launchDay = Day(year: 2026, month: 11, day: 30)

    /// - Parameters:
    ///   - since: the earliest day listed; `nil` lists every past day.
    ///   - collected: the collection; facts outside it are marked locked. `nil` locks nothing.
    public static func sections(from facts: [Fact], today: Day, since: Day? = launchDay,
                                collected: Set<String>? = nil) -> [MonthSection] {
        let past = facts
            .compactMap { fact -> (Day, Fact)? in
                guard let day = DailyPick.releaseDay(fact), day < today else { return nil }
                if let since, day < since { return nil }
                return (day, fact)
            }
            .sorted { $0.0 == $1.0 ? $0.1.id < $1.1.id : $0.0 > $1.0 }

        var sections: [MonthSection] = []
        var currentMonth: Day?
        var bucket: [Fact] = []
        for (day, fact) in past {
            let month = Day(year: day.year, month: day.month, day: 1)
            if month != currentMonth {
                if let currentMonth { sections.append(section(currentMonth, bucket, collected)) }
                currentMonth = month
                bucket = []
            }
            bucket.append(fact)
        }
        if let currentMonth { sections.append(section(currentMonth, bucket, collected)) }
        return sections
    }

    private static func section(_ month: Day, _ facts: [Fact], _ collected: Set<String>?) -> MonthSection {
        let locked = collected.map { owned in Set(facts.map(\.id).filter { !owned.contains($0) }) } ?? []
        return MonthSection(month: month, facts: facts, locked: locked)
    }

    /// First day of the archive for someone whose collection starts on `firstDay`
    /// (never before launch). Without a collection yet, it starts today: nothing past.
    public static func start(firstDay: Day?, today: Day) -> Day {
        max(launchDay, firstDay ?? today)
    }
}
