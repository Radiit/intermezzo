import SwiftUI

/// Facts from earlier days, newest first, grouped by month. Starts on the first day
/// of the person's collection. A day whose fact they missed shows as locked; with a
/// rewind (earned by completing a stamp card) it can be opened like a pack.
struct PastFactsView: View {
    @State private var collection = CollectedFacts.shared
    @State private var revealStage = RevealStage.shared
    @State private var debugMenu = DebugMenu.shared
    /// The missed fact waiting for "Use a rewind?".
    @State private var asking: Fact?

    private var sections: [PastFacts.MonthSection] {
        _ = debugMenu.revision
        let today = Day.today()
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
                                    MissedDayRow(fact: fact, dateCaption: caption,
                                                 canRewind: collection.rewindsLeft > 0) { asking = fact }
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
        .safeAreaInset(edge: .top) {
            if collection.rewindsLeft > 0 {
                Label(collection.rewindsLeft == 1 ? "1 rewind left · tap Rewind on a missed day"
                                                  : "\(collection.rewindsLeft) rewinds left · tap Rewind on a missed day",
                      systemImage: "clock.arrow.circlepath")
                    .font(DSType.meta)
                    .foregroundStyle(DSColors.Gold.onTint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DSSpacing.xs)
                    .background(DSColors.Gold.tint)
            }
        }
        .confirmationDialog(asking.flatMap { $0.releaseDay }.map { "Use a rewind on \(PackReveal.dayText($0))?" } ?? "",
                            isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                            titleVisibility: .visible, presenting: asking) { fact in
            Button("Use a rewind") { rewind(fact) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("That day's fact joins your collection.")
        }
        #if DEBUG
        // Screenshots: `-debugRewindAuto 3` asks to rewind the newest missed day after 3 s,
        // then uses the rewind 2 s later.
        .task {
            let wait = UserDefaults.standard.double(forKey: "debugRewindAuto")
            guard wait > 0, collection.rewindsLeft > 0,
                  let fact = sections.lazy.flatMap({ s in s.facts.filter { s.locked.contains($0.id) } }).first
            else { return }
            try? await Task.sleep(for: .seconds(wait))
            asking = fact
            try? await Task.sleep(for: .seconds(2))
            rewind(fact)
        }
        #endif
        .navigationTitle("Past Facts")
        .navigationBarTitleDisplayMode(.inline)
        .background(DSColors.Background.primary)
    }

    /// Opens the missed day like a pack, then adds it to the collection.
    private func rewind(_ fact: Fact) {
        asking = nil
        guard let day = fact.releaseDay, collection.rewind(fact),
              let number = collection.number(of: fact) else { return }
        let progress = collection.progress(in: fact)
        #if DEBUG
        let seconds = UserDefaults.standard.double(forKey: "debugPackAutoTap")
        let autoTap: Double? = seconds > 0 ? seconds : nil
        #else
        let autoTap: Double? = nil
        #endif
        revealStage.request = .init(fact: fact, number: number, inCategory: progress.collected,
                                    categoryTotal: progress.total, kind: .rewind(day), autoTap: autoTap) {}
    }
}

/// A day whose fact was not collected: the day and its category, not the fact.
private struct MissedDayRow: View {
    let fact: Fact
    let dateCaption: String?
    var canRewind = false
    var onRewind: () -> Void = {}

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
            if canRewind {
                Spacer()
                Button("Rewind", systemImage: "clock.arrow.circlepath", action: onRewind)
                    .font(DSType.action)
                    .buttonStyle(.borderedProminent)
                    .tint(DSColors.Gold.primary)
                    .accessibilityHint("Uses a rewind to collect this day's fact")
            }
        }
        .padding(.vertical, DSSpacing.xxs)
        .accessibilityElement(children: canRewind ? .contain : .combine)
        .accessibilityLabel("\(dateCaption ?? ""), missed, \(fact.categoryName)")
    }
}
