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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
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
    
    /// Up to 3 facts after the ones already shown above (hero, and "Latest" on All).
    /// Works for small categories too, and never repeats the hero.
    private var feedFacts: [Fact] {
        let count = filteredFacts.count
        let shownAbove = (selectedGenre == "All" && recentFact != nil) ? 2 : 1
        guard count > shownAbove else { return [] }
        let start = (rotation.effectiveOffset + shownAbove) % count
        return (0..<min(3, count - shownAbove)).map { i in
            filteredFacts[(start + i) % count]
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
                DSBackground()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: DSSpacing.section) {
                        // Subtle marker to ensure transitions trigger on rotation
                        Color.clear
                            .frame(height: 0)
                            .id("rotation-trigger-\(rotation.effectiveOffset)")
                        // Header Section
                        ScreenHeader(eyebrow: greetingText, title: "Intermezzos")
                            .padding(.horizontal, DSSpacing.gutter)
                        
                        // Hero Card
                        if let hero = heroFact {
                            CardHeroComponent(fact: hero)
                                .padding(.horizontal, DSSpacing.gutter)
                                .id("hero-\(rotation.effectiveOffset)")
                                .transition(DSMotion.replace(reduceMotion: reduceMotion))
                        } else {
                            EmptyStateView(
                                systemImage: "doc.text.magnifyingglass",
                                title: "No Facts",
                                message: "No facts found for \(selectedGenre)"
                            )
                            .frame(height: CardHeroComponent.minHeight)
                            .padding(.horizontal, DSSpacing.gutter)
                        }
                        
                        // Genre Section
                        GenreComponent(selectedGenre: $selectedGenre)
                            .padding(.top, -DSSpacing.sm)
                        
                        // Recent Section (All tag only)
                        if selectedGenre == "All", let recent = recentFact {
                            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                            SectionHeader(title: "Latest") {
                                NavigationLink {
                                    AllFactsView()
                                } label: {
                                    HStack(spacing: DSSpacing.xxs) {
                                        Text("More")
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.bold))
                                    }
                                    .font(DSType.action)
                                    .foregroundStyle(DSColors.Accent.primary)
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, DSSpacing.gutter)
                            
                            CardRecentComponent(fact: recent)
                                .padding(.horizontal, DSSpacing.gutter)
                                .id("recent-\(rotation.effectiveOffset)")
                                .transition(DSMotion.replace(reduceMotion: reduceMotion))
                            }
                        }
                        
                        // Feed Section
                        if !feedFacts.isEmpty {
                            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                            SectionHeader(title: "Other Intermezzos")
                                .padding(.horizontal, DSSpacing.gutter)
                            
                            VStack(spacing: DSSpacing.sm) {
                                ForEach(feedFacts) { fact in
                                    Card(fact: fact)
                                }
                            }
                            .id("feed-\(rotation.effectiveOffset)")
                            .transition(DSMotion.replace(reduceMotion: reduceMotion))
                            .padding(.horizontal, DSSpacing.gutter)
                            }
                        }
                    }
                    .padding(.top, DSSpacing.xs)
                    .padding(.bottom, DSSpacing.xl)
                }
                .refreshable {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    rotation.advanceRotation(by: 3)
                }

                TopScrollFade()
            }
            .animation(reduceMotion ? .easeOut(duration: 0.2) : DSMotion.standard, value: selectedGenre)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : DSMotion.swap, value: rotation.effectiveOffset)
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
