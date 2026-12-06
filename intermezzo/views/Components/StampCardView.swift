import SwiftUI

/// The stamp card on Today: five dots, one for each day today's fact is collected.
/// A stamp lasts a week, so five days out of any seven fill the card, and a missed
/// weekend does not empty it. The fifth stamp makes that day's fact gold and earns a
/// rewind. Calm on purpose: no countdown, no "streak lost". A stamp that drops off
/// tomorrow is drawn a little paler, nothing more.
struct StampCardView: View {
    /// Scroll target for the card on Today.
    static let scrollID = "stampCard"

    let card: FactCollection.StampCard
    /// True when today's stamp completed a card.
    let completedToday: Bool
    let rewindsLeft: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let size = FactCollection.StampCard.size
    private var filled: Int { completedToday ? size : card.filled }

    private var caption: String {
        if completedToday { return "Gold card! A new card starts tomorrow." }
        switch card.filled {
        case 0: return "Collect on 5 days this week for a gold card."
        case size - 1: return "1 more this week for a gold card."
        default: return "\(card.left) more this week for a gold card."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("Stamp card")
                    .font(DSType.eyebrow)
                    .tracking(DSType.eyebrowTracking)
                    .textCase(.uppercase)
                    .foregroundStyle(DSColors.Gold.onTint)
                Spacer()
                Text("\(filled) of \(size)")
                    .font(DSType.meta)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(filled)))
                    .foregroundStyle(DSColors.Text.secondary)
            }

            HStack(spacing: DSSpacing.sm) {
                ForEach(0..<size, id: \.self) { i in
                    stamp(at: i)
                }
            }

            Text(caption)
                .font(.subheadline)
                .foregroundStyle(DSColors.Text.primary)

            if rewindsLeft > 0 {
                Label(rewindsLeft == 1 ? "1 rewind to use in Past facts" : "\(rewindsLeft) rewinds to use in Past facts",
                      systemImage: "clock.arrow.circlepath")
                    .font(DSType.meta)
                    .foregroundStyle(DSColors.Gold.onTint)
            }
        }
        .padding(DSSpacing.md)
        .background(DSColors.Gold.tint, in: RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous)
            .strokeBorder(DSColors.Gold.primary.opacity(0.35), lineWidth: 1))
        .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.45), value: filled)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stamp card, \(filled) of \(size). \(caption)")
    }

    private func stamp(at i: Int) -> some View {
        let isFilled = i < filled
        // The oldest stamps are first; those that drop off tomorrow look paler.
        let fades = !completedToday && i < card.fading
        let isLast = i == size - 1
        return ZStack {
            Circle()
                .fill(isFilled ? DSColors.Gold.primary : Color.clear)
            Circle()
                .strokeBorder(isFilled ? DSColors.Gold.primary : DSColors.Gold.primary.opacity(0.45),
                              style: StrokeStyle(lineWidth: 2, dash: isFilled ? [] : [4, 3]))
            Image(systemName: isLast ? "crown.fill" : (isFilled ? "checkmark" : "star"))
                .font(.system(size: isLast ? 15 : 13, weight: .bold))
                .foregroundStyle(isFilled ? DSColors.Surface.primary : DSColors.Gold.primary.opacity(0.6))
        }
        .frame(width: 40, height: 40)
        .scaleEffect(isFilled ? 1 : 0.88)
        .opacity(fades ? 0.5 : 1)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    VStack(spacing: 20) {
        StampCardView(card: .init(stamps: [Day(year: 2026, month: 12, day: 4), Day(year: 2026, month: 12, day: 5)],
                                  today: Day(year: 2026, month: 12, day: 6)),
                      completedToday: false, rewindsLeft: 1)
        StampCardView(card: .init(stamps: [], today: Day(year: 2026, month: 12, day: 6)),
                      completedToday: true, rewindsLeft: 1)
    }
    .padding()
}
