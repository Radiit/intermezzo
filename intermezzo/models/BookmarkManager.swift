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
        }
        saveBookmarks()
    }
}
