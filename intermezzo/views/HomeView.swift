//
//  HomeView.swift
//  intermezzo
//
//  Created by Raditya Aydin on 15/06/26.
//

import SwiftUI

struct HomeView: View {
    var body: some View {
        ZStack {
            DSColors.Background.primary
                .ignoresSafeArea()
            
            
            VStack(alignment: .leading, spacing: 24) {
                // Header Section
                VStack(alignment: .leading, spacing: 0) {
                    Text("Good Morning")
                        .font(.callout.bold())
                        .foregroundStyle(DSColors.Accent.primary)
                    
                    Text("Intermezzos")
                        .font(.largeTitle.bold())
                        .foregroundStyle(DSColors.Text.primary)
                }
                .padding(.horizontal, 18)
                
                // Hero Card
                CardHeroComponent()
                    .padding(.horizontal, 18)
                
                // Genre Section
                GenreComponent()
                
                HStack {
                    Text("Latest")
                        .font(.headline)
                        .foregroundStyle(DSColors.Text.primary)
                    
                    Spacer()
                    
                    Text("See all")
                        .font(.callout.bold())
                        .foregroundStyle(DSColors.Accent.primary)
                }
                .padding(.horizontal, 18)
                
                ScrollView {
                    // Feed Section
                    VStack(spacing: 16) {
                        Card()
                        Card()
                        Card()
                    }
                    .padding(.horizontal, 18)
                }
            }
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

#Preview {
    HomeView()
        .preferredColorScheme(.dark)
}
