import Foundation
import Testing
@testable import intermezzo

// MARK: - Helpers

private func fact(_ id: String, release: String? = nil) -> Fact {
    Fact(
        id: id,
        categoryId: "space-physics",
        topic: "Topic",
        fact: "Fact text for \(id).",
        deliveredAt: release.map { ["\($0)T07:00:00+08:00"] } ?? [],
        count: 1,
        sources: []
    )
}

private func day(_ iso: String) -> Day { Day(isoPrefix: iso)! }

private func calendar(_ identifier: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: identifier)!
    return c
}

// MARK: - Day

@Suite("Day")
struct DayTests {
    @Test func parsesTheDatePartOfAnISOString() {
        #expect(Day(isoPrefix: "2026-12-01T07:00:00+08:00") == Day(year: 2026, month: 12, day: 1))
        #expect(Day(isoPrefix: "2026-12-01") == Day(year: 2026, month: 12, day: 1))
    }

    @Test func rejectsGarbage() {
        #expect(Day(isoPrefix: "") == nil)
        #expect(Day(isoPrefix: "tomorrow") == nil)
        #expect(Day(isoPrefix: "2026-13-01") == nil)
        #expect(Day(isoPrefix: "26-12-01T00") == nil)
    }

    @Test func countsDaysAcrossLeapYearsAndYearEnds() {
        #expect(day("2028-03-01").days(since: day("2028-02-28")) == 2)   // 2028 is a leap year
        #expect(day("2027-03-01").days(since: day("2027-02-28")) == 1)
        #expect(day("2027-01-01").days(since: day("2026-12-31")) == 1)
        #expect(day("2026-01-01").days(since: day("2027-01-01")) == -365)
    }

    @Test func addsDaysAndRoundTrips() {
        #expect(day("2026-12-31").adding(days: 1) == day("2027-01-01"))
        #expect(day("2028-02-28").adding(days: 1) == day("2028-02-29"))
        #expect(day("2026-03-05").adding(days: -5) == day("2026-02-28"))
        #expect(day("2026-12-01").iso == "2026-12-01")
    }

    @Test func comparesChronologically() {
        #expect(day("2026-11-30") < day("2026-12-01"))
        #expect(day("2026-12-01") < day("2027-01-01"))
        #expect(Day.distantPast < day("2000-01-01"))
    }

    @Test func sameLocalDateGivesSameDayInEveryTimeZone() {
        // 2026-12-01 noon in the furthest-apart zones is still 2026-12-01 locally.
        for zone in ["Pacific/Honolulu", "Pacific/Kiritimati", "Asia/Makassar", "America/New_York"] {
            let cal = calendar(zone)
            let noon = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12))!
            #expect(Day(noon, calendar: cal) == day("2026-12-01"), "zone \(zone)")
        }
    }

    @Test func buildsADateBackInTheCalendar() {
        let cal = calendar("Asia/Makassar")
        let date = day("2026-12-01").date(in: cal)!
        #expect(Day(date, calendar: cal) == day("2026-12-01"))
    }
}

// MARK: - DailyPick

@Suite("DailyPick")
struct DailyPickTests {
    @Test func theFactLabelledWithTodayWins() {
        let facts = [fact("a", release: "2026-12-01"), fact("b", release: "2026-12-02")]
        #expect(DailyPick.fact(for: day("2026-12-01"), in: facts)?.id == "a")
        #expect(DailyPick.fact(for: day("2026-12-02"), in: facts)?.id == "b")
    }

    @Test func twoFactsOnTheSameDayPickTheLowestID() {
        let facts = [fact("zebra", release: "2026-12-01"), fact("apple", release: "2026-12-01")]
        #expect(DailyPick.fact(for: day("2026-12-01"), in: facts)?.id == "apple")
    }

    @Test func aFutureFactIsNeverPicked() {
        let facts = [fact("old", release: "2026-11-01"), fact("later", release: "2026-12-05")]
        #expect(DailyPick.fact(for: day("2026-12-01"), in: facts)?.id == "old")
    }

    @Test func fallbackCyclesThroughAnUndatedPoolWithoutRepeats() {
        let facts = (0..<150).map { fact(String(format: "f%03d", $0)) }
        var seen = Set<String>()
        var d = day("2026-12-01")
        for _ in 0..<150 {
            seen.insert(DailyPick.fact(for: d, in: facts)!.id)
            d = d.adding(days: 1)
        }
        #expect(seen.count == 150)
    }

    @Test func fallbackDoesNotResetOnNewYear() {
        let facts = (0..<150).map { fact(String(format: "f%03d", $0)) }
        let dec31 = DailyPick.fact(for: day("2026-12-31"), in: facts)!
        let jan1 = DailyPick.fact(for: day("2027-01-01"), in: facts)!
        #expect(dec31.id != jan1.id)
        let ordered = facts.map(\.id).sorted()
        #expect(jan1.id == ordered[day("2027-01-01").days(since: DailyPick.anchor) % 150])
        #expect(jan1.id != ordered[0])
    }

    @Test func addingTomorrowsFactDoesNotChangeToday() {
        var facts = (0..<50).map { fact(String(format: "f%03d", $0)) }
        let today = day("2026-12-01")
        let before = DailyPick.fact(for: today, in: facts)!.id
        facts.append(fact("tomorrow", release: "2026-12-02"))
        #expect(DailyPick.fact(for: today, in: facts)!.id == before)
    }

