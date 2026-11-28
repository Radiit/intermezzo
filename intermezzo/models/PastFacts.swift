//
//  PastFacts.swift
//  intermezzo
//
//  The "Past facts" archive: facts that were the fact of an earlier day, newest
//  first, grouped by month. Undated facts (backfilled to fill the pool) have no
//  release day and are not listed: they were never "the fact of" a day.
//

import Foundation

public nonisolated enum PastFacts {
    public struct MonthSection: Equatable, Sendable {
        /// First day of the month, used as the section identity and for its title.
        public let month: Day
        public let facts: [Fact]
    }

    public static func sections(from facts: [Fact], today: Day) -> [MonthSection] {
        let past = facts
            .compactMap { fact -> (Day, Fact)? in
                guard let day = DailyPick.releaseDay(fact), day < today else { return nil }
                return (day, fact)
            }
            .sorted { $0.0 == $1.0 ? $0.1.id < $1.1.id : $0.0 > $1.0 }

        var sections: [MonthSection] = []
        var currentMonth: Day?
        var bucket: [Fact] = []
        for (day, fact) in past {
            let month = Day(year: day.year, month: day.month, day: 1)
            if month != currentMonth {
                if let currentMonth { sections.append(MonthSection(month: currentMonth, facts: bucket)) }
                currentMonth = month
                bucket = []
            }
            bucket.append(fact)
        }
        if let currentMonth { sections.append(MonthSection(month: currentMonth, facts: bucket)) }
        return sections
    }
}
