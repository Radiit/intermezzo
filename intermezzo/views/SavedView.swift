//
//  SavedView.swift
//  intermezzo
//

import SwiftUI

/// Saved tab: native list of bookmarks. Swipe to remove, search within Saved,
/// standard empty states (ContentUnavailableView).
struct SavedView: View {
    @Environment(BookmarkManager.self) private var bookmarkManager
    @State private var searchText = ""

    private var savedFacts: [Fact] {
        FactLoader.shared.facts.filter { bookmarkManager.isBookmarked($0) }
    }

    private var results: [Fact] {
        guard !searchText.isEmpty else { return savedFacts }
        return savedFacts.filter { $0.matches(searchText) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if savedFacts.isEmpty {
                    ContentUnavailableView {
                        Label("No Saved Facts", systemImage: "bookmark")
                    } description: {
                        Text("Tap the bookmark on any fact — here or on the widget — to keep it.")
                    }
                } else {
                    List {
                        ForEach(results) { fact in
                            NavigationLink(value: fact) {
                                FactRow(fact: fact)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    withAnimation { bookmarkManager.toggleBookmark(fact) }
                                } label: {
                                    Label("Remove", systemImage: "bookmark.slash")
                                }
                            }
                            .factContextMenu(fact)
                        }
                    }
                    .listStyle(.plain)
                    .overlay {
                        if results.isEmpty {
                            ContentUnavailableView.search(text: searchText)
                        }
                    }
                    .searchable(text: $searchText, prompt: "Search Saved")
                }
            }
            .navigationTitle("Saved")
            .navigationDestination(for: Fact.self) { FactDetailView(fact: $0) }
        }
    }
}

extension Fact {
    @MainActor func matches(_ query: String) -> Bool {
        fact.localizedCaseInsensitiveContains(query)
            || topic.localizedCaseInsensitiveContains(query)
            || categoryName.localizedCaseInsensitiveContains(query)
    }
}

#Preview {
    SavedView()
        .environment(BookmarkManager.shared)
}
