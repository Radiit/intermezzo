//
//  CardHeroComponent.swift
//  intermezzo
//
//  Created by Raditya Aydin on 16/06/26.
//

import SwiftUI

struct CardHeroComponent: View {
    let fact: Fact
    @State private var showingSources = false
    
    private var formattedDate: String {
        guard let firstDelivery = fact.deliveredAt.first else { return "" }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: firstDelivery) {
            let displayFormatter = DateFormatter()
            displayFormatter.dateFormat = "MMM d" // e.g. "Apr 2"
            return displayFormatter.string(from: date)
        }
        
        let simpleFormatter = ISO8601DateFormatter()
        if let date = simpleFormatter.date(from: firstDelivery) {
            let displayFormatter = DateFormatter()
            displayFormatter.dateFormat = "MMM d"
            return displayFormatter.string(from: date)
        }
        
        return ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Content Section
            VStack(alignment: .leading, spacing: 8) {
                Text(fact.displayTitle)
                    .font(.caption2.bold())
                    .foregroundColor(DSColors.Text.secondary)
                
                Text(fact.fact)
                    .font(.body.bold())
                    .foregroundColor(DSColors.Text.onAccent)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
            
            // Footer Section
            HStack {
                let sourcesCount = fact.sources?.count ?? 0
                let dateStr = formattedDate
                Text("\(sourcesCount) sources\(dateStr.isEmpty ? "" : " • " + dateStr)")
                    .font(.caption)
                    .foregroundColor(DSColors.Text.onAccent.opacity(0.8))
                
//                Spacer()
//                
//                // Read more label (Static Badge)
//                Text("Read more \(Image(systemName: "arrow.up.forward"))")
//                    .font(.caption.bold())
//                    .foregroundColor(DSColors.Text.onAccent)
//                    .frame(width: 98, height: 24)
//                    .background(DSColors.Accent.primary)
//                    .cornerRadius(12)
//                    .overlay(
//                        RoundedRectangle(cornerRadius: 12)
//                            .stroke(DSColors.Text.onAccent.opacity(0.5), lineWidth: 1)
//                    )
            }
        }
        .padding(.vertical, 38)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 238)
        .background(
            Image("card_bg")
                .resizable()
                .scaledToFill()
        )
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .contentShape(Rectangle())
        .onTapGesture {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            showingSources = true
        }
        .sheet(isPresented: $showingSources) {
            SourcesSheetView(fact: fact)
        }
    }
}

#Preview {
    CardHeroComponent(fact: FactLoader.shared.facts.first ?? .mock)
        .preferredColorScheme(.dark)
}
