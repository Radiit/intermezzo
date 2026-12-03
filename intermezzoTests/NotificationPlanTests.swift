import Foundation
import Testing
@testable import intermezzo

private func fact(_ id: String, release: String? = nil, text: String? = nil, category: String = "space-physics") -> Fact {
    Fact(id: id, categoryId: category, topic: "T",
         fact: text ?? "Hook sentence for \(id) that reads well. And then there is the body of the fact.",
         deliveredAt: release.map { ["\($0)T07:00:00+08:00"] } ?? [], count: 1, sources: [])
}

private let makassar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Makassar")!
    return c
}()

private func now(_ iso: String, hour: Int) -> Date {
    let d = Day(isoPrefix: iso)!
    return makassar.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: hour))!
}

@Suite("Notification plan")
struct NotificationPlanTests {
    private let names = ["space-physics": "Space & Physics"]

    private func plan(_ facts: [Fact], at: Date, minutes: Int = 8 * 60, days: Int = 7) -> [PlannedNotification] {
        NotificationPlan.plan(facts: facts, categoryNames: names, today: Day(at, calendar: makassar),
                              now: at, minutes: minutes, days: days, calendar: makassar)
    }

    @Test func schedulesSevenDaysWithUniqueIDs() {
        let facts = (0..<30).map { fact("f\($0)") }
        let items = plan(facts, at: now("2026-12-01", hour: 6))
        #expect(items.count == 7)
        #expect(Set(items.map(\.id)).count == 7)
        #expect(items.first?.id == "daily-2026-12-01")
        #expect(items.last?.id == "daily-2026-12-07")
    }

    @Test func skipsTodayWhenItsTimeHasPassed() {
        let facts = (0..<30).map { fact("f\($0)") }
        let items = plan(facts, at: now("2026-12-01", hour: 9))   // reminder is at 08:00
        #expect(items.count == 6)
        #expect(items.first?.id == "daily-2026-12-02")
    }

    @Test func usesTheFactLabelledForEachDay() {
        let facts = [fact("a", release: "2026-12-01"), fact("b", release: "2026-12-02")]
        let items = plan(facts, at: now("2026-12-01", hour: 6), days: 2)
        #expect(items.map(\.factID) == ["a", "b"])
    }

    @Test func aRemovedFactIsNeverReferenced() {
        let all = [fact("a", release: "2026-12-01"), fact("b", release: "2026-12-02"), fact("c", release: "2026-12-03")]
        let withoutB = all.filter { $0.id != "b" }
        let items = plan(withoutB, at: now("2026-12-01", hour: 6), days: 3)
        #expect(!items.map(\.factID).contains("b"))
    }

    @Test func titleIsTheCategoryAndBodyIsTheHook() {
        let items = plan([fact("a", release: "2026-12-01")], at: now("2026-12-01", hour: 6), days: 1)
        #expect(items.first?.title == "Space & Physics")
        #expect(items.first?.body == "Hook sentence for a that reads well.")
    }

    @Test func longTextWithoutAHookIsCutAt120Characters() {
        let long = String(repeating: "word ", count: 60)   // one 300-character run-on, no sentence end
        let items = plan([fact("a", release: "2026-12-01", text: long)], at: now("2026-12-01", hour: 6), days: 1)
        let body = items.first?.body ?? ""
        #expect(body.count <= 121)
        #expect(body.hasSuffix("…"))
    }

    @Test func noFactsMeansNoNotifications() {
        #expect(plan([], at: now("2026-12-01", hour: 6)).isEmpty)
    }

    @Test func carriesTheChosenTime() {
        let items = plan([fact("a", release: "2026-12-01")], at: now("2026-12-01", hour: 5), minutes: 7 * 60 + 30, days: 1)
        #expect(items.first?.hour == 7)
        #expect(items.first?.minute == 30)
    }

    @Test func plannedDaysArePinnedSoTheWidgetShowsTheSameFact() {
        let pool = (0..<30).map { fact("f\($0)") }
        let at = now("2026-12-01", hour: 6)
        let today = Day(at, calendar: makassar)
        var pins = DayPins()
        let items = NotificationPlan.plan(facts: pool, categoryNames: names, today: today, now: at,
                                          minutes: 8 * 60, days: 7, calendar: makassar, pins: &pins)
        #expect(pins.ids.count == 7)
        // Undated facts arrive later; each planned day still resolves to its notified fact.
        let grown = pool + (0..<11).map { fact("g\($0)") }
        for item in items {
            #expect(DailyPick.fact(for: item.day, in: grown, pins: &pins)?.id == item.factID)
        }
    }
}

@Suite("Notification plan with a question")
struct NotificationQuizPlanTests {
    private func quizFact(_ id: String, release: String) -> Fact {
        var f = Fact(id: id, categoryId: "space-physics", topic: "T", fact: "Octopuses have three hearts. Really.",
                     deliveredAt: ["\(release)T07:00:00+08:00"], count: 1, sources: [])
        f.quiz = Quiz(question: "How many hearts does an octopus have?", choices: ["One", "Two", "Three"], answer: 2)
        return f
    }

    private func at(_ iso: String, hour: Int) -> (Day, Date) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Makassar")!
        let d = Day(isoPrefix: iso)!
        return (d, cal.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: hour))!)
    }

    @Test func aQuestionDayAsksInsteadOfTelling() {
        let (today, now) = at("2026-12-03", hour: 6)
        let item = NotificationPlan.plan(facts: [quizFact("q", release: "2026-12-03")],
                                         categoryNames: ["space-physics": "Space & Physics"],
                                         today: today, now: now, minutes: 8 * 60, days: 1).first
        #expect(item?.title == "Today's question")
        #expect(item?.subtitle == "Space & Physics")
        #expect(item?.body == "How many hearts does an octopus have?")
        #expect(item?.choices == ["One", "Two", "Three"])
        #expect(item?.categoryID == "quiz-2026-12-03")
    }

    @Test func aFactWithoutQuizHasNoAnswerButtons() {
        let (today, now) = at("2026-12-03", hour: 6)
        let plain = Fact(id: "p", categoryId: "space-physics", topic: "T", fact: "A plain fact that is long enough. More.",
                         deliveredAt: ["2026-12-03T07:00:00+08:00"], count: 1, sources: [])
        let item = NotificationPlan.plan(facts: [plain], categoryNames: [:], today: today, now: now,
                                         minutes: 8 * 60, days: 1).first
        #expect(item?.choices.isEmpty == true)
        #expect(item?.categoryID == nil)
        #expect(item?.title == "Fact of the day")
    }

    @Test func eachQuestionDayGetsItsOwnCategory() {
        let (today, now) = at("2026-12-03", hour: 6)
        let items = NotificationPlan.plan(facts: [quizFact("a", release: "2026-12-03"), quizFact("b", release: "2026-12-04")],
                                          categoryNames: [:], today: today, now: now, minutes: 8 * 60, days: 2)
        #expect(Set(items.compactMap(\.categoryID)) == ["quiz-2026-12-03", "quiz-2026-12-04"])
    }
}
