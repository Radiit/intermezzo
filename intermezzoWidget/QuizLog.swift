//
//  QuizLog.swift
//  intermezzo
//
//  The "guess first" answer log, shared by the widget, the app and notification
//  actions through the App Group. One answer per day: the first one counts.
//  Lives in intermezzoWidget/ so both targets compile it.
//

import Foundation
import WidgetKit

public nonisolated struct QuizAnswer: Codable, Hashable, Sendable {
    /// Day.iso of the day the question belonged to.
    public let day: String
    public let factID: String
    public let choice: Int
    public let correct: Bool
    public let at: Date
}

public nonisolated enum QuizLog {
    /// Pure state, so the rules are unit-tested without UserDefaults.
    public struct Core: Codable, Equatable, Sendable {
        public static let keepDays = 120
        /// Keyed by Day.iso.
        public private(set) var answers: [String: QuizAnswer] = [:]

        public init() {}

        /// Stores the answer unless that day already has one. Returns false when ignored.
        @discardableResult
        public mutating func record(day: Day, factID: String, choice: Int, correct: Bool, at: Date) -> Bool {
            guard answers[day.iso] == nil else { return false }
            answers[day.iso] = QuizAnswer(day: day.iso, factID: factID, choice: choice, correct: correct, at: at)
            prune(today: day)
            return true
        }

        public func answer(for day: Day) -> QuizAnswer? { answers[day.iso] }

        /// Forgets the answer on `day` (debug menu only).
        public mutating func forget(day: Day) { answers[day.iso] = nil }

        /// Days with an answer (not a streak: missing a day resets nothing).
        public var answeredDays: Int { answers.count }

        /// Days answered correctly.
        public var rightCount: Int { answers.values.filter(\.correct).count }

        mutating func prune(today: Day) {
            answers = answers.filter { key, _ in
                guard let day = Day(isoPrefix: key) else { return false }
                return today.days(since: day) < Self.keepDays
            }
        }
    }

    /// Whether `choice` on `factID` may be recorded for today, and if so whether it is right.
    /// nil = ignore: not today's fact (a stale widget after midnight), no valid quiz, or a bad index.
    public static func evaluate(factID: String, choice: Int, todaysFact: Fact?) -> Bool? {
        guard let fact = todaysFact, fact.id == factID,
              let quiz = fact.validQuiz, quiz.choices.indices.contains(choice) else { return nil }
        return choice == quiz.answer
    }

    // MARK: Persistence (App Group)

    private static let key = "quiz.answers"

    public static var core: Core {
        guard let data = WidgetState.defaults.data(forKey: key),
              let core = try? JSONDecoder().decode(Core.self, from: data) else { return Core() }
        return core
    }

    /// Forgets today's answer, so its question shows again (debug menu only).
    public static func debugForget(day: Day) {
        var state = core
        state.forget(day: day)
        save(state)
    }

    private static func save(_ core: Core) {
        if let data = try? JSONEncoder().encode(core) {
            WidgetState.defaults.set(data, forKey: key)
        }
    }

    /// Records an answer to today's question from any surface (widget, app, notification).
    /// Returns the answer stored for today afterwards (the earlier one if already answered).
    @discardableResult
    public static func answer(factID: String, choice: Int, facts: [Fact],
                              today: Day = Day.today(), at: Date = .now) -> QuizAnswer? {
        var state = core
        let todays = DailyPick.pinnedFact(for: today, in: facts, today: today)
        if let correct = evaluate(factID: factID, choice: choice, todaysFact: todays),
           state.record(day: today, factID: factID, choice: choice, correct: correct, at: at) {
            save(state)
            // Answering today's question collects today's fact.
            FactCollection.collect(factID: factID, today: today)
            WidgetState.reloadWidgets()
        }
        return state.answer(for: today)
    }
}
