import SwiftUI

/// The small win when today's fact joins the collection: the card pops in, the
/// number ticks up to this fact's place ("#38"), the category bar fills one step
/// and the phone taps once. It plays once a day, when the card is on screen; after
/// that it rests on the numbers. With Reduce Motion the numbers crossfade and nothing
/// moves, the tap still comes.
struct CollectMoment: View {
    /// Scroll target for the card on Today.
    static let scrollID = "collectMoment"

    let fact: Fact
    /// This fact's place in the collection, from 1.
    let number: Int
    /// Collected and total facts in the fact's category, this fact included.
    let inCategory: Int
    let categoryTotal: Int
    /// True when it may play now (the splash is gone). It plays once the card is visible.
    var play: Bool
    /// Seconds between the card showing and ticking up.
    var delay: Double
    var onPlayed: () -> Void

    /// True while showing the numbers from before this fact was collected.
    @State private var before: Bool
    @State private var visible = false
    @State private var played = false
    @State private var ticks = 0

    /// `pending`: the moment has not played today, so the card waits on the old numbers.
    init(fact: Fact, number: Int, inCategory: Int, categoryTotal: Int, pending: Bool = false,
         play: Bool = false, delay: Double = 0.45, onPlayed: @escaping () -> Void = {}) {
        self.fact = fact
        self.number = number
        self.inCategory = inCategory
        self.categoryTotal = categoryTotal
        self.play = play
        self.delay = delay
        self.onPlayed = onPlayed
        _before = State(initialValue: pending)
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shownNumber: Int { before ? number - 1 : number }
    private var shownInCategory: Int { before ? max(0, inCategory - 1) : inCategory }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            HStack(alignment: .center, spacing: DSSpacing.md) {
                badge
                VStack(alignment: .leading, spacing: 0) {
                    Text(before && number == 1 ? "New" : "Collected")
                        .font(.caption.weight(.heavy))
                        .tracking(0.6)
                        .textCase(.uppercase)
                        .foregroundStyle(fact.color.mix(with: DSColors.Text.primary, by: 0.35))
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(shownNumber > 0 ? "#\(shownNumber)" : "#–")
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(shownNumber)))
                            .foregroundStyle(DSColors.Text.primary)
                        Text("in your collection")
                            .font(.subheadline)
                            .foregroundStyle(DSColors.Text.secondary)
                    }
                }
                Spacer(minLength: 0)
            }

            if categoryTotal > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(fact.categoryName)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(DSColors.Text.primary)
                        Spacer()
                        Text("\(shownInCategory) of \(categoryTotal)")
                            .font(.footnote.weight(.semibold))
                            .monospacedDigit()
                            .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(shownInCategory)))
                            .foregroundStyle(DSColors.Text.secondary)
                    }
                    ProgressView(value: Double(shownInCategory), total: Double(max(categoryTotal, 1)))
                        .tint(fact.color)
                }
            }
        }
        .padding(DSSpacing.lg)
        .background(DSColors.Surface.primary, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(before ? DSColors.border : fact.color.opacity(0.55), lineWidth: before ? 1 : 1.5)
        }
        .shadow(color: fact.color.opacity(before || reduceMotion ? 0 : 0.18), radius: 14, y: 6)
        .scaleEffect(before && !reduceMotion ? 0.94 : 1)
        .offset(y: before && !reduceMotion ? 14 : 0)
        .opacity(before ? 0.6 : 1)
        .sensoryFeedback(.success, trigger: ticks)
        .id(Self.scrollID)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Collected. Number \(number) in your collection. \(fact.categoryName), \(inCategory) of \(categoryTotal).")
        // Plays when it is on screen, so a card below the fold waits to be scrolled to.
        .onScrollVisibilityChange(threshold: 0.6) { visible = $0 }
        .onChange(of: play && visible && before, initial: true) { _, now in
            if now { run() }
        }
    }

    /// The fact's color with a stack icon and, when it plays, a ring that bursts out.
    private var badge: some View {
        ZStack {
            // Rests invisible; when it plays it starts on the badge and bursts outwards.
            Circle()
                .stroke(fact.color, lineWidth: 3)
                .scaleEffect(before ? 0.8 : 1.9)
                .opacity(before && !reduceMotion ? 0.9 : 0)
            Circle()
                .fill(fact.color.mix(with: .black, by: 0.25))
            Image(systemName: before ? "square.stack" : "square.stack.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .symbolEffect(.bounce, value: ticks)
        }
        .frame(width: 52, height: 52)
    }

    private func run() {
        guard !played else { return }
        played = true
        onPlayed()
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.2 : delay)) {
            withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(duration: 0.6, bounce: 0.4)) {
                before = false
            }
            ticks += 1
        }
    }
}

#Preview {
    VStack(spacing: 24) {
        CollectMoment(fact: Fact.mock, number: 38, inCategory: 4, categoryTotal: 14, pending: true, play: true)
        CollectMoment(fact: Fact.mock, number: 1, inCategory: 1, categoryTotal: 14)
    }
    .padding()
    .background(DSBackground())
}
