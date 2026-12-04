//
//  BookmarkManager.swift
//  intermezzo
//
//  Created by Antigravity on 26/06/21.
//

import Foundation
import Observation

/// Bookmarks live in the App Group (see `WidgetState`) so the widget's bookmark
/// button and the app's Saved tab share one list.
@Observable
public final class BookmarkManager {
    public static let shared = BookmarkManager()
    
    public private(set) var savedIds: Set<String> = []
    /// Bumped when it is time to ask for a rating; the root view reacts to it.
    public private(set) var reviewRequestToken = 0

    private static let saveCountKey = "review.saveCount"
    private static let promptedVersionKey = "review.promptedVersion"
    
    public init() {
        WidgetState.migrateBookmarksIfNeeded()
        loadBookmarks()
    }
    
    private func loadBookmarks() {
        savedIds = WidgetState.bookmarks
    }
    
    /// Picks up changes made from the widget while the app was in the background.
    public func reload() {
        let latest = WidgetState.bookmarks
        if latest != savedIds { savedIds = latest }
    }
    
    private func saveBookmarks() {
        WidgetState.bookmarks = savedIds
        WidgetState.reloadWidgets()
    }
    
    public func isBookmarked(_ fact: Fact) -> Bool {
        savedIds.contains(fact.id)
    }
    
    public func toggleBookmark(_ fact: Fact) {
        if savedIds.contains(fact.id) {
            savedIds.remove(fact.id)
        } else {
            savedIds.insert(fact.id)
            CollectedFacts.shared.collect(fact.id)
            noteSave()
        }
        saveBookmarks()
    }

    /// Counts saves (never unsaves) and asks for a rating after the third,
    /// once per app version.
    private func noteSave() {
        let defaults = UserDefaults.standard
        let count = defaults.integer(forKey: Self.saveCountKey) + 1
        defaults.set(count, forKey: Self.saveCountKey)
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        if ReviewPrompt.shouldPrompt(saveCount: count,
                                     promptedVersion: defaults.string(forKey: Self.promptedVersionKey),
                                     currentVersion: version) {
            defaults.set(version, forKey: Self.promptedVersionKey)
            reviewRequestToken += 1
        }
    }
}
