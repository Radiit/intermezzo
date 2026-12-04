//
//  intermezzoApp.swift
//  intermezzo
//
//  Created by Raditya Aydin on 15/06/26.
//

import SwiftUI
import StoreKit
import UserNotifications

@main
struct intermezzoApp: App {
    @State private var bookmarkManager = BookmarkManager.shared
    @State private var showSplash = true
    /// Fact opened from the widget (intermezzo://fact/<id>).
    @State private var linkedFact: Fact?
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        // Collections: move this phone over once, then pull in the iCloud copy.
        CollectedFacts.shared.migrateIfNeeded()
        #if DEBUG
        CollectedFacts.shared.applyDebugLaunchArgument()
        #endif
        CollectedFacts.shared.sync()
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if showSplash {
                    SplashScreenView(onFinished: dismissSplash)
                        .transition(.opacity.combined(with: .scale(scale: 1.05)))
                        .zIndex(1)
                }
                RootTabView(linkedFact: $linkedFact, isReady: !showSplash)
                    .environment(bookmarkManager)
            }
            .onOpenURL { url in
                guard let id = WidgetState.factID(from: url) else { return }
                // Opened from a widget tap: the widget is installed and in use.
                WidgetTutorial.markUsed()
                guard let fact = FactLoader.shared.facts.first(where: { $0.id == id }) else { return }
                // A widget tap counts as meeting today's fact.
                CollectedFacts.shared.collectIfToday(fact)
                // Coming from the widget: skip the splash, go straight to the fact.
                dismissSplash()
                linkedFact = fact
            }
            .onAppear {
                // Tapping a daily notification opens that fact.
                NotificationDelegate.shared.handler = { id in
                    guard let fact = FactLoader.shared.facts.first(where: { $0.id == id }) else { return }
                    CollectedFacts.shared.collectIfToday(fact)
                    dismissSplash()
                    linkedFact = fact
                }
                CollectedFacts.shared.collectToday()
                Task { await DailyNotifications.reschedule() }
                // Cold launch: always check (cheap with ETag → 304).
                Task {
                    await FactLoader.shared.fetchRemoteIfNewer()
                }
                // Fallback only: the splash normally dismisses itself when its
                // animation ends (≈2.9 s of rendered frames).
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                    dismissSplash()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                // Returning to foreground: check at most every 6 hours.
                guard newPhase == .active else { return }
                bookmarkManager.reload() // bookmarks toggled from the widget
                CollectedFacts.shared.sync() // collected from the widget or another phone
                FactLoader.shared.refreshReleasedFacts()
                CollectedFacts.shared.collectToday()
                Task {
                    await DailyNotifications.reschedule()
                    await FactLoader.shared.refreshIfStale()
                }
            }
            // New facts.json: a removed fact must not stay in a pending notification.
            .onChange(of: FactLoader.shared.version) {
                Task { await DailyNotifications.reschedule() }
            }
        }
    }

    private func dismissSplash() {
        guard showSplash else { return }
        withAnimation(.easeOut(duration: 0.4)) {
            showSplash = false
        }
    }
}


#Preview {
    RootTabView(linkedFact: .constant(nil))
        .environment(BookmarkManager.shared)
//        .preferredColorScheme(.dark)
}

enum AppTab: Hashable {
    case today, explore, saved, search
}

/// Today · Explore · Saved + the iOS 26 Search tab. On iPad the tab bar adapts
/// to a sidebar. Each tab owns its NavigationStack, so switching tabs keeps place.
struct RootTabView: View {
    @Binding var linkedFact: Fact?
    /// False while the splash covers the app.
    var isReady = true
    @Environment(BookmarkManager.self) private var bookmarkManager
    @Environment(\.requestReview) private var requestReview
    @State private var selection: AppTab = .today
    @State private var todayPath: [Fact] = []

    var body: some View {
        TabView(selection: $selection) {
            Tab("Today", systemImage: "sparkles.rectangle.stack", value: AppTab.today) {
                TodayView(path: $todayPath, isReady: isReady)
            }
            Tab("Explore", systemImage: "square.grid.2x2", value: AppTab.explore) {
                ExploreView()
            }
            Tab("Saved", systemImage: "bookmark", value: AppTab.saved) {
                SavedView()
            }
            Tab(value: AppTab.search, role: .search) {
                SearchView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        #if DEBUG
        .task {
            // Screenshots: -debugTab explore|saved|search, -debugOpenFact <id>, -debugShareCard <id>.
            let d = UserDefaults.standard
            switch d.string(forKey: "debugTab") {
            case "explore": selection = .explore
            case "saved": selection = .saved
            case "search": selection = .search
            default: break
            }
            if let id = d.string(forKey: "debugOpenFact"),
               let fact = FactLoader.shared.facts.first(where: { $0.id == id }) {
                todayPath = [fact]
            }
            if let id = d.string(forKey: "debugShareCard"),
               let fact = FactLoader.shared.facts.first(where: { $0.id == id }),
               let data = ShareCard.pngData(for: fact),
               let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                try? data.write(to: dir.appendingPathComponent("sharecard.png"))
            }
        }
        #endif
        // After the third save: the system rating sheet, a moment after the save settles.
        .onChange(of: bookmarkManager.reviewRequestToken) {
            Task {
                try? await Task.sleep(for: .seconds(1))
                requestReview()
            }
        }
        // Brand tint for tab bar + system controls (AccentColor asset is empty → was system blue).
        .tint(DSColors.Accent.primary)
        // Widget tap (intermezzo://fact/<id>): show that fact on Today, pushed like any other.
        .onChange(of: linkedFact) { _, fact in
            guard let fact else { return }
            selection = .today
            todayPath = [fact]
            linkedFact = nil
        }
    }
}
