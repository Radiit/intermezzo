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
    static var description: IntentDescription { "Shows the next part of today's Intermezzo fact." }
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
    static var description: IntentDescription { "Saves or removes an Intermezzo fact from Saved." }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Fact ID") var factID: String

    init() {}
    init(factID: String) { self.factID = factID }

    func perform() async throws -> some IntentResult {
        WidgetState.toggleBookmark(factID)
        return .result()
    }
}
