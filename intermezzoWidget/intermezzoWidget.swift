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
    let badge: String
    let title: String
    let content: String
    let sourcesCount: Int
    let detailPoints: [String]
}

// MARK: - Timeline Provider
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> FactEntry {
        FactEntry(
            date: Date(),
            badge: "FACT OF THE DAY",
            title: "CROCODILE CARDIAC SYSTEM",
            content: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
            sourcesCount: 2,
            detailPoints: [
                "Redirects CO₂-rich blood",
                "Bypasses lungs during long dives",
                "Controlled by the Foramen of Panizza"
            ]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (FactEntry) -> ()) {
        let entry = FactEntry(
            date: Date(),
            badge: "FACT OF THE DAY",
            title: "CROCODILE CARDIAC SYSTEM",
            content: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
            sourcesCount: 2,
            detailPoints: [
                "Redirects CO₂-rich blood",
                "Bypasses lungs during long dives",
                "Controlled by the Foramen of Panizza"
            ]
        )
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let entries = [
            FactEntry(
                date: Date(),
                badge: "FACT OF THE DAY",
                title: "CROCODILE CARDIAC SYSTEM",
                content: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
                sourcesCount: 2,
                detailPoints: [
                    "Redirects CO₂-rich blood",
                    "Bypasses lungs during long dives",
                    "Controlled by the Foramen of Panizza"
                ]
            )
        ]
        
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
                    SmallWidgetView(entry: entry)
                case .systemMedium:
                    MediumWidgetView(entry: entry)
                case .systemLarge:
                    LargeWidgetView(entry: entry)
                default:
                    SmallWidgetView(entry: entry)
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
    var entry: FactEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Badge
            Text(entry.badge)
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color(red: 0.42, green: 0.36, blue: 0.91))
                .cornerRadius(6)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                    .lineLimit(1)
                
                Text(entry.content)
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
    var entry: FactEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header
            HStack {
                Text(entry.badge)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(red: 0.42, green: 0.36, blue: 0.91))
                    .cornerRadius(8)
                
                Spacer()
                
                Text("\(entry.sourcesCount) sources")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
            }
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                
                Text(entry.content)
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
    var entry: FactEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                Text(entry.badge)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(red: 0.42, green: 0.36, blue: 0.91))
                    .cornerRadius(8)
                
                Spacer()
                
                Text("\(entry.sourcesCount) sources")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
            }
            
            // Content
            VStack(alignment: .leading, spacing: 6) {
                Text(entry.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.8))
                
                Text(entry.content)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(3)
            }
            
            // Details list
            VStack(alignment: .leading, spacing: 6) {
                Text("KEY POINTS:")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(.white.opacity(0.6))
                
                ForEach(entry.detailPoints, id: \.self) { point in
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
        badge: "FACT OF THE DAY",
        title: "CROCODILE CARDIAC SYSTEM",
        content: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt.",
        sourcesCount: 2,
        detailPoints: []
    )
}

#Preview(as: .systemMedium) {
    intermezzoWidget()
} timeline: {
    FactEntry(
        date: Date(),
        badge: "FACT OF THE DAY",
        title: "CROCODILE CARDIAC SYSTEM",
        content: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
        sourcesCount: 2,
        detailPoints: []
    )
}

#Preview(as: .systemLarge) {
    intermezzoWidget()
} timeline: {
    FactEntry(
        date: Date(),
        badge: "FACT OF THE DAY",
        title: "CROCODILE CARDIAC SYSTEM",
        content: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
        sourcesCount: 2,
        detailPoints: [
            "Redirects CO₂-rich blood",
            "Bypasses lungs during long dives",
            "Controlled by the Foramen of Panizza"
        ]
    )
}
