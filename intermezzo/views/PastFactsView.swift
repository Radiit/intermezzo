import SwiftUI

/// Facts from earlier days, newest first, grouped by month. Starts on the first day
/// of the person's collection. A day whose fact they missed shows as locked.
struct PastFactsView: View {
    @State private var collection = CollectedFacts.shared

    private var sections: [PastFacts.MonthSection] {
        let today = Day(.now)
        return PastFacts.sections(from: FactLoader.shared.facts, today: today,
                                  since: PastFacts.start(firstDay: collection.firstDay, today: today),
                                  collected: collection.ids)
    }

    var body: some View {
        let sections = sections
        Group {
            if sections.isEmpty {
                ContentUnavailableView(
                    "No Past Facts Yet",
                    systemImage: "calendar",
                    description: Text("Past facts appear here, one a day.")
                )
            } else {
                List {
                    ForEach(sections, id: \.month) { section in
                        Section(section.month.date()?.formatted(.dateTime.month(.wide).year()) ?? section.month.iso) {
                            ForEach(section.facts) { fact in
                                let caption = fact.releaseDay?.date()?.formatted(.dateTime.weekday(.abbreviated).day())
                                if section.locked.contains(fact.id) {
                                    MissedDayRow(fact: fact, dateCaption: caption)
                                } else {
                                    NavigationLink(value: fact) {
                                        FactRow(fact: fact, dateCaption: caption)
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Past Facts")
        .navigationBarTitleDisplayMode(.inline)
        .background(DSColors.Background.primary)
    }
}

/// A day whose fact was not collected: the day and its category, not the fact.
private struct MissedDayRow: View {
    let fact: Fact
    let dateCaption: String?

    var body: some View {
        HStack(alignment: .center, spacing: DSSpacing.sm) {
            ZStack {
                CategorySwatch(color: fact.color)
                    .saturation(0.15)
                    .opacity(0.55)
                Image(systemName: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: DSSpacing.xxs) {
                Text("Missed")
                    .font(DSType.cardFact)
                    .foregroundStyle(DSColors.Text.secondary)
                HStack(spacing: 6) {
                    if let dateCaption { Text(dateCaption).fontWeight(.semibold) }
                    Text(fact.categoryName)
                }
                .font(.footnote)
                .foregroundStyle(DSColors.Text.tertiary)
            }
        }
        .padding(.vertical, DSSpacing.xxs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(dateCaption ?? ""), missed, \(fact.categoryName)")
    }
}
