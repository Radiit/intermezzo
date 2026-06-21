//
//  Card.swift
//  intermezzo
//
//  Created by Raditya Aydin on 16/06/26.
//

import SwiftUI

struct Card: View {
    let fact: Fact
    @State private var showingSources = false

    var body: some View {
        HStack(spacing: 0) {
            // Left Accent Line
            Capsule()
                .fill(fact.color)
                .frame(width: 4)
                .padding(.vertical, 0)
                .padding(.leading, 0)
            
            VStack(alignment: .leading, spacing: 12) {
                // Header
                HStack(spacing: 6) {
                    Circle()
                        .fill(fact.color)
                        .frame(width: 6, height: 6)
                    
                    Text(fact.displayTitle)
                        .font(.caption2.bold())
                        .foregroundStyle(DSColors.Text.secondary)
                }
                
                // Content
                Text(fact.fact)
                    .font(.callout.bold())
                    .foregroundColor(DSColors.Text.primary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                
                // Footer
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
        }
        .frame(maxWidth: .infinity)
        .background(DSColors.Surface.primary)
        .cornerRadius(18)
        .sheet(isPresented: $showingSources) {
            SourcesSheetView(fact: fact)
        }
    }
}

#Preview {
    Card(fact: FactLoader.shared.facts.first ?? .mock)
        .preferredColorScheme(.dark)
        .padding()
}
