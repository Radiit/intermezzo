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
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
                .onTapGesture {
                    isSearchFocused = false
                }
            
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header Section
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Saved")
                            .font(.callout.bold())
                            .foregroundStyle(DSColors.Accent.primary)
                        
                        Text("Bookmarks")
                            .font(.largeTitle.bold())
                            .foregroundStyle(DSColors.Text.primary)
                    }
                    .padding(.horizontal, 18)
                    
                    // Search Bar (Only show if there are saved items to search)
                    if !savedFacts.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.subheadline)
                                .foregroundColor(DSColors.Text.secondary)
                            
                            TextField("Search saved facts...", text: $searchText)
                                .textFieldStyle(.plain)
                                .font(.subheadline)
                                .foregroundStyle(DSColors.Text.primary)
                                .focused($isSearchFocused)
                            
                            if !searchText.isEmpty {
                                Button {
                                    searchText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(DSColors.Text.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(DSColors.Surface.primary)
                        .cornerRadius(12)
                        .padding(.horizontal, 18)
                        .transition(.opacity.combined(with: .scale))
                    }
                    
                    // Content
                    if savedFacts.isEmpty {
                        emptyStateView
                    } else if filteredSavedFacts.isEmpty {
                        noResultsView
                    } else {
                        VStack(spacing: 16) {
                            ForEach(filteredSavedFacts) { fact in
                                Card(fact: fact)
                                    .scrollTransition { content, phase in
                                        content
                                            .opacity(phase.isIdentity ? 1.0 : 0.8)
                                            .scaleEffect(phase.isIdentity ? 1.0 : 0.96)
                                    }
                                    .transition(.asymmetric(
                                        insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .scale.combined(with: .opacity)
                                    ))
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                }
                .padding(.vertical, 20)
                .contentShape(Rectangle())
                .onTapGesture {
                    isSearchFocused = false
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: bookmarkManager.savedIds)
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: searchText)
    }
    
    // MARK: - Subviews
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(DSColors.Surface.secondary)
                    .frame(width: 80, height: 80)
                Image(systemName: "bookmark")
                    .font(.system(size: 30))
                    .foregroundStyle(DSColors.Text.secondary)
            }
            .padding(.top, 40)
            
            Text("No Bookmarks Yet")
                .font(.headline)
                .foregroundStyle(DSColors.Text.primary)
            
            Text("Tap the bookmark icon on any fact card in Discover to save it here for quick access later.")
                .font(.subheadline)
                .foregroundStyle(DSColors.Text.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
    
    private var noResultsView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(DSColors.Surface.secondary)
                    .frame(width: 80, height: 80)
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 30))
                    .foregroundStyle(DSColors.Text.secondary)
            }
            .padding(.top, 40)
            
            Text("No Results Found")
                .font(.headline)
                .foregroundStyle(DSColors.Text.primary)
            
            Text("We couldn't find any bookmarks matching \"\(searchText)\". Try another query.")
                .font(.subheadline)
                .foregroundStyle(DSColors.Text.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

#Preview {
    SavedView()
        .environment(BookmarkManager.shared)
        .preferredColorScheme(.dark)
}
