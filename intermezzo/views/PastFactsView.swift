import SwiftUI

/// Facts from earlier days, newest first, grouped by month.
struct PastFactsView: View {
    private var sections: [PastFacts.MonthSection] {
        PastFacts.sections(from: FactLoader.shared.facts, today: Day(.now))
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
                                NavigationLink(value: fact) {
                                    FactRow(fact: fact, dateCaption: fact.releaseDay?.date()?
                                        .formatted(.dateTime.weekday(.abbreviated).day()))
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
