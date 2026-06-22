//
//  HomeView.swift
//  intermezzo
//
//  Created by Raditya Aydin on 15/06/26.
//

import SwiftUI

struct HomeView: View {
    @State private var selectedGenre = "All"
    @State private var rotation = FactRotationService.shared
    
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
        guard !filteredFacts.isEmpty else { return nil }
        let index = rotation.effectiveOffset % filteredFacts.count
        return filteredFacts[index]
    }
    
    private var recentFact: Fact? {
        guard filteredFacts.count > 1 else { return nil }
        let index = (rotation.effectiveOffset + 1) % filteredFacts.count
        return filteredFacts[index]
    }
    
    private var feedFacts: [Fact] {
        let count = filteredFacts.count
        guard count > 3 else { return [] }
        let start = (rotation.effectiveOffset + 2) % count
        return (0..<3).compactMap { i in
            let idx = (start + i) % count
            return filteredFacts[idx]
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
        NavigationStack {
            ZStack {
                DSColors.Background.primary
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // Subtle marker to ensure transitions trigger on rotation
                        Color.clear
                            .frame(height: 0)
                            .id("rotation-trigger-\(rotation.effectiveOffset)")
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
                                .id("hero-\(rotation.effectiveOffset)")
                                .transition(.asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)
                                ))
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
                        GenreComponent(selectedGenre: $selectedGenre, rotationOffset: rotation.effectiveOffset)
                        
                        // Recent Section (All tag only)
                        if selectedGenre == "All", let recent = recentFact {
                            HStack {
                                Text("Latest")
                                    .font(.headline)
                                    .foregroundStyle(DSColors.Text.primary)
                                
                                Spacer()
                                
                                NavigationLink {
                                    AllFactsView()
                                } label: {
                                    Text("More")
                                        .font(.callout.bold())
                                        .foregroundStyle(DSColors.Accent.primary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 18)
                            
                            CardRecentComponent(fact: recent)
                                .padding(.horizontal, 18)
                                .id("recent-\(rotation.effectiveOffset)")
                                .transition(.asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)
                                ))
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
                            .id("feed-\(rotation.effectiveOffset)")
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                            .padding(.horizontal, 18)
                        }
                    }
                    .padding(.vertical, 20)
                }
                .refreshable {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    rotation.advanceRotation(by: 3)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.82), value: selectedGenre)
            .animation(.easeInOut(duration: 0.6), value: rotation.effectiveOffset)
            .onAppear { rotation.startRotating() }
            .onDisappear { rotation.stopRotating() }
            .onChange(of: selectedGenre) { _, _ in
                rotation.resetSession()
            }
        }
    }
}

#Preview {
    HomeView()
        .environment(BookmarkManager.shared)
        .preferredColorScheme(.dark)
}
