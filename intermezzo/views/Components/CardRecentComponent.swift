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
        Button {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            showingSources = true
        } label: {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            HStack(alignment: .top, spacing: DSSpacing.sm) {
                Image("kucing")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 84, height: 84)
                    // Duotone dither: the shared placeholder photo takes each fact's category color.
                    // Lift the shadows so dark fur becomes dot texture instead of a solid blob.
                    .saturation(0)
                    .contrast(0.85)
                    .brightness(0.22)
                    .ditherDuotone(
                        dark: fact.color.mix(with: .black, by: 0.55),
                        light: fact.color.mix(with: .white, by: 0.72)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: DSRadius.sm, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    Text(fact.fact)
                        .font(DSType.cardFact)
                        .foregroundStyle(DSColors.Text.primary)
                        .lineSpacing(2)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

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
        .padding(DSSpacing.md)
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
    CardRecentComponent(fact: FactLoader.shared.facts.first ?? .mock)
        .environment(BookmarkManager.shared)
        .padding()
}
