import Foundation
import Testing
@testable import intermezzo

private func fact(_ id: String, category: String = "c", release: String? = nil, text: String? = nil) -> Fact {
    Fact(id: id, categoryId: category, topic: "T", fact: text ?? "Text \(id).",
         deliveredAt: release.map { ["\($0)T07:00:00+08:00"] } ?? [], count: 1, sources: [])
}

private func day(_ iso: String) -> Day { Day(isoPrefix: iso)! }

private let launch = day("2026-11-30")

@Suite("Collection rules")
struct CollectionRuleTests {
    @Test func collectingAddsOnceAndSetsTheFirstDay() {
        var core = FactCollection.Core()
        let first = core.collect("a", on: day("2026-12-05"))
        let again = core.collect("a", on: day("2026-12-06"))
        let second = core.collect("b", on: day("2026-12-06"))
        #expect(first)
        #expect(!again)
        #expect(second)
        #expect(core.ids == ["a", "b"])
        #expect(core.first == day("2026-12-05"))
    }

    @Test func firstDayOnlyMovesEarlier() {
        var core = FactCollection.Core()
        core.collect("a", on: day("2026-12-05"))
        core.collect("b", on: day("2026-12-03"))
        #expect(core.first == day("2026-12-03"))
    }

    @Test func peopleWhoHadTheAppKeepEveryReleasedFact() {
        var core = FactCollection.Core()
        core.migrate(hadPriorUse: true, released: [fact("a"), fact("b")], keep: ["saved"], launchDay: launch)
        #expect(core.ids == ["a", "b", "saved"])
        #expect(core.first == launch)
        #expect(core.migrated)
    }

    @Test func aFreshInstallStartsEmpty() {
        var core = FactCollection.Core()
        core.migrate(hadPriorUse: false, released: [fact("a"), fact("b")], keep: [], launchDay: launch)
        #expect(core.ids.isEmpty)
        #expect(core.first == nil)
        #expect(core.migrated)
    }

    @Test func migrationKeepsWhatTheWidgetAlreadyCollected() {
        var core = FactCollection.Core()
        core.collect("today", on: day("2026-12-05"))
        core.migrate(hadPriorUse: false, released: [fact("a")], keep: [], launchDay: launch)
        #expect(core.ids == ["today"])
        #expect(core.first == day("2026-12-05"))
    }

    @Test func migrationRunsOnlyOnce() {
        var core = FactCollection.Core()
        core.migrate(hadPriorUse: false, released: [fact("a")], keep: [], launchDay: launch)
        core.migrate(hadPriorUse: true, released: [fact("a")], keep: [], launchDay: launch)
        #expect(core.ids.isEmpty)
    }

    @Test func mergingNeverLosesAFact() {
        var phone = FactCollection.Core()
        phone.collect("a", on: day("2026-12-05"))
        phone.merge(ids: ["b", "c"], firstDay: "2026-12-01")
        #expect(phone.ids == ["a", "b", "c"])
        #expect(phone.first == day("2026-12-01"))
        phone.merge(ids: [], firstDay: nil)
        #expect(phone.ids == ["a", "b", "c"])
    }

    @Test func priorUseSignals() {
        #expect(!FactCollection.hadPriorUse(bookmarks: [], answeredDays: 0, lastRemoteCheck: nil, appSettingsKeys: []))
        #expect(FactCollection.hadPriorUse(bookmarks: ["a"], answeredDays: 0, lastRemoteCheck: nil, appSettingsKeys: []))
        #expect(FactCollection.hadPriorUse(bookmarks: [], answeredDays: 2, lastRemoteCheck: nil, appSettingsKeys: []))
        #expect(FactCollection.hadPriorUse(bookmarks: [], answeredDays: 0, lastRemoteCheck: .now, appSettingsKeys: []))
        #expect(FactCollection.hadPriorUse(bookmarks: [], answeredDays: 0, lastRemoteCheck: nil,
                                           appSettingsKeys: ["widgetTutorial.autoShown"]))
    }

    @Test func survivesEncoding() throws {
        var core = FactCollection.Core()
        core.collect("a", on: day("2026-12-05"))
        core.migrate(hadPriorUse: false, released: [], keep: [], launchDay: launch)
        let decoded = try JSONDecoder().decode(FactCollection.Core.self, from: JSONEncoder().encode(core))
        #expect(decoded == core)
    }
}

@Suite("Collection numbers")
struct CollectionNumberTests {
    @Test func numbersFollowTheDayCollected() {
        var core = FactCollection.Core()
        core.collect("zebra", on: day("2026-12-05"))
        core.collect("apple", on: day("2026-12-06"))
        core.collect("moon", on: day("2026-12-07"))
        #expect(core.number(of: "zebra") == 1)
        #expect(core.number(of: "apple") == 2)
        #expect(core.number(of: "moon") == 3)
        #expect(core.number(of: "missing") == nil)
    }

