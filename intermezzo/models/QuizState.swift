//
//  QuizState.swift
//  intermezzo
//
//  App-side view of the shared QuizLog. Answers can arrive from the widget or a
//  notification while the app is in the background, so views reload on activation.
//

import Foundation
import Observation

@MainActor
@Observable
final class QuizState {
    static let shared = QuizState()

    private(set) var todaysAnswer: QuizAnswer?
    private(set) var answeredDays = 0
    private(set) var rightCount = 0

    private init() { reload() }

    func reload(today: Day = Day.today()) {
        let core = QuizLog.core
        todaysAnswer = core.answer(for: today)
        answeredDays = core.answeredDays
        rightCount = core.rightCount
    }

    /// Answer for `fact` if it is the fact answered today.
    func answer(for fact: Fact) -> QuizAnswer? {
        todaysAnswer?.factID == fact.id ? todaysAnswer : nil
    }

    func choose(_ choice: Int, for fact: Fact) {
        QuizLog.answer(factID: fact.id, choice: choice, facts: FactLoader.shared.facts)
        reload()
        // Answering collected the fact (QuizLog did it); show it and send it to iCloud.
        if answer(for: fact) != nil { CollectedFacts.shared.collect(fact.id) }
    }
}
