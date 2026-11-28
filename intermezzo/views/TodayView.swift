import SwiftUI

/// Today tab: today's fact (identical to the widget), then a little more to read.
/// Content is stable for the day — nothing rotates while someone is reading.
/// Pull to refresh checks for new facts (HIG: refresh = update content).
struct TodayView: View {
    @Binding var path: [Fact]
    @State private var showingAbout = false

    private var facts: [Fact] { FactLoader.shared.facts }

    private var todaysFact: Fact? {
        guard !facts.isEmpty else { return nil }
        return DailyPick.fact(for: Day(.now), in: facts)
    }

    private var moreFromCategory: [Fact] {
        guard let today = todaysFact else { return [] }
        return Array(facts.filter { $0.categoryId == today.categoryId && $0.id != today.id }.prefix(3))
    }

    private var recentlyAdded: [Fact] {
        let shown = Set(([todaysFact].compactMap { $0 } + moreFromCategory).map(\.id))
        return Array(
            facts.filter { !shown.contains($0.id) }
                .sorted { ($0.releaseDay ?? .distantPast) > ($1.releaseDay ?? .distantPast) }
                .prefix(5)
        )
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: DSSpacing.section) {
                    if let today = todaysFact {
                        NavigationLink(value: today) {
                            CardHeroComponent(fact: today)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityHint("Opens the full fact and its sources")
                    } else {
                        ContentUnavailableView("No Facts Yet", systemImage: "text.book.closed",
                                               description: Text("Pull down to check for new facts."))
                    }

                    if let today = todaysFact, !moreFromCategory.isEmpty {
                        section("More from \(today.categoryName)", facts: moreFromCategory)
                    }
                    if !recentlyAdded.isEmpty {
                        section("Recently Added", facts: recentlyAdded)
                    }
                    NavigationLink {
                        PastFactsView()
                    } label: {
                        HStack {
                            Label("Past facts", systemImage: "calendar")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(DSColors.Text.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(DSColors.Text.secondary)
                        }
                        .padding(DSSpacing.md)
                        .frame(maxWidth: .infinity)
                        .dsCard(radius: DSRadius.sm)
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.98))
                }
                .readableWidth()
                .padding(.horizontal, DSSpacing.gutter)
                .padding(.bottom, DSSpacing.xl)
            }
            .background(DSBackground())
            .refreshable {
                await FactLoader.shared.fetchRemoteIfNewer()
            }
            .navigationTitle("Today")
            .navigationSubtitle(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAbout = true
                    } label: {
                        Label("About Intermezzo", systemImage: "info.circle")
                    }
                }
            }
            .sheet(isPresented: $showingAbout) { AboutView() }
            .navigationDestination(for: Fact.self) { FactDetailView(fact: $0) }
        }
    }

    private func section(_ title: String, facts: [Fact]) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            SectionHeader(title: title)
            ForEach(facts) { fact in
                NavigationLink(value: fact) {
                    Card(fact: fact)
                }
                .buttonStyle(PressableButtonStyle(scale: 0.98))
            }
        }
    }
}
