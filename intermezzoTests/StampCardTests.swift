import Foundation
import Testing
@testable import intermezzo

private func day(_ iso: String) -> Day { Day(isoPrefix: iso)! }

/// Collects one fact a day on each of `days` (fact id = "f-<day>").
private func collected(_ days: [String]) -> FactCollection.Core {
    var core = FactCollection.Core()
    for d in days { core.collect("f-\(d)", on: day(d)) }
    return core
}

@Suite("Stamp card")
struct StampCardTests {
    @Test func fiveDaysInARowCompleteACard() {
        let core = collected(["2026-12-01", "2026-12-02", "2026-12-03", "2026-12-04", "2026-12-05"])
        let card = core.card(today: day("2026-12-05"))
        #expect(card.rewards == [day("2026-12-05")])
        #expect(card.filled == 0)
        #expect(card.completed(on: day("2026-12-05")))
        #expect(core.gold(today: day("2026-12-05")) == ["f-2026-12-05"])
        #expect(core.rewindsLeft(today: day("2026-12-05")) == 1)
    }

    @Test func fiveOfSevenDaysWithAWeekendOffComplete() {
        // Five stamps inside seven days, with two days off.
        let core = collected(["2026-12-01", "2026-12-02", "2026-12-04", "2026-12-06", "2026-12-07"])
        #expect(core.card(today: day("2026-12-07")).rewards == [day("2026-12-07")])
    }

    @Test func stampsOlderThanAWeekDropOff() {
        let core = collected(["2026-12-01", "2026-12-02", "2026-12-08", "2026-12-09"])
        let card = core.card(today: day("2026-12-09"))
        #expect(card.rewards.isEmpty)
        #expect(card.current == [day("2026-12-08"), day("2026-12-09")])
        #expect(card.left == 3)
    }

    @Test func aStampFadesOnItsLastDay() {
        let core = collected(["2026-12-01", "2026-12-05"])
        let card = core.card(today: day("2026-12-07"))
        #expect(card.filled == 2)
        #expect(card.fading == 1)
        #expect(core.card(today: day("2026-12-08")).filled == 1)
    }

    @Test func tenDaysInARowMakeTwoCards() {
        let days = (1...10).map { String(format: "2026-12-%02d", $0) }
        let core = collected(days)
        #expect(core.card(today: day("2026-12-10")).rewards == [day("2026-12-05"), day("2026-12-10")])
        #expect(core.rewindsLeft(today: day("2026-12-10")) == 2)
    }

    @Test func futureStampsDoNotCount() {
        let core = collected(["2026-12-01", "2026-12-09"])
        #expect(core.card(today: day("2026-12-02")).filled == 1)
    }

    @Test func oneStampPerDay() {
        var core = FactCollection.Core()
        core.collect("a", on: day("2026-12-01"))
        core.collect("b", on: day("2026-12-01"))
        #expect(core.stamps == ["2026-12-01": "a"])
    }

    @Test func migrationAddsNoStamps() {
        var core = FactCollection.Core()
        let released = [Fact(id: "x", categoryId: "c", topic: "T", fact: "X.",
                             deliveredAt: ["2026-12-01T07:00:00+08:00"], count: 1, sources: [])]
        core.migrate(hadPriorUse: true, released: released, keep: [], launchDay: day("2026-11-30"))
        #expect(core.stamps == nil)
    }
}

@Suite("Rewinds")
struct RewindTests {
    private let full = ["2026-12-01", "2026-12-02", "2026-12-03", "2026-12-04", "2026-12-05"]

    @Test func needsAFullCard() {
        var core = collected(["2026-12-01"])
        let done = core.rewind("missed", today: day("2026-12-02"))
        #expect(!done)
        #expect(!core.contains("missed"))
    }

    @Test func collectsWithoutAStampAndUsesTheRewind() {
        var core = collected(full)
        let today = day("2026-12-06")
        let first = core.rewind("missed", today: today)
        #expect(first)
        #expect(core.contains("missed"))
        #expect(core.stamps?[today.iso] == nil)
        #expect(core.rewindsLeft(today: today) == 0)
        let second = core.rewind("missed-2", today: today)
        #expect(!second)
        #expect(core.number(of: "missed") == 6)
    }

    @Test func cannotRewindACollectedFact() {
        var core = collected(full)
        let done = core.rewind("f-2026-12-01", today: day("2026-12-06"))
        #expect(!done)
        #expect(core.rewindsLeft(today: day("2026-12-06")) == 1)
    }
}

@Suite("Stamp card sync")
struct StampSyncTests {
    @Test func twoPhonesAgreeAfterMerging() {
        var phoneA = collected(["2026-12-01", "2026-12-02", "2026-12-03"])
        var phoneB = collected(["2026-12-04", "2026-12-05"])
        let a = phoneA, b = phoneB
        phoneA.merge(ids: b.ids, firstDay: b.firstDay, days: b.days ?? [:],
                     stamps: b.stamps ?? [:], rewinds: b.rewinds ?? [])
        phoneB.merge(ids: a.ids, firstDay: a.firstDay, days: a.days ?? [:],
                     stamps: a.stamps ?? [:], rewinds: a.rewinds ?? [])
        let today = day("2026-12-05")
        #expect(phoneA.card(today: today) == phoneB.card(today: today))
        #expect(phoneA.gold(today: today) == ["f-2026-12-05"])
        #expect(phoneB.gold(today: today) == ["f-2026-12-05"])
    }

    @Test func mergeKeepsTheFirstFactStampedOnADay() {
        var core = collected(["2026-12-01"])
        core.merge(ids: ["other"], firstDay: nil, stamps: ["2026-12-01": "other"])
        #expect(core.stamps?["2026-12-01"] == "f-2026-12-01")
    }

    @Test func rewindsMergeAsAUnion() {
        var core = collected(["2026-12-01"])
        core.merge(ids: ["r"], firstDay: nil, rewinds: ["r"])
        #expect(core.rewinds == ["r"])
    }

    @Test func aCollectionSavedBeforeStampsDecodes() throws {
        let json = #"{"ids":["a"],"firstDay":"2026-12-01","migrated":true,"days":{"a":"2026-12-01"}}"#
        let core = try JSONDecoder().decode(FactCollection.Core.self, from: Data(json.utf8))
        #expect(core.stamps == nil)
        #expect(core.card(today: day("2026-12-02")).filled == 0)
        #expect(core.rewindsLeft(today: day("2026-12-02")) == 0)
    }
}

@Suite("Debug clock")
struct DebugClockTests {
    @Test func offsetIsIgnoredWhenNotAllowed() {
        let defaults = WidgetState.defaults
        let allowed = defaults.object(forKey: DebugClock.allowedKey)
        let offset = defaults.object(forKey: DebugClock.offsetKey)
        defer {
            defaults.set(allowed, forKey: DebugClock.allowedKey)
            defaults.set(offset, forKey: DebugClock.offsetKey)
        }
        defaults.set(5, forKey: DebugClock.offsetKey)
        defaults.set(false, forKey: DebugClock.allowedKey)
        #expect(DebugClock.offset == 0)
        #expect(Day.today() == Day(.now))
        defaults.set(true, forKey: DebugClock.allowedKey)
        #expect(Day.today() == Day(.now).adding(days: 5))
    }
}
