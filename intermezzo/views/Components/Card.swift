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
        Button {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            showingSources = true
        } label: {
        VStack(alignment: .leading, spacing: 0) {
            DitherBand(color: fact.color)

            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                Text(fact.fact)
                    .font(DSType.cardFact)
                    .foregroundStyle(DSColors.Text.primary)
                    .lineSpacing(2)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: DSSpacing.xs) {
                    SourceCountPill(count: fact.sources?.count ?? 0)
                    if fact.sourceVerified == false {
                        UnverifiedBadge()
                    }
                    Spacer(minLength: 0)
                    BookmarkButton(fact: fact)
                        .padding(.trailing, -DSSpacing.xxs)
                }
            }
            .padding(.horizontal, DSSpacing.md + DSSpacing.xxs)
            .padding(.top, DSSpacing.xxs)
            .padding(.bottom, DSSpacing.md)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
        .dsCard()
        .contentShape(RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
        }
        // Nested BookmarkButton keeps its own tap; the card body opens sources.
        .buttonStyle(PressableButtonStyle(scale: 0.98))
        .sheet(isPresented: $showingSources) {
            SourcesSheetView(fact: fact)
        }
    }
}

#Preview {
    Card(fact: FactLoader.shared.facts.first ?? .mock)
        .environment(BookmarkManager.shared)
        .preferredColorScheme(.dark)
        .padding()
}
