//
//  intermezzoApp.swift
//  intermezzo
//
//  Created by Raditya Aydin on 15/06/26.
//

import SwiftUI

@main
struct intermezzoApp: App {
    @State private var bookmarkManager = BookmarkManager.shared
    @State private var showSplash = true
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some Scene {
        WindowGroup {
            ZStack {
                if showSplash {
                    SplashScreenView(onFinished: dismissSplash)
                        .transition(.opacity.combined(with: .scale(scale: 1.05)))
                        .zIndex(1)
                }
                RootTabView()
                    .environment(bookmarkManager)
            }
            .onAppear {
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
                FactLoader.shared.refreshReleasedFacts()
                Task {
                    await FactLoader.shared.refreshIfStale()
                }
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
    RootTabView()
        .environment(BookmarkManager.shared)
//        .preferredColorScheme(.dark)
}

struct RootTabView: View {
    var body: some View {
        TabView {
            // Discover Tab
            Tab("Discover", systemImage: "house") {
                HomeView()
            }
            
            // Saved Tab
            Tab("Saved", systemImage: "bookmark") {
                SavedView()
            }
        }
        // Brand tint for tab bar + system controls (AccentColor asset is empty → was system blue).
        .tint(DSColors.Accent.primary)
    }
}


