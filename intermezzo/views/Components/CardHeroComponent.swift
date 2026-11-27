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

    static let minHeight: CGFloat = 260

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
        Button {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            showingSources = true
        } label: {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    Text(fact.fact)
                        .font(DSType.heroFact)
                        .tracking(DSType.heroTracking)
                        .foregroundStyle(DSColors.Text.onAccent)
                        .lineSpacing(2)
                        .lineLimit(5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                // Footer: glass pills float over the artwork.
                HStack(spacing: DSSpacing.xs) {
                    let sourcesCount = fact.sources?.count ?? 0
                    let dateStr = formattedDate
                    Text("\(sourcesCount) sources\(dateStr.isEmpty ? "" : " · " + dateStr)")
                        .font(DSType.meta)
                        .foregroundStyle(.white)
                        .padding(.horizontal, DSSpacing.sm)
                        .frame(height: 30)
                        .dsGlass(in: Capsule())

                    if fact.sourceVerified == false {
                        Label("Unverified", systemImage: "exclamationmark.triangle.fill")
                            .font(DSType.meta)
                            .foregroundStyle(.white)
                            .padding(.horizontal, DSSpacing.sm)
                            .frame(height: 30)
                            .dsGlass(in: Capsule(), tint: DSColors.Status.warning.opacity(0.6))
                    }
                }
                .environment(\.colorScheme, .dark)
            }
            .padding(DSSpacing.lg)
            .frame(maxWidth: .infinity, minHeight: Self.minHeight, alignment: .leading)
            .background(DitherMesh(color: fact.color))
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DSRadius.lg, style: .continuous)
                    .strokeBorder(.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: fact.color.opacity(0.3), radius: 24, x: 0, y: 12)
        }
        .buttonStyle(PressableButtonStyle())
        .sheet(isPresented: $showingSources) {
            SourcesSheetView(fact: fact)
        }
    }
}

#Preview {
    CardHeroComponent(fact: FactLoader.shared.facts.first ?? .mock)
        .preferredColorScheme(.dark)
}
