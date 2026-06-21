//
//  HomeView.swift
//  intermezzo
//
//  Created by Raditya Aydin on 15/06/26.
//

import SwiftUI

struct HomeView: View {
    @State private var selectedGenre = "All"
    
    private var filteredFacts: [Fact] {
        let allFacts = FactLoader.shared.facts
        if selectedGenre == "All" {
            return allFacts
        } else {
            return allFacts.filter { fact in
                fact.categoryId == selectedGenre
            }
        }
    }
    
    private var heroFact: Fact? {
        filteredFacts.first
    }
    
    private var feedFacts: [Fact] {
        if selectedGenre == "All" {
            guard filteredFacts.count > 2 else { return [] }
            return Array(filteredFacts.dropFirst(2).prefix(5))
        } else {
            guard filteredFacts.count > 1 else { return [] }
            return Array(filteredFacts.dropFirst().prefix(5))
        }
    }
    
    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12:
            return "Good Morning"
        case 12..<17:
            return "Good Afternoon"
        default:
            return "Good Evening"
        }
    }
    
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
            
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header Section
                    VStack(alignment: .leading, spacing: 0) {
                        Text(greetingText)
                            .font(.callout.bold())
                            .foregroundStyle(DSColors.Accent.primary)
                        
                        Text("Intermezzos")
                            .font(.largeTitle.bold())
                            .foregroundStyle(DSColors.Text.primary)
                    }
                    .padding(.horizontal, 18)
                    
                    // Hero Card
                    if let hero = heroFact {
                        CardHeroComponent(fact: hero)
                            .padding(.horizontal, 18)
                            .scrollTransition { content, phase in
                                content
                                    .opacity(phase.isIdentity ? 1.0 : 0.8)
                                    .scaleEffect(phase.isIdentity ? 1.0 : 0.96)
                            }
                    } else {
                        ContentUnavailableView(
                            "No Facts",
                            systemImage: "doc.text.magnifyingglass",
                            description: Text("No facts found for \(selectedGenre)")
                        )
                        .frame(height: 238)
                        .padding(.horizontal, 18)
                    }
                    
                    // Genre Section
                    GenreComponent(selectedGenre: $selectedGenre)
                    
                    // Recent Section (All tag only)
                    if selectedGenre == "All", let secondFact = filteredFacts.dropFirst().first {
                        HStack {
                            Text("Latest")
                                .font(.headline)
                                .foregroundStyle(DSColors.Text.primary)
                            
                            Spacer()
                            
                            Button {
                                // Action
                            } label: {
                                Text("More")
                                    .font(.callout.bold())
                                    .foregroundStyle(DSColors.Accent.primary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 18)
                        
                        CardRecentComponent(fact: secondFact)
                            .padding(.horizontal, 18)
                    }
                    
                    // Feed Section
                    if !feedFacts.isEmpty {
                        Text("Other Intermezzos")
                            .font(.headline)
                            .foregroundStyle(DSColors.Text.primary)
                            .padding(.horizontal, 18)
                        
                        VStack(spacing: 16) {
                            ForEach(feedFacts) { fact in
                                Card(fact: fact)
                                    .scrollTransition { content, phase in
                                        content
                                            .opacity(phase.isIdentity ? 1.0 : 0.8)
                                            .scaleEffect(phase.isIdentity ? 1.0 : 0.96)
                                    }
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                }
                .padding(.vertical, 20)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: selectedGenre)
    }
}

#Preview {
    HomeView()
        .environment(BookmarkManager.shared)
        .preferredColorScheme(.dark)
}
