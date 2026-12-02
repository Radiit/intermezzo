import SwiftUI

/// Today's question on the hero ("guess first"). Answering reveals the result,
/// then the full sourced fact is one tap away.
struct QuizCard: View {
    let fact: Fact
    let quiz: Quiz
    var onAnswer: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            Text("Today's question · \(fact.categoryName)")
                .font(DSType.eyebrow)
                .tracking(DSType.eyebrowTracking)
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.8))

            Text(quiz.question)
                .font(.system(.title2, design: .serif, weight: .bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: DSSpacing.xs) {
                ForEach(Array(quiz.choices.enumerated()), id: \.offset) { index, choice in
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        onAnswer(index)
                    } label: {
                        Text(choice)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(.white.opacity(0.16),
                                        in: RoundedRectangle(cornerRadius: DSRadius.sm, style: .continuous))
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.97))
                    .accessibilityLabel("Answer: \(choice)")
                }
            }
        }
        .padding(DSSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DitherMesh(color: fact.color))
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.lg, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}

/// The result after answering: right or not, the correct option, and the fact's hook.
struct RevealCard: View {
    let fact: Fact
    let quiz: Quiz
    let answer: QuizAnswer
    let answeredDays: Int

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            Label {
                Text(answer.correct ? "Right: \(quiz.correctChoice)" : "Not quite: it's \(quiz.correctChoice)")
            } icon: {
                Image(systemName: answer.correct ? "checkmark.circle.fill" : "lightbulb.fill")
            }
            .font(.headline)
            .foregroundStyle(.white)

            Text(quiz.question)
                .font(DSType.meta)
                .foregroundStyle(.white.opacity(0.7))

            let parts = fact.hookAndBody
            if let hook = parts.hook {
                Text(hook)
                    .font(.system(.title3, design: .serif, weight: .bold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(parts.body)
                .font(.system(.body, design: .serif))
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(4)

            HStack {
                Text(answeredDays == 1 ? "1 day answered" : "\(answeredDays) days answered")
                    .font(DSType.meta)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                Label("Read why", systemImage: "chevron.right")
                    .labelStyle(TrailingIconLabelStyle())
                    .font(DSType.meta)
                    .foregroundStyle(.white)
                    .padding(.horizontal, DSSpacing.sm)
                    .frame(height: 30)
                    .dsGlass(in: Capsule())
            }
        }
        .padding(DSSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DitherMesh(color: fact.color))
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.lg, style: .continuous))
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the full fact and its sources")
    }
}
