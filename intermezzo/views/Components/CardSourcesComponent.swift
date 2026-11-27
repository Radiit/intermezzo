//
//  Card.swift
//  intermezzo
//
//  Created by Raditya Aydin on 16/06/26.
//

import SwiftUI

struct CardSourcesComponent: View {
    let fact: Fact
    
    var body: some View {
        VStack(spacing: DSSpacing.xs) {
            if let sources = fact.sources, !sources.isEmpty {
                ForEach(sources, id: \.self) { source in
                    if let url = URL(string: source.url) {
                        Link(destination: url) {
                            sourceCard(source: source)
                        }
                        .buttonStyle(PressableButtonStyle())
                    } else {
                        sourceCard(source: source)
                    }
                }
            } else {
                noSourcesCard
            }
        }
    }

    @ViewBuilder
    private func sourceCard(source: FactSource) -> some View {
        HStack(alignment: .center, spacing: 12) {
            // Source Favicon
            ZStack {
                DSColors.Surface.secondary
                
                if let faviconStr = source.faviconUrl, let url = URL(string: faviconStr) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        default:
                            Image(systemName: "globe")
                                .font(.system(size: 14))
                                .foregroundStyle(DSColors.Text.secondary)
                        }
                    }
                } else {
                    Image(systemName: "globe")
                        .font(.system(size: 14))
                        .foregroundStyle(DSColors.Text.secondary)
                }
            }
            .frame(width: 32, height: 32)
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.xs, style: .continuous))
            .padding(.leading, DSSpacing.md)
            
            // Text Details
            VStack(alignment: .leading, spacing: 2) {
                let domainName = cleanSourceName(for: source)
                let hasPubName = source.publicationName != nil && !source.publicationName!.isEmpty
                let boldText = hasPubName ? source.publicationName! : domainName
                
                let sourceYear = source.publicationYear ?? ""
                let hasYear = !sourceYear.isEmpty
                let bottomText = hasPubName ? (hasYear ? "\(domainName) • \(sourceYear)" : domainName) : (hasYear ? sourceYear : "")
                
                Text(boldText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DSColors.Text.primary)
                    .lineLimit(1)
                
                if !bottomText.isEmpty {
                    Text(bottomText)
                        .font(.footnote)
                        .foregroundStyle(DSColors.Text.secondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            // Link Indicator Icon
            if !source.url.isEmpty {
                ZStack {
                    Circle()
                        .fill(DSColors.Accent.tint)
                        .frame(width: 32, height: 32)
                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DSColors.Accent.primary)
                }
                .padding(.trailing, DSSpacing.md)
                .accessibilityHidden(true)
            }
        }
        .padding(.vertical, DSSpacing.sm)
        .frame(maxWidth: .infinity)
        .dsCard(radius: DSRadius.sm)
    }
    
    @ViewBuilder
    private var noSourcesCard: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                DSColors.Surface.secondary
                Image(systemName: "globe")
                    .font(.system(size: 14))
                    .foregroundStyle(DSColors.Text.secondary)
            }
            .frame(width: 32, height: 32)
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.xs, style: .continuous))
            .padding(.leading, DSSpacing.md)
            
            Text("No sources available")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DSColors.Text.secondary)
            
            Spacer()
        }
        .padding(.vertical, DSSpacing.sm)
        .frame(maxWidth: .infinity)
        .dsCard(radius: DSRadius.sm)
    }
    
    private func cleanSourceName(for source: FactSource) -> String {
        if !source.domain.isEmpty {
            let dom = source.domain
            if dom.hasPrefix("www.") {
                return String(dom.dropFirst(4))
            }
            return dom
        }
        if let host = URL(string: source.url)?.host {
            if host.hasPrefix("www.") {
                return String(host.dropFirst(4))
            }
            return host
        }
        return "Source"
    }
}

#Preview {
    CardSourcesComponent(fact: FactLoader.shared.facts.first ?? .mock)
//        .preferredColorScheme(.dark)
        .padding()
}

struct SourcesSheetView: View {
    let fact: Fact
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.section) {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        Text(fact.fact)
                            .font(DSType.body)
                            .foregroundStyle(DSColors.Text.primary)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        SectionHeader(title: "Sources")
                        CardSourcesComponent(fact: fact)
                    }
                }
                .padding(.horizontal, DSSpacing.gutter)
                .padding(.top, DSSpacing.md)
                .padding(.bottom, DSSpacing.xl)
            }
            // No custom background: iOS 26 renders the partial-height sheet as glass,
            // which keeps the presenting screen visible behind it.
            .navigationTitle(fact.displayTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
