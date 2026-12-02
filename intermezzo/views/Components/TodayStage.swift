import SwiftUI

// The Today screen is one calm stage: today's question, then its answer.
// No cards, no wall of text. A small dithered swatch carries the category
// color; the type does the rest. The full fact and its sources live one tap
// away in FactDetailView.

// MARK: - Shared pieces

/// "TODAY'S QUESTION · LIFE & BIOLOGY" with the category's dither swatch.
private struct StageEyebrow: View {
    let fact: Fact
    let label: String

    var body: some View {
        HStack(spacing: DSSpacing.xs) {
            DitherTile(color: fact.color, size: 14)
            Text("\(label) · \(fact.categoryName)")
                .font(DSType.eyebrow)
                .tracking(DSType.eyebrowTracking)
                .textCase(.uppercase)
                .foregroundStyle(DSColors.Text.secondary)
                .lineLimit(2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The one strong action on the stage ("Read why", "Read more").
private struct StagePrimaryButton: View {
    let title: String

    var body: some View {
        HStack(spacing: DSSpacing.xs) {
            Text(title)
            Image(systemName: "chevron.right").imageScale(.small)
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(DSColors.Accent.onPrimary)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(DSColors.Accent.primary, in: Capsule())
    }
}

private struct DaysAnswered: View {
    let days: Int
    var body: some View {
        if days > 0 {
            Text(days == 1 ? "1 day answered" : "\(days) days answered")
                .font(.footnote)
                .foregroundStyle(DSColors.Text.tertiary)
        }
    }
}

// MARK: - Question

struct TodayQuestionStage: View {
    let fact: Fact
    let quiz: Quiz
    let answeredDays: Int
    var onAnswer: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.lg) {
            StageEyebrow(fact: fact, label: "Today's question")

            Text(quiz.question)
                .font(.system(.largeTitle, design: .serif, weight: .semibold))
                .tracking(DSType.displayTracking)
                .foregroundStyle(DSColors.Text.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            VStack(spacing: DSSpacing.sm) {
                ForEach(Array(quiz.choices.enumerated()), id: \.offset) { index, choice in
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        onAnswer(index)
                    } label: {
                        HStack {
                            Text(choice)
                                .font(.title3.weight(.medium))
                                .foregroundStyle(DSColors.Text.primary)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: DSSpacing.sm)
                            Image(systemName: "circle")
                                .font(.title3)
                                .foregroundStyle(DSColors.Text.tertiary)
                        }
                        .padding(.horizontal, DSSpacing.lg)
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .background(DSColors.Surface.primary,
                                    in: RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous)
                            .strokeBorder(DSColors.border, lineWidth: 1))
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.98))
                    .accessibilityLabel("Answer: \(choice)")
                }
            }

            DaysAnswered(days: answeredDays)
        }
    }
}

// MARK: - Answer

struct TodayAnswerStage: View {
    let fact: Fact
    let quiz: Quiz
    let answer: QuizAnswer
    let answeredDays: Int

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.lg) {
            StageEyebrow(fact: fact, label: "Today's question")

            Label {
                Text(answer.correct ? "Right" : "Not quite")
            } icon: {
                Image(systemName: answer.correct ? "checkmark.circle.fill" : "lightbulb.fill")
                    .foregroundStyle(answer.correct ? DSColors.Accent3.primary : DSColors.Accent2.primary)
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(DSColors.Text.primary)

            Text(quiz.question)
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(DSColors.Text.secondary)
                .fixedSize(horizontal: false, vertical: true)

            // The choices again, now showing the answer and what you picked.
            VStack(spacing: DSSpacing.xs) {
                ForEach(Array(quiz.choices.enumerated()), id: \.offset) { index, choice in
                    revealedRow(choice, isAnswer: index == quiz.answer, isYours: index == answer.choice)
                }
            }

            // One short line, the surprise. The rest is behind "Read why".
            Text(fact.hookAndBody.hook ?? fact.fact)
                .font(.system(.title3, design: .serif))
                .foregroundStyle(DSColors.Text.primary)
                .lineLimit(3)

            NavigationLink(value: fact) {
                StagePrimaryButton(title: "Read why")
            }
            .buttonStyle(PressableButtonStyle(scale: 0.98))
            .accessibilityHint("Opens the full fact and its sources")

            DaysAnswered(days: answeredDays)
        }
    }

    private func revealedRow(_ choice: String, isAnswer: Bool, isYours: Bool) -> some View {
        HStack(spacing: DSSpacing.sm) {
            Text(choice)
                .font(.body.weight(isAnswer ? .semibold : .regular))
                .foregroundStyle(isAnswer ? DSColors.Text.primary : DSColors.Text.tertiary)
            Spacer(minLength: DSSpacing.sm)
            if isYours && !isAnswer {
                Text("Your answer").font(.footnote).foregroundStyle(DSColors.Text.tertiary)
            }
            if isAnswer {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(DSColors.Accent3.primary)
            }
        }
        .padding(.horizontal, DSSpacing.lg)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(isAnswer ? DSColors.Accent3.tint : Color.clear,
                    in: RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isAnswer ? "\(choice), the answer" : (isYours ? "\(choice), your answer" : choice))
    }
}

// MARK: - Fact (no question yet)

/// A fact without a checked question: the same calm stage, one line and "Read more".
struct TodayFactStage: View {
    let fact: Fact

    /// The short hook when there is one, otherwise the first full sentence.
    static func leadSentence(of fact: Fact) -> String {
        if let hook = fact.hookAndBody.hook { return hook }
        let text = fact.fact
        for end in [". ", "! ", "? "] {
            if let range = text.range(of: end) {
                return String(text[..<range.lowerBound]) + String(end.first!)
            }
        }
        return text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.lg) {
            StageEyebrow(fact: fact, label: "Today's fact")

            // A whole sentence, never cut mid-word: the first sentence, with the type
            // stepping down for longer ones (older facts open with ~200-character sentences).
            let lead = Self.leadSentence(of: fact)
            Text(lead)
                .font(.system(lead.count <= 120 ? .title : (lead.count <= 200 ? .title2 : .title3),
                              design: .serif, weight: .semibold))
                .foregroundStyle(DSColors.Text.primary)
                .lineLimit(8)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(fact.fact)

            NavigationLink(value: fact) {
                StagePrimaryButton(title: "Read more")
            }
            .buttonStyle(PressableButtonStyle(scale: 0.98))
            .accessibilityHint("Opens the full fact and its sources")
        }
    }
}

// MARK: - Quiet links (after answering)

/// One line instead of the big widget card.
struct WidgetPromptRow: View {
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: DSSpacing.sm) {
            Button(action: onOpen) {
                Label("Answer from your Home Screen: add the widget", systemImage: "rectangle.badge.plus")
                    .font(.subheadline)
                    .foregroundStyle(DSColors.Accent.primary)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(DSColors.Text.tertiary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Hide")
        }
    }
}
