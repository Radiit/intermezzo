//
//  WidgetIntents.swift
//  intermezzo
//
//  Interactive widget actions. They run in the widget extension; WidgetKit
//  reloads the timeline after `perform()`, so the widget redraws with new state.
//

import AppIntents
import WidgetKit

/// Turn the page of today's fact ("continue reading"). The widget shows one
/// fact per day; there is deliberately no way to switch to another fact.
struct ShowPageIntent: AppIntent {
    static var title: LocalizedStringResource { "Continue Reading" }
    static var description: IntentDescription { "Shows the next part of today's Intermezzos fact." }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Fact ID") var factID: String
    @Parameter(title: "Page", default: 0) var page: Int

    init() {}
    init(factID: String, page: Int) {
        self.factID = factID
        self.page = page
    }

    func perform() async throws -> some IntentResult {
        WidgetState.setPage(page, for: factID)
        return .result()
    }
}

/// Save or unsave a fact. Shared with the app's Saved tab through the App Group.
struct ToggleBookmarkIntent: AppIntent {
    static var title: LocalizedStringResource { "Bookmark Fact" }
    static var description: IntentDescription { "Saves or removes an Intermezzos fact from Saved." }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Fact ID") var factID: String

    init() {}
    init(factID: String) { self.factID = factID }

    func perform() async throws -> some IntentResult {
        WidgetState.toggleBookmark(factID)
        return .result()
    }
}

/// Answer today's question from the widget ("guess first"). Only today's fact can
/// be answered, and only once; a tap on a stale widget after midnight is ignored.
struct AnswerQuizIntent: AppIntent {
    static var title: LocalizedStringResource { "Answer Today's Question" }
    static var description: IntentDescription { "Answers today's Intermezzos question." }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Fact ID") var factID: String
    @Parameter(title: "Choice", default: 0) var choice: Int

    init() {}
    init(factID: String, choice: Int) {
        self.factID = factID
        self.choice = choice
    }

    func perform() async throws -> some IntentResult {
        let facts = FactStore.loadBestLocal()?.delivered ?? []
        QuizLog.answer(factID: factID, choice: choice, facts: FactStore.released(facts))
        return .result()
    }
}
