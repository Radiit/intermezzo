import Foundation
import Testing
@testable import intermezzo

private let octopus = Quiz(question: "How many hearts does an octopus have?", choices: ["One", "Two", "Three"], answer: 2)

private func fact(_ id: String, release: String? = nil, quiz: Quiz? = octopus) -> Fact {
    var f = Fact(id: id, categoryId: "life-sciences", topic: "T", fact: "Fact \(id).",
                 deliveredAt: release.map { ["\($0)T07:00:00+08:00"] } ?? [], count: 1, sources: [])
    f.quiz = quiz
    return f
}

private func day(_ iso: String) -> Day { Day(isoPrefix: iso)! }

@Suite("Quiz rules")
struct QuizRuleTests {
    @Test func aGoodQuizIsValid() { #expect(octopus.isValid) }

    @Test func badQuizzesAreRejected() {
        #expect(!Quiz(question: "Hearts?", choices: ["One", "Two", "Three"], answer: 2).isValid)           // too short
        #expect(!Quiz(question: "How many hearts does an octopus have", choices: ["One", "Two", "Three"], answer: 2).isValid) // no ?
        #expect(!Quiz(question: octopus.question, choices: ["One", "Two"], answer: 1).isValid)
        #expect(!Quiz(question: octopus.question, choices: ["One", "Two", String(repeating: "x", count: 25)], answer: 0).isValid)
        #expect(!Quiz(question: octopus.question, choices: ["One", "Two", "It has three."], answer: 2).isValid)
        #expect(!Quiz(question: octopus.question, choices: ["Three", "Two", "three"], answer: 0).isValid)
        #expect(!Quiz(question: octopus.question, choices: ["One", "Two", "Three"], answer: 3).isValid)
    }

    @Test func invalidQuizFallsBackToStatementMode() {
        #expect(fact("a").validQuiz == octopus)
        #expect(fact("b", quiz: Quiz(question: "Bad", choices: [], answer: 0)).validQuiz == nil)
        #expect(fact("c", quiz: nil).validQuiz == nil)
    }

    @Test func decodesWithAndWithoutQuiz() throws {
        let base = #"{"id":"a","categoryId":"c","topic":"t","fact":"Text.","deliveredAt":[],"count":1"#
        let without = try JSONDecoder().decode(Fact.self, from: Data((base + "}").utf8))
        #expect(without.quiz == nil)
        let with = try JSONDecoder().decode(Fact.self, from: Data((base + #","quiz":{"question":"How many hearts does an octopus have?","choices":["One","Two","Three"],"answer":2},"quizChecked":"2026-12-03"}"#).utf8))
        #expect(with.validQuiz?.correctChoice == "Three")
    }
}

@Suite("Quiz log")
struct QuizLogTests {
    @Test func firstAnswerOfTheDayWins() {
        var core = QuizLog.Core()
        let first = core.record(day: day("2026-12-03"), factID: "a", choice: 0, correct: false, at: .now)
        let second = core.record(day: day("2026-12-03"), factID: "a", choice: 2, correct: true, at: .now)
        #expect(first)
        #expect(!second)
        #expect(core.answer(for: day("2026-12-03"))?.choice == 0)
    }

    @Test func eachDayIsSeparateAndCounted() {
        var core = QuizLog.Core()
        core.record(day: day("2026-12-01"), factID: "a", choice: 2, correct: true, at: .now)
        core.record(day: day("2026-12-03"), factID: "b", choice: 1, correct: false, at: .now)
        #expect(core.answeredDays == 2)
        #expect(core.answer(for: day("2026-12-02")) == nil)
    }

    @Test func oldAnswersArePruned() {
        var core = QuizLog.Core()
        core.record(day: day("2026-01-01"), factID: "old", choice: 0, correct: true, at: .now)
        core.record(day: day("2026-12-03"), factID: "new", choice: 0, correct: true, at: .now)
        #expect(core.answer(for: day("2026-01-01")) == nil)
        #expect(core.answeredDays == 1)
    }

    @Test func roundTripsThroughJSON() throws {
        var core = QuizLog.Core()
        core.record(day: day("2026-12-03"), factID: "a", choice: 2, correct: true, at: Date(timeIntervalSince1970: 0))
        let back = try JSONDecoder().decode(QuizLog.Core.self, from: JSONEncoder().encode(core))
        #expect(back == core)
    }

    @Test func onlyTodaysFactCanBeAnswered() {
        let today = fact("today")
        #expect(QuizLog.evaluate(factID: "today", choice: 2, todaysFact: today) == true)
        #expect(QuizLog.evaluate(factID: "today", choice: 0, todaysFact: today) == false)
        #expect(QuizLog.evaluate(factID: "yesterday", choice: 2, todaysFact: today) == nil)  // stale widget
        #expect(QuizLog.evaluate(factID: "today", choice: 5, todaysFact: today) == nil)
        #expect(QuizLog.evaluate(factID: "x", choice: 0, todaysFact: fact("x", quiz: nil)) == nil)
        #expect(QuizLog.evaluate(factID: "x", choice: 0, todaysFact: nil) == nil)
    }
}

@MainActor
@Suite("Tomorrow's question")
struct TomorrowQuestionTests {
    @Test func seesTheQuestionOnItsReleaseDay() {
        let facts = [fact("a", release: "2026-12-04", quiz: nil), fact("b", release: "2026-12-05")]
        #expect(Edition.hasQuestion(on: day("2026-12-05"), in: facts, pins: DayPins()))
        #expect(!Edition.hasQuestion(on: day("2026-12-04"), in: facts, pins: DayPins()))
    }

    @Test func followsThePinnedFact() {
        let facts = [fact("a", quiz: nil), fact("b")]   // undated: the cycle and the pins decide
        let d = day("2026-12-05")
        #expect(!Edition.hasQuestion(on: d, in: facts, pins: DayPins(ids: [d.iso: "a"])))
        #expect(Edition.hasQuestion(on: d, in: facts, pins: DayPins(ids: [d.iso: "b"])))
    }
}
