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
//
// Visual language matches the app: category color carried by an ordered-dither
// dot field (template mask, see scripts/icon/make_widget_assets.py), fact set in
// serif, no labels. White text stays ≥ 4.5:1 on both tones for every category hue:
// base = color + 45–60% black, dots = color + 20% black (lightest hue #B8830F → 4.9:1).
struct intermezzoWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                MediumWidgetView(fact: entry.fact)
            case .systemLarge:
                LargeWidgetView(fact: entry.fact)
            default:
                SmallWidgetView(fact: entry.fact)
            }
        }
        .containerBackground(for: .widget) {
            WidgetBackdrop(color: entry.fact.color, family: family)
        }
    }
}

/// Category-tinted base + dithered dot field. In accented/tinted Home Screen
/// modes the system drops the container background, so nothing here carries meaning.
private struct WidgetBackdrop: View {
    let color: Color
    let family: WidgetFamily

    private var maskName: String {
        switch family {
        case .systemMedium: "widget_dither_medium"
        case .systemLarge: "widget_dither_large"
        default: "widget_dither_small"
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [color.mix(with: .black, by: 0.45), color.mix(with: .black, by: 0.6)],
                startPoint: .top,
                endPoint: .bottom
            )
            Image(maskName)
                .renderingMode(.template)
                .resizable()
                .interpolation(.none) // keep dots square when scaled to the device's widget size
                .scaledToFill()
                .foregroundStyle(color.mix(with: .black, by: 0.2))
        }
    }
}

// MARK: - Shared pieces

private enum WidgetType {
    static func fact(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }
    static let meta = Font.system(size: 12, weight: .semibold)
}

/// Brand mark (the mascot's glasses) + optional sources count.
private struct WidgetFooter: View {
    let fact: Fact
    var showSources = true

    var body: some View {
        HStack(alignment: .center) {
            Image("widget_glyph")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(height: 12)
                .foregroundStyle(.white.opacity(0.9))
                .accessibilityLabel("Intermezzos")
            Spacer(minLength: 8)
            if showSources {
                let count = fact.sources?.count ?? 0
                Text(count == 1 ? "1 source" : "\(count) sources")
                    .font(WidgetType.meta)
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
    }
}

// MARK: - Subviews for Different Sizes

struct SmallWidgetView: View {
    var fact: Fact

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(fact.fact)
                .font(WidgetType.fact(15))
                .foregroundStyle(.white)
                .lineSpacing(1)
                .lineLimit(6)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.leading)
                .widgetAccentable()
            Spacer(minLength: 8)
            WidgetFooter(fact: fact, showSources: false)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct MediumWidgetView: View {
    var fact: Fact

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(fact.fact)
                .font(WidgetType.fact(17))
                .foregroundStyle(.white)
                .lineSpacing(2)
                .lineLimit(4)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.leading)
                .widgetAccentable()
            Spacer(minLength: 8)
            WidgetFooter(fact: fact)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct LargeWidgetView: View {
    var fact: Fact

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(fact.fact)
                .font(WidgetType.fact(20))
                .tracking(-0.2)
                .foregroundStyle(.white)
                .lineSpacing(3)
                .lineLimit(9)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.leading)
                .widgetAccentable()
            Spacer(minLength: 12)
            WidgetFooter(fact: fact)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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

