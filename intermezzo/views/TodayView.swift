import SwiftUI

/// Today tab: today's fact (identical to the widget), then a little more to read.
/// Content is stable for the day — nothing rotates while someone is reading.
/// Pull to refresh checks for new facts (HIG: refresh = update content).
struct TodayView: View {
    @Binding var path: [Fact]
    /// False while the splash is on screen: the first-run guide waits for it.
    var isReady = true
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAbout = false
    @State private var quizState = QuizState.shared
    @State private var showingWidgetTutorial = false
    /// nil until WidgetKit answers; the card stays hidden while we do not know.
    @State private var installedWidgets: Int?
    @AppStorage(WidgetTutorial.dismissedKey) private var tutorialDismissed = false
    @AppStorage(WidgetTutorial.autoShownKey) private var tutorialAutoShown = false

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
                    if let today = todaysFact, let quiz = today.validQuiz {
                        // Guess first: the question, then the reveal, then the sourced fact.
                        if let answer = quizState.answer(for: today) {
                            NavigationLink(value: today) {
                                RevealCard(fact: today, quiz: quiz, answer: answer,
                                           answeredDays: quizState.answeredDays)
                            }
                            .buttonStyle(PressableButtonStyle())
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                        } else {
                            QuizCard(fact: today, quiz: quiz) { choice in
                                withAnimation(DSMotion.standard) { quizState.choose(choice, for: today) }
                            }
                            .transition(.opacity)
                        }
                    } else if let today = todaysFact {
                        NavigationLink(value: today) {
                            CardHeroComponent(fact: today)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityHint("Opens the full fact and its sources")
                    } else {
                        ContentUnavailableView("No Facts Yet", systemImage: "text.book.closed",
                                               description: Text("Pull down to check for new facts."))
                    }

                    if WidgetTutorial.shouldShowCard(installedWidgets: installedWidgets, dismissed: tutorialDismissed) {
                        WidgetTutorialCard(
                            onOpen: { showingWidgetTutorial = true },
                            onDismiss: { withAnimation(DSMotion.standard) { tutorialDismissed = true } }
                        )
                        .transition(.opacity)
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
            .sheet(isPresented: $showingWidgetTutorial) { WidgetTutorialSheet() }
            // Coming back from the Home Screen editor: hide the card once the widget is there.
            .task { await refreshInstalledWidgets() }
            // First launch only: once the splash is gone and we know the widget is missing,
            // open the guide by itself. Not when a fact is already open (a notification tap).
            .onChange(of: isReady && installedWidgets != nil, initial: true) { _, ready in
                guard ready,
                      WidgetTutorial.shouldAutoPresent(installedWidgets: installedWidgets,
                                                       dismissed: tutorialDismissed,
                                                       alreadyShown: tutorialAutoShown),
                      path.isEmpty else { return }
                tutorialAutoShown = true
                Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    showingWidgetTutorial = true
                }
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // Answers may have come from the widget or a notification meanwhile.
                quizState.reload()
                Task { await refreshInstalledWidgets() }
            }
            .navigationDestination(for: Fact.self) { FactDetailView(fact: $0) }
        }
    }

    /// Asks WidgetKit, and finishes the tutorial for good once a widget exists.
    private func refreshInstalledWidgets() async {
        let count = await WidgetTutorial.installedCount()
        installedWidgets = count
        if WidgetTutorial.hasUsedWidget(installedWidgets: count) {
            WidgetTutorial.markUsed()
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
