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
        let facts = FactStore.released(FactStore.loadBestLocal()?.delivered ?? [])
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let offset = facts.isEmpty ? 0 : (dayOfYear - 1) % facts.count
        let fact = facts.isEmpty
            ? Fact(
                id: "crocodile-cardiac-system",
                categoryId: "life-sciences",
                topic: "FACT OF THE DAY",
                fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
                deliveredAt: [],
                count: 2,
                sources: []
            )
            : facts[offset]
        return FactEntry(date: Date(), fact: fact)
    }

    func getSnapshot(in context: Context, completion: @escaping (FactEntry) -> ()) {
        let facts = FactStore.released(FactStore.loadBestLocal()?.delivered ?? [])
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let offset = facts.isEmpty ? 0 : (dayOfYear - 1) % facts.count
        let fact = facts.isEmpty
            ? Fact(
                id: "crocodile-cardiac-system",
                categoryId: "life-sciences",
                topic: "FACT OF THE DAY",
                fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
                deliveredAt: [],
                count: 2,
                sources: []
            )
            : facts[offset]
        completion(FactEntry(date: Date(), fact: fact))
    }

    /// The widget fetches on its own only when nobody (app or widget) has reached
    /// the remote for this long.
    static let widgetRefreshInterval: TimeInterval = 24 * 60 * 60

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        // Read the App Group file fresh on every timeline request: the widget
        // process outlives reloadAllTimelines(), so a cached singleton would stay stale.
        let local = FactStore.loadBestLocal()

        guard FactStore.isRemoteCheckStale(maxAge: Self.widgetRefreshInterval) else {
            completion(Self.makeTimeline(facts: local?.delivered ?? [], now: Date()))
            return
        }

        nonisolated(unsafe) let completion = completion
        Task {
            var facts = local?.delivered ?? []
            do {
                if case .updated(let fresh) = try await FactStore.fetchRemote(currentVersion: local?.version ?? 0) {
                    facts = fresh.delivered
                }
            } catch {
                print("Widget: fetch error — \(error)")
            }
            completion(Self.makeTimeline(facts: facts, now: Date()))
        }
    }

    private static func makeTimeline(facts allFacts: [Fact], now currentDate: Date) -> Timeline<FactEntry> {
        var entries: [FactEntry] = []
        let facts = FactStore.released(allFacts, at: currentDate)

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
            // Daily rotation: start from a different fact each day
            let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: currentDate) ?? 1
            let offset = (dayOfYear - 1) % facts.count
            // Schedule ALL facts in a full rotation cycle, one every 30 minutes
            for index in 0..<facts.count {
                let factIndex = (offset + index) % facts.count
                if let entryDate = Calendar.current.date(byAdding: .minute, value: index * 30, to: currentDate) {
                    entries.append(FactEntry(date: entryDate, fact: facts[factIndex]))
                }
            }
        }

        // Ask for a new timeline as soon as the next scheduled fact unlocks,
        // if that comes before the end of this rotation.
        let end = entries.last?.date ?? currentDate
        if let next = FactStore.nextRelease(in: allFacts, after: currentDate), next < end {
            return Timeline(entries: entries.filter { $0.date < next }, policy: .after(next))
        }
        return Timeline(entries: entries, policy: .atEnd)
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
        fact: FactStore.released(FactStore.loadBestLocal()?.delivered ?? []).first ?? Fact(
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
        fact: FactStore.released(FactStore.loadBestLocal()?.delivered ?? []).first ?? Fact(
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
        fact: FactStore.released(FactStore.loadBestLocal()?.delivered ?? []).first ?? Fact(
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

