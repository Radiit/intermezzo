//
//  CardOfTheDay.swift
//  intermezzo
//
//  Created by Raditya Aydin on 20/06/26.
//

import SwiftUI

struct CardRecentComponent: View {
    let fact: Fact
    @Environment(BookmarkManager.self) private var bookmarkManager
    @State private var showingSources = false
    @State private var isAnimating = false

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image("kucing")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 91, height: 84)
                    .clipShape(
                        RoundedRectangle(
                            cornerRadius: 21,
                            style: .continuous
                        )
                    )
                
                VStack(alignment: .leading, spacing: 6) {
                    Text(fact.displayTitle)
                        .font(.caption2.bold())
                        .foregroundStyle(DSColors.Text.secondary)
                        .lineLimit(1)
                    
                    Text(fact.fact)
                        .font(.callout)
                        .foregroundStyle(DSColors.Text.primary)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            
            Divider()
            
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
        .frame(width: 366, height: 179)
        .background(DSColors.Surface.primary)
        .cornerRadius(18)
        .shadow(
            color: Color(.sRGBLinear, white: 0, opacity: 0.15),
            radius: 8,
            x: 0,
            y: 4
        )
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
    CardRecentComponent(fact: FactLoader.shared.facts.first ?? .mock)
        .environment(BookmarkManager.shared)
//        .preferredColorScheme(.dark)
        .padding()
}
