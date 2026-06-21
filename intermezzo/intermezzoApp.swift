//
//  intermezzoApp.swift
//  intermezzo
//
//  Created by Raditya Aydin on 15/06/26.
//

import SwiftUI

@main
struct intermezzoApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
    }
}

#Preview {
    RootTabView()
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
    }
}

// Simple placeholder for SavedView
struct SavedView: View {
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
            Text("Your Saved Items")
                .foregroundStyle(DSColors.Text.primary)
        }
    }
}