    @Test func collectingAgainKeepsTheFirstNumber() {
        var core = FactCollection.Core()
        core.collect("a", on: day("2026-12-05"))
        core.collect("b", on: day("2026-12-06"))
        core.collect("a", on: day("2026-12-07"))
        #expect(core.number(of: "a") == 1)
        #expect(core.days?["a"] == "2026-12-05")
    }

    @Test func keptFactsComeFirstInReleaseOrder() {
        var core = FactCollection.Core()
        let released = [fact("late", release: "2026-11-02"), fact("early", release: "2026-03-23"),
                        fact("undated")]
        core.migrate(hadPriorUse: true, released: released, keep: [], launchDay: launch)
        core.collect("today", on: day("2026-12-06"))
        #expect(core.ordered == ["early", "late", "undated", "today"])
        #expect(core.number(of: "today") == 4)
    }

    @Test func savedFactsWithoutADayComeBeforeEverythingElse() {
        var core = FactCollection.Core()
        core.migrate(hadPriorUse: false, released: [], keep: ["saved"], launchDay: launch)
        core.collect("today", on: day("2026-12-06"))
        #expect(core.number(of: "saved") == 1)
        #expect(core.number(of: "today") == 2)
    }

    @Test func mergingKeepsTheEarlierDaySoPhonesAgree() {
        var phone = FactCollection.Core()
        phone.collect("a", on: day("2026-12-06"))
        phone.collect("b", on: day("2026-12-07"))
        var pad = FactCollection.Core()
        pad.collect("b", on: day("2026-12-05"))
        pad.collect("a", on: day("2026-12-08"))
        phone.merge(ids: pad.ids, firstDay: pad.firstDay, days: pad.days ?? [:])
        pad.merge(ids: phone.ids, firstDay: phone.firstDay, days: phone.days ?? [:])
        #expect(phone.ordered == ["b", "a"])
        #expect(pad.ordered == phone.ordered)
    }

    @Test func collectionsSavedBeforeNumbersStillLoad() throws {
        let old = #"{"ids":["a","b"],"firstDay":"2026-12-01","migrated":true}"#
        let core = try JSONDecoder().decode(FactCollection.Core.self, from: Data(old.utf8))
        #expect(core.ids == ["a", "b"])
        #expect(core.days == nil)
        #expect(core.number(of: "b") == 2)
        var next = core
        next.collect("c", on: day("2026-12-06"))
        #expect(next.number(of: "c") == 3)
    }
}

@Suite("Collection views")
struct CollectionViewTests {
    @Test func categoryProgressCountsCollectedOfTotal() {
        let facts = [fact("a", category: "space"), fact("b", category: "space"), fact("c", category: "history")]
        let progress = FactCollection.progress(of: facts, collected: ["a"])
        #expect(progress["space"]?.collected == 1)
        #expect(progress["space"]?.total == 2)
        #expect(progress["history"]?.collected == 0)
        #expect(progress["history"]?.total == 1)
    }

    @MainActor
    @Test func searchShowsOnlyCollectedAndCountsTheRest() {
        let facts = [fact("a", text: "Octopuses have three hearts."),
                     fact("b", text: "Octopus ink confuses predators."),
                     fact("c", text: "Neutron stars are dense.")]
        let result = CollectionSearch.results(in: facts, query: "octopus", collected: ["a", "c"])
        #expect(result.found.map(\.id) == ["a"])
        #expect(result.locked == 1)
        #expect(CollectionSearch.results(in: facts, query: "", collected: ["a"]).found.isEmpty)
    }

    @Test func pastFactsMarkMissedDaysAsLocked() {
        let facts = [fact("d1", release: "2026-12-01"), fact("d2", release: "2026-12-02"),
                     fact("d3", release: "2026-12-03")]
        let sections = PastFacts.sections(from: facts, today: day("2026-12-04"), collected: ["d1", "d3"])
        #expect(sections.flatMap(\.facts).map(\.id) == ["d3", "d2", "d1"])
        #expect(sections.first?.locked == ["d2"])
    }

    @Test func pastFactsStartOnTheFirstCollectedDay() {
        #expect(PastFacts.start(firstDay: day("2026-12-03"), today: day("2026-12-10")) == day("2026-12-03"))
        #expect(PastFacts.start(firstDay: day("2026-11-01"), today: day("2026-12-10")) == launch)
        #expect(PastFacts.start(firstDay: nil, today: day("2026-12-10")) == day("2026-12-10"))
        let facts = [fact("old", release: "2026-12-01"), fact("new", release: "2026-12-03")]
        let since = PastFacts.start(firstDay: day("2026-12-03"), today: day("2026-12-04"))
        let ids = PastFacts.sections(from: facts, today: day("2026-12-04"), since: since, collected: ["new"])
            .flatMap(\.facts).map(\.id)
        #expect(ids == ["new"])
    }

    @Test func withoutACollectionNothingIsLocked() {
        let sections = PastFacts.sections(from: [fact("d1", release: "2026-12-01")], today: day("2026-12-04"))
        #expect(sections.first?.locked.isEmpty == true)
    }
}
