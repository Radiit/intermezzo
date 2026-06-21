//
//  CardOfTheDay.swift
//  intermezzo
//
//  Created by Raditya Aydin on 20/06/26.
//

import SwiftUI

struct CardRecentComponent: View {
    let fact: Fact
    @State private var showingSources = false

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image("kucing")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 91, height: 84)
                    .clipShape(
                        RoundedRectangle(
                            cornerRadius: 21,
                            style: .continuous
                        )
                    )
                
                VStack(alignment: .leading, spacing: 6) {
                    Text(fact.displayTitle)
                        .font(.caption2.bold())
                        .foregroundStyle(DSColors.Text.secondary)
                        .lineLimit(1)
                    
                    Text(fact.fact)
                        .font(.callout)
                        .foregroundStyle(DSColors.Text.primary)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            
            Divider()
            
            HStack {
                // Sources Label
                let sourcesCount = fact.sources?.count ?? 0
                Button {
                    showingSources = true
                } label: {
                    Label("\(sourcesCount) sources", systemImage: "books.vertical")
                        .font(.caption2.bold())
                        .foregroundColor(DSColors.Text.secondary)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(DSColors.Surface.secondary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                // Action Buttons
                HStack(spacing: 8) {
                    Button {} label: {
                        ZStack {
                            Circle()
                                .fill(DSColors.Surface.secondary)
                                .frame(width: 28, height: 28)
                            Image(systemName: "bookmark")
                                .font(.caption2)
                                .foregroundColor(DSColors.Text.primary)
                        }
                    }
                    
                    Button {
                        showingSources = true
                    } label: {
                        ZStack {
                            Circle()
                                .fill(DSColors.Surface.secondary)
                                .frame(width: 28, height: 28)
                            Image(systemName: "arrow.up.right")
                                .font(.caption2.bold())
                                .foregroundColor(DSColors.Text.primary)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 366, height: 179)
        .background(DSColors.Surface.primary)
        .cornerRadius(18)
        .shadow(
            color: Color(.sRGBLinear, white: 0, opacity: 0.15),
            radius: 8,
            x: 0,
            y: 4
        )
        .sheet(isPresented: $showingSources) {
            SourcesSheetView(fact: fact)
        }
    }
}

#Preview {
    CardRecentComponent(fact: FactLoader.shared.facts.first ?? .mock)
//        .preferredColorScheme(.dark)
        .padding()
}
