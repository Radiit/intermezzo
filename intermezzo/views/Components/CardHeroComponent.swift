//
//  CardHeroComponent.swift
//  intermezzo
//
//  Created by Raditya Aydin on 16/06/26.
//

import SwiftUI

struct CardHeroComponent: View {
    let fact: Fact

    static let minHeight: CGFloat = 260
    /// Line budgets for the teaser (they scale with Dynamic Type, since they count lines).
    static let hookLines = 3
    static let bodyLines = 3
    static let textOnlyLines = 6

    var body: some View {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                // Hook + body: one clear entry point instead of a uniform wall of text.
                // The hero is a teaser, not the article: it is clamped so one fact never
                // fills the screen (older facts run to ~600 characters). The full text is
                // one tap away in FactDetailView, and VoiceOver reads all of it here.
                let parts = fact.hookAndBody
                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    if let hook = parts.hook {
                        Text(hook)
                            .font(.system(.title, design: .serif, weight: .bold))
                            .tracking(-0.5)
                            .foregroundStyle(.white)
                            .lineLimit(Self.hookLines)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(parts.body)
                        .font(parts.hook == nil ? DSType.heroFact : .system(.body, design: .serif))
                        .foregroundStyle(.white.opacity(parts.hook == nil ? 1 : 0.82))
                        .lineSpacing(4)
                        .lineLimit(parts.hook == nil ? Self.textOnlyLines : Self.bodyLines)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(fact.fact)

                Spacer(minLength: 0)

                // Footer: glass pills float over the artwork.
                HStack(spacing: DSSpacing.xs) {
                    // No date here: on "Today" a past date reads as a contradiction.
                    let sourcesCount = fact.sources?.count ?? 0
                    let checked = fact.sourceVerified == true
                    HStack(spacing: 4) {
                        if checked {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .accessibilityHidden(true)
                        }
                        Label(sourcesCount == 1 ? "1 source" : "\(sourcesCount) sources",
                              systemImage: "chevron.right")
                            .labelStyle(TrailingIconLabelStyle())
                    }
                    .font(DSType.meta)
                    .foregroundStyle(.white)
                    .padding(.horizontal, DSSpacing.sm)
                    .frame(height: 30)
                    .dsGlass(in: Capsule())
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(checked
                        ? "\(sourcesCount) sources, checked against the source"
                        : "\(sourcesCount) sources")

                    if fact.sourceVerified == false {
                        Label("Unverified", systemImage: "exclamationmark.triangle.fill")
                            .font(DSType.meta)
                            .foregroundStyle(.white)
                            .padding(.horizontal, DSSpacing.sm)
                            .frame(height: 30)
                            .dsGlass(in: Capsule(), tint: DSColors.Status.warning.opacity(0.6))
                    }
                    Spacer(minLength: 0)
                    BookmarkButton(fact: fact)
                        .padding(.trailing, -DSSpacing.xxs)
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
            .shadow(color: .black.opacity(0.12), radius: 16, x: 0, y: 8)
        .factContextMenu(fact)
    }
}

#Preview {
    CardHeroComponent(fact: FactLoader.shared.facts.first ?? .mock)
        .environment(BookmarkManager.shared)
        .preferredColorScheme(.dark)
}

/// "2 sources ›" — text first, icon after.
struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon.imageScale(.small)
        }
    }
}
