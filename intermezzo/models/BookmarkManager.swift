//
//  BookmarkManager.swift
//  intermezzo
//
//  Created by Antigravity on 26/06/21.
//

import Foundation
import Observation

@Observable
public final class BookmarkManager {
    public static let shared = BookmarkManager()
    
    public private(set) var savedIds: Set<String> = []
    private let defaultsKey = "intermezzo.saved_fact_ids"
    
    public init() {
        loadBookmarks()
    }
    
    private func loadBookmarks() {
        if let array = UserDefaults.standard.stringArray(forKey: defaultsKey) {
            savedIds = Set(array)
        }
    }
    
    private func saveBookmarks() {
        UserDefaults.standard.set(Array(savedIds), forKey: defaultsKey)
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
