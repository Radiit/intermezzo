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
        VStack(spacing: 12) {
            if let sources = fact.sources, !sources.isEmpty {
                ForEach(sources, id: \.self) { source in
                    if let url = URL(string: source.url) {
                        Link(destination: url) {
                            sourceCard(source: source)
                        }
                        .buttonStyle(.plain)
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
                Color(UIColor.systemGray6)
                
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
                                .foregroundColor(DSColors.Text.secondary)
                        }
                    }
                } else {
                    Image(systemName: "globe")
                        .font(.system(size: 14))
                        .foregroundColor(DSColors.Text.secondary)
                }
            }
            .frame(width: 28, height: 28)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .padding(.leading, 16)
            
            // Text Details
            VStack(alignment: .leading, spacing: 2) {
                let domainName = cleanSourceName(for: source)
                let hasPubName = source.publicationName != nil && !source.publicationName!.isEmpty
                let boldText = hasPubName ? source.publicationName! : domainName
                
                let sourceYear = source.publicationYear ?? ""
                let hasYear = !sourceYear.isEmpty
                let bottomText = hasPubName ? (hasYear ? "\(domainName) • \(sourceYear)" : domainName) : (hasYear ? sourceYear : "")
                
                Text(boldText)
                    .font(.caption.bold())
                    .foregroundStyle(DSColors.Text.primary)
                    .lineLimit(1)
                
                if !bottomText.isEmpty {
                    Text(bottomText)
                        .font(.caption2)
                        .foregroundColor(DSColors.Text.secondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            // Link Indicator Icon
            if !source.url.isEmpty {
                ZStack {
                    Circle()
                        .fill(DSColors.Surface.secondary)
                        .frame(width: 28, height: 28)
                    Image(systemName: "arrow.up.right")
                        .font(.caption2.bold())
                        .foregroundColor(DSColors.Text.primary)
                }
                .padding(.trailing, 16)
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(DSColors.Surface.primary)
        .cornerRadius(18)
    }
    
    @ViewBuilder
    private var noSourcesCard: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Color(UIColor.systemGray6)
                Image(systemName: "globe")
                    .font(.system(size: 14))
                    .foregroundColor(DSColors.Text.secondary)
            }
            .frame(width: 28, height: 28)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .padding(.leading, 16)
            
            Text("No sources available")
                .font(.caption.bold())
                .foregroundStyle(DSColors.Text.secondary)
            
            Spacer()
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(DSColors.Surface.primary)
        .cornerRadius(18)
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
                VStack(alignment: .leading, spacing: 20) {
                    Text(fact.fact)
                        .font(.body)
                        .foregroundColor(DSColors.Text.secondary)
                        .padding(.horizontal)
                        .padding(.top, 16)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Sources")
                            .font(.headline)
                            .foregroundColor(DSColors.Text.primary)
                            .padding(.horizontal)
                        
                        CardSourcesComponent(fact: fact)
                            .padding(.horizontal)
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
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
