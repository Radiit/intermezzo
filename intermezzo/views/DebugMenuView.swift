import SwiftUI

/// Testing tools for Debug builds installed from Xcode (About, tap Version seven times).
/// Everything here is pretend: "Back to real data" puts the real collection back.
struct DebugMenuView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var menu = DebugMenu.shared
    @State private var collection = CollectedFacts.shared
    @State private var stampsBeforeToday = 4

    private var today: Day {
        _ = menu.revision
        return Day.today()
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Today is", value: today.date()?.formatted(.dateTime.weekday(.wide).month().day()) ?? today.iso)
                    HStack {
                        Button("−1 day") { menu.shiftDay(by: -1) }
                        Spacer()
                        Text(menu.offset == 0 ? "Real date" : "\(menu.offset > 0 ? "+" : "")\(menu.offset)")
                            .monospacedDigit()
                            .foregroundStyle(DSColors.Text.secondary)
                        Spacer()
                        Button("+1 day") { menu.shiftDay(by: 1) }
                    }
                    .buttonStyle(.borderless)
                    Button("Back to the real date") { menu.resetDay() }
                        .disabled(menu.offset == 0)
                } header: {
                    Text("Date")
                } footer: {
                    Text("Today's fact, stamps, Past facts and the widget follow this date. Notifications keep the real date.")
                }

                Section {
                    LabeledContent("Card", value: "\(collection.card.filled) of \(FactCollection.StampCard.size)")
                    LabeledContent("Gold cards", value: "\(collection.gold.count)")
                    LabeledContent("Rewinds left", value: "\(collection.rewindsLeft)")
                    Stepper("Stamps before today: \(stampsBeforeToday)", value: $stampsBeforeToday, in: 0...4)
                    Button("Set stamps") { menu.setStamps(beforeToday: stampsBeforeToday) }
                    Button("Add a rewind") { menu.addRewind() }
                } header: {
                    Text("Stamp card")
                } footer: {
                    Text("4 stamps before today, then Reset today: today's fact completes the card and opens gold.")
                }

                Section {
                    Button("Reset today") { menu.resetToday() }
                    Button("Replay the pack and collect moment") { menu.replayReveal() }
                } header: {
                    Text("Today")
                } footer: {
                    Text("Reset today forgets today's fact and answer, so you can collect it again.")
                }

                Section {
                    Button("Back to real data", role: .destructive) {
                        menu.backToReal()
                        dismiss()
                    }
                } footer: {
                    Text(DebugMenu.isActive
                         ? "Pretend data is in place and iCloud sync is paused. This puts your real collection, answers and date back."
                         : "Nothing pretend yet. The first change saves your real data so it can come back.")
                }
            }
            .navigationTitle("Debug")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .tint(DSColors.Accent.primary)
    }
}

#Preview {
    DebugMenuView()
}
