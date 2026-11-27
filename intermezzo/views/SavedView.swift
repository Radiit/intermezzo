//
//  SavedView.swift
//  intermezzo
//
//  Created by Antigravity on 26/06/21.
//

import SwiftUI

struct SavedView: View {
    @Environment(BookmarkManager.self) private var bookmarkManager
    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    private var savedFacts: [Fact] {
        FactLoader.shared.facts.filter { bookmarkManager.isBookmarked($0) }
    }
    
    private var filteredSavedFacts: [Fact] {
        if searchText.isEmpty {
            return savedFacts
        } else {
            return savedFacts.filter { fact in
                fact.fact.localizedCaseInsensitiveContains(searchText) ||
                fact.topic.localizedCaseInsensitiveContains(searchText) ||
                fact.displayTitle.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    var body: some View {
        ZStack {
            DSBackground()
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture {
                    isSearchFocused = false
                }
            
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.lg) {
                    ScreenHeader(eyebrow: "Saved", title: "Bookmarks")
                        .padding(.horizontal, DSSpacing.gutter)
                    
                    // Search Bar (Only show if there are saved items to search)
                    if !savedFacts.isEmpty {
                        DSSearchField(placeholder: "Search saved facts", text: $searchText, isFocused: $isSearchFocused)
                            .padding(.horizontal, DSSpacing.gutter)
                            .transition(DSMotion.listItem(reduceMotion: reduceMotion))
                    }
                    
                    // Content
                    if savedFacts.isEmpty {
                        EmptyStateView(
                            systemImage: "bookmark",
                            title: "No Bookmarks Yet",
                            message: "Tap the bookmark icon on any fact card in Discover to save it here for quick access later."
                        )
                        .padding(.top, DSSpacing.xxl)
                    } else if filteredSavedFacts.isEmpty {
                        EmptyStateView(
                            systemImage: "doc.text.magnifyingglass",
                            title: "No Results Found",
                            message: "We couldn't find any bookmarks matching \"\(searchText)\". Try another query."
                        )
                    } else {
                        VStack(spacing: DSSpacing.sm) {
                            ForEach(filteredSavedFacts) { fact in
                                Card(fact: fact)
                                    .transition(DSMotion.listItem(reduceMotion: reduceMotion))
                            }
                        }
                        .padding(.horizontal, DSSpacing.gutter)
                    }
                }
                .padding(.top, DSSpacing.xs)
                .padding(.bottom, DSSpacing.xl)
                .contentShape(Rectangle())
                .onTapGesture {
                    isSearchFocused = false
                }
            }
            .scrollDismissesKeyboard(.interactively)

            TopScrollFade()
        }
        .animation(DSMotion.standard, value: bookmarkManager.savedIds)
        .animation(DSMotion.standard, value: searchText)
    }
}

#Preview {
    SavedView()
        .environment(BookmarkManager.shared)
        .preferredColorScheme(.dark)
}
