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
    
    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(bookmarkManager)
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
    }
}


