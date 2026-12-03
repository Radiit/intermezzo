import Foundation
import Testing
@testable import intermezzo

private func fact(_ id: String, release: String?) -> Fact {
    Fact(id: id, categoryId: "c", topic: "T", fact: "Text \(id).",
         deliveredAt: release.map { ["\($0)T07:00:00+08:00"] } ?? [], count: 1, sources: [])
}

private func day(_ iso: String) -> Day { Day(isoPrefix: iso)! }

@Suite("Past facts")
struct PastFactsTests {
    @Test func undatedFactsNeverAppear() {
        let sections = PastFacts.sections(from: [fact("undated", release: nil)], today: day("2026-12-01"))
        #expect(sections.isEmpty)
    }

    @Test func todayAndFutureAreExcluded() {
        let facts = [fact("past", release: "2026-11-30"), fact("today", release: "2026-12-01"),
                     fact("future", release: "2026-12-02")]
        let ids = PastFacts.sections(from: facts, today: day("2026-12-01")).flatMap(\.facts).map(\.id)
        #expect(ids == ["past"])
    }

    @Test func sectionsAreNewestMonthFirstAndFactsNewestFirst() {
        let facts = [fact("oct", release: "2026-10-05"), fact("nov1", release: "2026-11-01"),
                     fact("nov20", release: "2026-11-20"), fact("sep", release: "2026-09-30")]
        let sections = PastFacts.sections(from: facts, today: day("2026-12-01"), since: nil)
        #expect(sections.map(\.month) == [day("2026-11-01"), day("2026-10-01"), day("2026-09-01")])
        #expect(sections[0].facts.map(\.id) == ["nov20", "nov1"])
    }

    @Test func monthsAcrossYearsStaySeparate() {
        let facts = [fact("dec", release: "2026-12-30"), fact("jan", release: "2027-01-02")]
        let sections = PastFacts.sections(from: facts, today: day("2027-02-01"))
        #expect(sections.map(\.month) == [day("2027-01-01"), day("2026-12-01")])
    }

    @Test func emptyInputGivesNoSections() {
        #expect(PastFacts.sections(from: [], today: day("2026-12-01")).isEmpty)
    }

    @Test func startsAtLaunchDayByDefault() {
        let facts = [fact("seed", release: "2026-03-23"), fact("eve", release: "2026-11-29"),
                     fact("launch", release: "2026-11-30"), fact("dec1", release: "2026-12-01")]
        let ids = PastFacts.sections(from: facts, today: day("2026-12-02")).flatMap(\.facts).map(\.id)
        #expect(ids == ["dec1", "launch"])
    }
}

@Suite("Review prompt")
struct ReviewPromptTests {
    @Test func waitsForTheThirdSave() {
        #expect(!ReviewPrompt.shouldPrompt(saveCount: 2, promptedVersion: nil, currentVersion: "1.0"))
        #expect(ReviewPrompt.shouldPrompt(saveCount: 3, promptedVersion: nil, currentVersion: "1.0"))
    }

    @Test func promptsOncePerVersion() {
        #expect(!ReviewPrompt.shouldPrompt(saveCount: 9, promptedVersion: "1.0", currentVersion: "1.0"))
        #expect(ReviewPrompt.shouldPrompt(saveCount: 9, promptedVersion: "1.0", currentVersion: "1.1"))
    }
}
