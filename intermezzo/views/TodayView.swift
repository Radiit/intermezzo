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
    /// Day.iso of the last day the collect moment played, so it plays once a day.
    @AppStorage("collectMoment.day") private var momentDay = ""
    /// Day.iso of the last day today's fact was opened like a card from a pack.
    @AppStorage("packReveal.day") private var revealDay = ""
    @State private var revealStage = RevealStage.shared
    @State private var revealedThisLaunch = false
    @State private var debugMenu = DebugMenu.shared
    @State private var showingPast = false
    @State private var showingDebugMenu = false

    private var facts: [Fact] { FactLoader.shared.facts }

    private var todaysFact: Fact? {
        _ = debugMenu.revision // redraw when the debug menu moves the day
        guard !facts.isEmpty else { return nil }
        #if DEBUG
        // Screenshots and previews: launch with `-debugTodayFact <fact id>` to show that fact.
        if let id = UserDefaults.standard.string(forKey: "debugTodayFact"),
           let fact = facts.first(where: { $0.id == id }) { return fact }
        #endif
        return DailyPick.pinnedFact(for: Day.today(), in: facts)
    }

    /// Whether tomorrow's fact has a question, so Today never promises one that isn't coming.
    private var tomorrowHasQuestion: Bool {
        Edition.hasQuestion(on: Day.today().adding(days: 1), in: facts)
    }

    /// Answered today, or nothing to answer: the stage is done and the links may show.
    private var isSettled: Bool {
        guard let today = todaysFact, today.validQuiz != nil else { return true }
        return quizState.answer(for: today) != nil
    }

    /// The collect moment has not played today. It plays the first time today's fact
    /// is seen collected, once the splash is gone and Today is on screen.
    private var momentPending: Bool {
        #if DEBUG
        // Screenshots: `-debugCollectMomentReplay YES` plays it on every launch.
        if UserDefaults.standard.bool(forKey: "debugCollectMomentReplay") { return true }
        #endif
        return momentDay != Day.today().iso
    }

    /// Today's fact is collected but has not been opened as a card today.
    private var revealPending: Bool {
        guard !revealedThisLaunch else { return false }
        #if DEBUG
        // Screenshots: `-debugPackReplay YES` opens the pack on every launch.
        if UserDefaults.standard.bool(forKey: "debugPackReplay") { return true }
        #endif
        return revealDay != Day.today().iso
    }

    /// Time to show the pack: Today is on screen and today's fact has just been collected.
    private var revealReady: Bool {
        guard isReady, path.isEmpty, revealPending, let fact = todaysFact else { return false }
        return collection.contains(fact)
    }

    private var showingReveal: Bool { revealStage.request != nil }

    /// Asks the app to show today's fact as a card from a pack.
    private func openPack() {
        guard revealReady, !showingReveal, let fact = todaysFact,
              let number = collection.number(of: fact) else { return }
        let progress = collection.progress(in: fact)
        revealStage.request = .init(fact: fact, number: number, inCategory: progress.collected,
                                    categoryTotal: progress.total,
                                    kind: completedCardToday && collection.isGold(fact) ? .gold : .today,
                                    autoTap: debugPackAutoTap) {
            revealDay = Day.today().iso
            revealedThisLaunch = true
        }
    }

    private var debugPackAutoTap: Double? {
        #if DEBUG
        let seconds = UserDefaults.standard.double(forKey: "debugPackAutoTap")
        return seconds > 0 ? seconds : nil
        #else
        return nil
        #endif
    }

    /// True when collecting today's fact completed a stamp card.
    private var completedCardToday: Bool {
        _ = debugMenu.revision
        return collection.card.completed(on: Day.today())
    }

    /// "DEBUG · +3 days" while the debug menu has pretend data in place.
    @ViewBuilder
    private var debugPill: some View {
        if DebugMenu.isActive, debugMenu.revision >= 0 {
            let offset = debugMenu.offset
            Text(offset == 0 ? "DEBUG · real date" : "DEBUG · \(offset > 0 ? "+" : "")\(offset) day\(abs(offset) == 1 ? "" : "s")")
                .font(.caption2.weight(.heavy))
                .tracking(0.6)
                .foregroundStyle(DSColors.Status.warning)
                .padding(.horizontal, DSSpacing.xs)
                .padding(.vertical, DSSpacing.xxs)
                .background(DSColors.Status.warningTint, in: Capsule())
        }
    }

    /// The collect card for `fact`, or nil while it is not collected.
    private func moment(for fact: Fact) -> CollectMoment? {
        guard let number = collection.number(of: fact) else { return nil }
        let progress = collection.progress(in: fact)
        var delay = 0.45
        #if DEBUG
        // Screenshots: `-debugCollectMomentDelay 8` holds the "before" numbers for 8 s.
        let debugDelay = UserDefaults.standard.double(forKey: "debugCollectMomentDelay")
        if debugDelay > 0 { delay = debugDelay }
        #endif
        return CollectMoment(fact: fact, number: number, inCategory: progress.collected,
                             categoryTotal: progress.total, pending: momentPending,
                             play: isReady && path.isEmpty && !showingReveal && !revealPending, delay: delay,
                             onPlayed: { momentDay = Day.today().iso })
    }

    /// Collects today's fact unless it waits for its question to be answered.
    private func collectTodaysFact() {
        guard let fact = todaysFact, !CollectedFacts.waitsForAnswer(fact) else { return }
        collection.collect(fact.id)
    }

    @ViewBuilder
    private var stage: some View {
        if let today = todaysFact, let quiz = today.validQuiz {
            TodayQuizStage(fact: today, quiz: quiz, answer: quizState.answer(for: today),
                           moment: moment(for: today),
                           played: quizState.answeredDays, right: quizState.rightCount,
                           onAnswer: { choice in quizState.choose(choice, for: today) },
                           nextHasQuestion: tomorrowHasQuestion)
            .id(today.id)
        } else if let today = todaysFact {
            TodayFactStage(fact: today, moment: moment(for: today), nextHasQuestion: tomorrowHasQuestion)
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
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: DSSpacing.xxl) {
                        debugPill
                        stage
                            .padding(.top, DSSpacing.lg)

                        // The stamp card waits for the question, like the links below.
                        if isSettled, todaysFact != nil {
                            StampCardView(card: collection.card, completedToday: completedCardToday,
                                          rewindsLeft: collection.rewindsLeft)
                                .id(StampCardView.scrollID)
                                .transition(.opacity)
                        }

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
                #if DEBUG
                // Screenshots: `-debugAnswer <choice>` answers today's question 2 s after Today
                // shows, then scrolls to the collect card.
                .task(id: isReady) {
                    guard isReady, UserDefaults.standard.object(forKey: "debugAnswer") != nil,
                          let fact = todaysFact, fact.validQuiz != nil, quizState.answer(for: fact) == nil else { return }
                    try? await Task.sleep(for: .seconds(2))
                    quizState.choose(UserDefaults.standard.integer(forKey: "debugAnswer"), for: fact)
                    try? await Task.sleep(for: .seconds(1.6))
                    withAnimation(.easeInOut(duration: 0.5)) { proxy.scrollTo(CollectMoment.scrollID, anchor: .center) }
                }
                // Screenshots: `-debugScrollStamps 6` scrolls to the stamp card after 6 s.
                .task(id: isReady) {
                    let wait = UserDefaults.standard.double(forKey: "debugScrollStamps")
                    guard isReady, wait > 0 else { return }
                    try? await Task.sleep(for: .seconds(wait))
                    withAnimation(.easeInOut(duration: 0.6)) { proxy.scrollTo(StampCardView.scrollID, anchor: .center) }
                }
                #endif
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
            // Today's fact arrives face down, to be opened like a card from a pack. On a
            // question day it waits a moment, so the tiles flip first.
            .onChange(of: revealReady, initial: true) { _, ready in
                guard ready else { return }
                let wait = todaysFact?.validQuiz == nil ? 0.0 : 1.4
                DispatchQueue.main.asyncAfter(deadline: .now() + wait) { openPack() }
            }
            .sheet(isPresented: $showingWidgetTutorial) { WidgetTutorialSheet() }
            // Coming back from the Home Screen editor: hide the card once the widget is there.
            .task { await refreshInstalledWidgets() }
            // First launch only: once the splash is gone and we know the widget is missing,
            // open the guide by itself. Not when a fact is already open (a notification tap).
            // Waits for today's card to be opened, so the two never stack.
            .onChange(of: isReady && installedWidgets != nil && !revealReady && !showingReveal,
                      initial: true) { _, ready in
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
            // A fact with a question is collected by answering it.
            .onChange(of: todaysFact?.id, initial: true) { _, _ in collectTodaysFact() }
            // The debug menu moved the day or reset today: start today over.
            .onChange(of: debugMenu.revision) { _, _ in
                revealedThisLaunch = false
                collectTodaysFact()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // Answers may have come from the widget or a notification meanwhile.
                quizState.reload()
                collection.reload()
                collectTodaysFact()
                Task { await refreshInstalledWidgets() }
            }
            .navigationDestination(for: Fact.self) { FactDetailView(fact: $0) }
            .navigationDestination(isPresented: $showingPast) { PastFactsView() }
            #if DEBUG
            // Screenshots: `-debugOpenPast YES` opens Past facts once Today shows.
            .task(id: isReady) {
                guard isReady else { return }
                if UserDefaults.standard.bool(forKey: "debugOpenPast") {
                    try? await Task.sleep(for: .seconds(1))
                    showingPast = true
                }
                // Screenshots: `-debugShowMenu YES` opens the debug menu.
                if UserDefaults.standard.bool(forKey: "debugShowMenu") {
                    try? await Task.sleep(for: .seconds(1))
                    showingDebugMenu = true
                }
            }
            .sheet(isPresented: $showingDebugMenu) { DebugMenuView() }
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
