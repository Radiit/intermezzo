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
    @State private var collection = CollectedFacts.shared
    @State private var showingWidgetTutorial = false
    /// nil until WidgetKit answers; the card stays hidden while we do not know.
    @State private var installedWidgets: Int?
    @AppStorage(WidgetTutorial.dismissedKey) private var tutorialDismissed = false
    @AppStorage(WidgetTutorial.autoShownKey) private var tutorialAutoShown = false

    private var facts: [Fact] { FactLoader.shared.facts }

    private var todaysFact: Fact? {
        guard !facts.isEmpty else { return nil }
        #if DEBUG
        // Screenshots and previews: launch with `-debugTodayFact <fact id>` to show that fact.
        if let id = UserDefaults.standard.string(forKey: "debugTodayFact"),
           let fact = facts.first(where: { $0.id == id }) { return fact }
        #endif
        return DailyPick.pinnedFact(for: Day(.now), in: facts)
    }

    /// Whether tomorrow's fact has a question, so Today never promises one that isn't coming.
    private var tomorrowHasQuestion: Bool {
        Edition.hasQuestion(on: Day(.now).adding(days: 1), in: facts)
    }

    /// Answered today, or nothing to answer: the stage is done and the links may show.
    private var isSettled: Bool {
        guard let today = todaysFact, today.validQuiz != nil else { return true }
        return quizState.answer(for: today) != nil
    }

    @ViewBuilder
    private var stage: some View {
        if let today = todaysFact, let quiz = today.validQuiz {
            TodayQuizStage(fact: today, quiz: quiz, answer: quizState.answer(for: today),
                           collected: collection.count,
                           played: quizState.answeredDays, right: quizState.rightCount,
                           onAnswer: { choice in quizState.choose(choice, for: today) },
                           nextHasQuestion: tomorrowHasQuestion)
            .id(today.id)
        } else if let today = todaysFact {
            TodayFactStage(fact: today, collected: collection.count, nextHasQuestion: tomorrowHasQuestion)
        } else {
            ContentUnavailableView("No Facts Yet", systemImage: "text.book.closed",
                                   description: Text("Pull down to check for new facts."))
        }
    }

    private var quietLinks: some View {
        VStack(alignment: .leading, spacing: 0) {
            if WidgetTutorial.shouldShowCard(installedWidgets: installedWidgets, dismissed: tutorialDismissed) {
                WidgetPromptRow(
                    onOpen: { showingWidgetTutorial = true },
                    onDismiss: { withAnimation(DSMotion.standard) { tutorialDismissed = true } }
                )
                Divider()
            }
            NavigationLink {
                PastFactsView()
            } label: {
                HStack {
                    Label("Past facts", systemImage: "calendar")
                        .font(.subheadline)
                        .foregroundStyle(DSColors.Text.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(DSColors.Text.tertiary)
                }
                .frame(minHeight: 44)
            }
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.xxl) {
                    stage
                        .padding(.top, DSSpacing.lg)

                    // Nothing competes with the question. Once it is answered (or there
                    // is no question today), two quiet links appear.
                    if isSettled {
                        quietLinks
                            .transition(.opacity)
                    }
                }
                .readableWidth()
                .padding(.horizontal, DSSpacing.gutter)
                .padding(.bottom, DSSpacing.xxl)
                // Links wait until the reveal has played (tiles flip, then Mezzo).
                .animation(DSMotion.standard.delay(1.2), value: isSettled)
            }
            .background(DSBackground())
            .refreshable {
                await FactLoader.shared.fetchRemoteIfNewer()
            }
            .navigationTitle("Today")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { Masthead() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAbout = true
                    } label: {
                        Label("About Intermezzos", systemImage: "info.circle")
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
            // Seeing today's fact collects it (also after midnight, when it changes).
            .onChange(of: todaysFact?.id, initial: true) { _, id in
                if let id { collection.collect(id) }
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // Answers may have come from the widget or a notification meanwhile.
                quizState.reload()
                if let id = todaysFact?.id { collection.collect(id) }
                Task { await refreshInstalledWidgets() }
            }
            .navigationDestination(for: Fact.self) { FactDetailView(fact: $0) }
            #if DEBUG
            .navigationDestination(isPresented: .constant(UserDefaults.standard.bool(forKey: "debugPast"))) {
                PastFactsView()
            }
            #endif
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
}