    @Test func aDatedFactJoinsTheFallbackPoolAfterItsDay() {
        // A fact released yesterday is part of today's fallback pool.
        let facts = [fact("only", release: "2026-11-30")]
        #expect(DailyPick.fact(for: day("2026-12-01"), in: facts)?.id == "only")
    }

    @Test func emptyInputGivesNil() {
        #expect(DailyPick.fact(for: day("2026-12-01"), in: []) == nil)
        #expect(DailyPick.fact(for: day("2026-12-01"), in: [fact("future", release: "2027-01-01")]) == nil)
    }

    @Test func fallbackBeforeTheAnchorStillWorks() {
        let facts = (0..<10).map { fact("f\($0)") }
        #expect(DailyPick.fact(for: day("2025-06-01"), in: facts) != nil)
    }

    @Test func samePickInEveryTimeZoneForTheSameLocalDate() {
        let facts = (0..<30).map { fact(String(format: "f%02d", $0)) } + [fact("dated", release: "2026-12-01")]
        let picks = ["Pacific/Honolulu", "Pacific/Kiritimati"].map { zone -> String in
            let cal = calendar(zone)
            let noon = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12))!
            return DailyPick.fact(for: Day(noon, calendar: cal), in: facts)!.id
        }
        #expect(picks == ["dated", "dated"])
    }

    @Test func releasedKeepsUndatedAndPastFactsOnly() {
        let facts = [fact("undated"), fact("past", release: "2026-11-01"),
                     fact("today", release: "2026-12-01"), fact("future", release: "2026-12-02")]
        let ids = DailyPick.released(facts, today: day("2026-12-01")).map(\.id)
        #expect(ids == ["undated", "past", "today"])
    }
}

// MARK: - DayPins

@Suite("DailyPick pins")
struct DailyPickPinTests {
    private let today = day("2026-12-05")
    private var pool: [Fact] { (0..<50).map { fact(String(format: "f%03d", $0)) } }
    private var backfill: [Fact] { (0..<20).map { fact(String(format: "g%03d", $0)) } }

    @Test func undatedFactsArrivingMidDayChangeTheUnpinnedPick() {
        // Guards the test below: without pins, the backfill really does swap today's fact.
        let before = DailyPick.fact(for: today, in: pool)!.id
        let after = DailyPick.fact(for: today, in: pool + backfill)!.id
        #expect(before != after)
    }

    @Test func aPinnedDayKeepsItsFactWhenUndatedFactsArrive() {
        var pins = DayPins()
        let before = DailyPick.fact(for: today, in: pool, pins: &pins)!.id
        #expect(pins.id(for: today) == before)
        let after = DailyPick.fact(for: today, in: pool + backfill, pins: &pins)!.id
        #expect(after == before)
    }

    @Test func theFirstPickMatchesTheUnpinnedRule() {
        var pins = DayPins()
        #expect(DailyPick.fact(for: today, in: pool, pins: &pins)?.id == DailyPick.fact(for: today, in: pool)?.id)
    }

    @Test func aLabelledFactWinsOverAPinAndIsNotPinned() {
        var pins = DayPins(ids: [today.iso: "f001"])
        let facts = pool + [fact("dated", release: "2026-12-05")]
        #expect(DailyPick.fact(for: today, in: facts, pins: &pins)?.id == "dated")
        #expect(pins.id(for: today) == "f001")
    }

    @Test func aPinnedFactThatWasRemovedIsPickedAgain() {
        var pins = DayPins(ids: [today.iso: "removed"])
        let pick = DailyPick.fact(for: today, in: pool, pins: &pins)!.id
        #expect(pick == DailyPick.fact(for: today, in: pool)!.id)
        #expect(pins.id(for: today) == pick)
    }

    @Test func eachDayHasItsOwnPin() {
        var pins = DayPins()
        let a = DailyPick.fact(for: today, in: pool, pins: &pins)!.id
        let tomorrow = today.adding(days: 1)
        let b = DailyPick.fact(for: tomorrow, in: pool, pins: &pins)!.id
        #expect(a != b)
        #expect(pins.id(for: today) == a && pins.id(for: tomorrow) == b)
    }

    @Test func emptyPoolPinsNothing() {
        var pins = DayPins()
        #expect(DailyPick.fact(for: today, in: [], pins: &pins) == nil)
        #expect(pins.ids.isEmpty)
    }

    @Test func pruneDropsOldDaysAndKeepsFutureOnes() {
        var pins = DayPins(ids: [
            today.adding(days: -(DayPins.keepDays + 1)).iso: "old",
            today.adding(days: -DayPins.keepDays).iso: "edge",
            today.adding(days: 3).iso: "planned",
            "garbage": "x",
        ])
        pins.prune(today: today)
        #expect(Set(pins.ids.values) == ["edge", "planned"])
    }

    @Test func roundTripsThroughJSON() throws {
        let pins = DayPins(ids: [today.iso: "f001"])
        let data = try JSONEncoder().encode(pins)
        #expect(try JSONDecoder().decode(DayPins.self, from: data) == pins)
    }
}
