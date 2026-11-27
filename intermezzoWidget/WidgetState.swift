//
//  WidgetState.swift
//  intermezzo
//
//  State shared between the app and the widget extension through the App Group.
//  Lives in intermezzoWidget/ so both targets compile it.
//

import Foundation
import WidgetKit

public nonisolated enum WidgetState {
    public static let widgetKind = "intermezzoWidget"

    private static let bookmarksKey = "intermezzo.saved_fact_ids"
    private static let pinnedFactKey = "widget.readingFactID"
    private static let pinnedPageKey = "widget.readingPage"

    /// App Group defaults. Falls back to `.standard` if the group isn't entitled
    /// (e.g. a build without the entitlements), so nothing crashes.
    public static var defaults: UserDefaults {
        UserDefaults(suiteName: FactStore.appGroupID) ?? .standard
    }

    // MARK: Bookmarks

    public static var bookmarks: Set<String> {
        get { Set(defaults.stringArray(forKey: bookmarksKey) ?? []) }
        set { defaults.set(Array(newValue), forKey: bookmarksKey) }
    }

    /// One-time move of bookmarks saved before the App Group existed.
    public static func migrateBookmarksIfNeeded() {
        guard defaults !== UserDefaults.standard,
              defaults.object(forKey: bookmarksKey) == nil,
              let legacy = UserDefaults.standard.stringArray(forKey: bookmarksKey) else { return }
        defaults.set(legacy, forKey: bookmarksKey)
    }

    @discardableResult
    public static func toggleBookmark(_ factID: String) -> Bool {
        var set = bookmarks
        let nowSaved: Bool
        if set.contains(factID) {
            set.remove(factID)
            nowSaved = false
        } else {
            set.insert(factID)
            nowSaved = true
        }
        bookmarks = set
        return nowSaved
    }

    // MARK: Reading position (today's fact only)

    /// Page the user advanced to on today's fact. Keyed by fact id, so it resets
    /// automatically when the daily fact changes at midnight.
    public static func page(for factID: String) -> Int {
        guard defaults.string(forKey: pinnedFactKey) == factID else { return 0 }
        return defaults.integer(forKey: pinnedPageKey)
    }

    public static func setPage(_ page: Int, for factID: String) {
        defaults.set(factID, forKey: pinnedFactKey)
        defaults.set(page, forKey: pinnedPageKey)
    }

    // MARK: Today's fact (single source of truth for app hero + widget)

    /// Index of today's fact within the released facts. Same value in the app and
    /// the widget, so both show the same "fact of the day"; changes at midnight.
    public static func dailyIndex(count: Int, on date: Date = .now) -> Int {
        guard count > 0 else { return 0 }
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return (dayOfYear - 1) % count
    }

    // MARK: Deep links

    public static let urlScheme = "intermezzo"

    /// intermezzo://fact/<id> — opens that fact's sheet in the app.
    public static func url(forFact id: String) -> URL? {
        URL(string: "\(urlScheme)://fact/\(id)")
    }

    public static func factID(from url: URL) -> String? {
        guard url.scheme == urlScheme, url.host == "fact" else { return nil }
        let id = url.lastPathComponent
        return id.isEmpty || id == "/" ? nil : id
    }

    public static func reloadWidgets() {
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
    }
}

// MARK: - Paging

/// Splits a fact into pages that fit a widget family without truncation.
/// Uses the fewest pages the budget allows and fills them evenly; prefers to
/// break after a sentence once a page is ~70% full, otherwise breaks between words.
public nonisolated enum FactPager {
    public static func pages(for text: String, budget: Int) -> [String] {
        guard text.count > budget else { return [text] }

        let words = text.split(separator: " ").map(String.init)
        let pageCount = Int((Double(text.count) / Double(budget)).rounded(.up))
        let target = Int((Double(text.count) / Double(pageCount)).rounded(.up))

        var pages: [String] = []
        var page = ""
        for word in words {
            let candidate = page.isEmpty ? word : page + " " + word
            let endsSentence = page.last.map { ".!?".contains($0) } ?? false
            let wouldOverflow = candidate.count > min(budget, target + 12)
            let goodSentenceBreak = endsSentence && page.count >= Int(Double(target) * 0.7)
            if !page.isEmpty && (wouldOverflow || goodSentenceBreak) && pages.count < pageCount - 1 {
                pages.append(page)
                page = word
            } else if !page.isEmpty && candidate.count > budget {
                // Last page would overflow the box: open one more page rather than truncate.
                pages.append(page)
                page = word
            } else {
                page = candidate
            }
        }
        if !page.isEmpty { pages.append(page) }
        return pages
    }
}
