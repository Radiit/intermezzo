//
//  CardHeroComponent.swift
//  intermezzo
//
//  Created by Raditya Aydin on 16/06/26.
//

import SwiftUI

struct CardHeroComponent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Badge: FACT OF THE DAY
            Text("FACT OF THE DAY")
                .font(.caption2.bold())
                .foregroundColor(DSColors.Text.onAccent)
                .frame(width: 116, height: 21)
                .background(DSColors.Accent.primary)
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(DSColors.Text.onAccent.opacity(0.5), lineWidth: 0.7)
                )
            
            // Content Section
            VStack(alignment: .leading, spacing: 8) {
                Text("CROCODILE CARDIAC SYSTEM")
                    .font(.caption2.bold())
                    .foregroundColor(DSColors.Text.secondary)
                
                Text("Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely - redirecting CO₂- rich")
                    .font(.body.bold())
                    .foregroundColor(DSColors.Text.onAccent)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
            
            // Footer Section
            HStack {
                Text("2 sources • Apr 2")
                    .font(.caption)
                    .foregroundColor(DSColors.Text.onAccent.opacity(0.8))
                
                Spacer()
                
                Text("Read more \(Image(systemName: "arrow.up.forward"))")
                    .font(.caption.bold())
                    .foregroundColor(DSColors.Text.onAccent)
                    .frame(width: 98, height: 24)
                    .background(DSColors.Accent.primary)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(DSColors.Text.onAccent.opacity(0.5), lineWidth: 1)
                    )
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
    }
}

#Preview {
    CardHeroComponent()
        .preferredColorScheme(.dark)
}
