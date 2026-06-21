//
//  intermezzoWidget.swift
//  intermezzoWidget
//
//  Created by Antigravity on 19/06/26.
//

import WidgetKit
import SwiftUI

// MARK: - Timeline Entry Model
struct FactEntry: TimelineEntry {
    let date: Date
    let fact: Fact
}

// MARK: - Timeline Provider
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> FactEntry {
        let fallback = FactLoader.shared.facts.first ?? Fact(
            id: "crocodile-cardiac-system",
            categoryId: "life-sciences",
            topic: "FACT OF THE DAY",
            fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
            deliveredAt: [],
            count: 2,
            sources: []
        )
        return FactEntry(date: Date(), fact: fallback)
    }

    func getSnapshot(in context: Context, completion: @escaping (FactEntry) -> ()) {
        let fact = FactLoader.shared.facts.first ?? Fact(
            id: "crocodile-cardiac-system",
            categoryId: "life-sciences",
            topic: "FACT OF THE DAY",
            fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
            deliveredAt: [],
            count: 2,
            sources: []
        )
        let entry = FactEntry(date: Date(), fact: fact)
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        var entries: [FactEntry] = []
        let currentDate = Date()
        let facts = FactLoader.shared.facts
        
        if facts.isEmpty {
            let fallback = Fact(
                id: "no-facts-available",
                categoryId: "life-sciences",
                topic: "INFO",
                fact: "No facts loaded in the system.",
                deliveredAt: [],
                count: 0,
                sources: []
            )
            entries.append(FactEntry(date: currentDate, fact: fallback))
        } else {
            // Schedule the next 5 facts, rotating every 1 hour
            for index in 0..<min(facts.count, 5) {
                if let entryDate = Calendar.current.date(byAdding: .hour, value: index, to: currentDate) {
                    entries.append(FactEntry(date: entryDate, fact: facts[index]))
                }
            }
        }
        
        let timeline = Timeline(entries: entries, policy: .atEnd)
        completion(timeline)
    }
}

// MARK: - Widget Entry View
struct intermezzoWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        GeometryReader { geometry in
            VStack {
                switch family {
                case .systemSmall:
                    SmallWidgetView(fact: entry.fact)
                case .systemMedium:
                    MediumWidgetView(fact: entry.fact)
                case .systemLarge:
                    LargeWidgetView(fact: entry.fact)
                default:
                    SmallWidgetView(fact: entry.fact)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .containerBackground(for: .widget) {
            backgroundImage(for: family)
        }
    }
    
    @ViewBuilder
    func backgroundImage(for family: WidgetFamily) -> some View {
        switch family {
        case .systemSmall:
            Image("widget_@1")
                .resizable()
                .scaledToFill()
        case .systemMedium:
            Image("widget_@2")
                .resizable()
                .scaledToFill()
        case .systemLarge:
            Image("widget_@3")
                .resizable()
                .scaledToFill()
        default:
            Image("widget_@1")
                .resizable()
                .scaledToFill()
        }
    }
}

// MARK: - Subviews for Different Sizes

struct SmallWidgetView: View {
    var fact: Fact
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Badge
            Text(fact.displayTopic)
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color(red: 0.42, green: 0.36, blue: 0.91))
                .cornerRadius(6)
                .lineLimit(1)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(fact.displayTitle)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
                
                Text(fact.fact)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)
            }
            
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct MediumWidgetView: View {
    var fact: Fact
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header
            HStack {
                Text(fact.displayTopic)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(red: 0.42, green: 0.36, blue: 0.91))
                    .cornerRadius(8)
                    .lineLimit(1)
                
                Spacer()
                
                let sourcesCount = fact.sources?.count ?? 0
                Text("\(sourcesCount) sources")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
            }
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(fact.displayTitle)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
                
                Text(fact.fact)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct LargeWidgetView: View {
    var fact: Fact
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                Text(fact.displayTopic)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(red: 0.42, green: 0.36, blue: 0.91))
                    .cornerRadius(8)
                    .lineLimit(1)
                
                Spacer()
                
                let sourcesCount = fact.sources?.count ?? 0
                Text("\(sourcesCount) sources")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
            }
            
            // Content
            VStack(alignment: .leading, spacing: 6) {
                Text(fact.displayTitle)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
                
                Text(fact.fact)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(3)
            }
            
            // Details list
            let details = fact.detailPoints
            if !details.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("KEY POINTS:")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white.opacity(0.6))
                    
                    ForEach(details.prefix(3), id: \.self) { point in
                        HStack(alignment: .top, spacing: 6) {
                            Text("•")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color(red: 0.42, green: 0.36, blue: 0.91))
                            Text(point)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.9))
                                .lineLimit(1)
                        }
                    }
                }
            }
            
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - Widget Definition
struct intermezzoWidget: Widget {
    let kind: String = "intermezzoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            intermezzoWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Intermezzo Facts")
        .description("Daily micro-learning widget with fascinating facts.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

// MARK: - Previews
#Preview(as: .systemSmall) {
    intermezzoWidget()
} timeline: {
    FactEntry(
        date: Date(),
        fact: FactLoader.shared.facts.first ?? Fact(
            id: "crocodile-cardiac-system",
            categoryId: "life-sciences",
            topic: "FACT OF THE DAY",
            fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt.",
            deliveredAt: [],
            count: 2,
            sources: []
        )
    )
}

#Preview(as: .systemMedium) {
    intermezzoWidget()
} timeline: {
    FactEntry(
        date: Date(),
        fact: FactLoader.shared.facts.first ?? Fact(
            id: "crocodile-cardiac-system",
            categoryId: "life-sciences",
            topic: "FACT OF THE DAY",
            fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
            deliveredAt: [],
            count: 2,
            sources: []
        )
    )
}

#Preview(as: .systemLarge) {
    intermezzoWidget()
} timeline: {
    FactEntry(
        date: Date(),
        fact: FactLoader.shared.facts.first ?? Fact(
            id: "crocodile-cardiac-system",
            categoryId: "life-sciences",
            topic: "FACT OF THE DAY",
            fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
            deliveredAt: [],
            count: 2,
            sources: [
                FactSource(url: "https://example.com", domain: "example.com", faviconUrl: nil, publicationName: nil, publicationYear: nil),
                FactSource(url: "https://example.org", domain: "example.org", faviconUrl: nil, publicationName: nil, publicationYear: nil)
            ]
        )
    )
}

