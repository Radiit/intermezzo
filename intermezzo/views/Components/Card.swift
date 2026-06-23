//
//  Card.swift
//  intermezzo
//
//  Created by Raditya Aydin on 16/06/26.
//

import SwiftUI

struct Card: View {
    let fact: Fact
    @Environment(BookmarkManager.self) private var bookmarkManager
    @State private var showingSources = false
    @State private var isAnimating = false

    var body: some View {
        HStack(spacing: 0) {
            // Left Accent Line
            Capsule()
                .fill(fact.color)
                .frame(width: 4)
                .padding(.vertical, 0)
                .padding(.leading, 0)
            
            VStack(alignment: .leading, spacing: 12) {
                // Header
                HStack(spacing: 6) {
                    Circle()
                        .fill(fact.color)
                        .frame(width: 6, height: 6)
                    
                    Text(fact.displayTitle)
                        .font(.caption2.bold())
                        .foregroundStyle(DSColors.Text.secondary)
                }
                
                // Content
                Text(fact.fact)
                    .font(.callout.bold())
                    .foregroundColor(DSColors.Text.primary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                
                // Footer
                HStack {
                    // Sources Label (Static Badge)
                    let sourcesCount = fact.sources?.count ?? 0
                    Label("\(sourcesCount) sources", systemImage: "books.vertical")
                        .font(.caption2.bold())
                        .foregroundColor(DSColors.Text.secondary)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(DSColors.Surface.secondary)
                        .clipShape(Capsule())
                    
                    // Unverified source badge
                    if fact.sourceVerified == false {
                        Label("Unverified", systemImage: "exclamationmark.triangle")
                            .font(.caption2.bold())
                            .foregroundColor(DSColors.Status.warning)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(DSColors.Status.warningTint)
                            .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    // Action Buttons
                    HStack(spacing: 8) {
                        let isBookmarked = bookmarkManager.isBookmarked(fact)
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            bookmarkManager.toggleBookmark(fact)
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                                isAnimating = true
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                isAnimating = false
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(isBookmarked ? DSColors.Accent.tint : DSColors.Surface.secondary)
                                    .frame(width: 28, height: 28)
                                Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                                    .font(.caption2)
                                    .foregroundColor(isBookmarked ? DSColors.Accent.primary : DSColors.Text.primary)
                            }
                        }
                        .scaleEffect(isAnimating ? 1.3 : 1.0)
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity)
        .background(DSColors.Surface.primary)
        .cornerRadius(18)
        .contentShape(Rectangle())
        .onTapGesture {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            showingSources = true
        }
        .sheet(isPresented: $showingSources) {
            SourcesSheetView(fact: fact)
        }
    }
}

#Preview {
    Card(fact: FactLoader.shared.facts.first ?? .mock)
        .environment(BookmarkManager.shared)
        .preferredColorScheme(.dark)
        .padding()
}
