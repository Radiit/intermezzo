import SwiftUI
import UIKit

// Today is a daily ritual, in the spirit of a newspaper's games page: one
// question, tactile tiles, a reveal worth waiting for, and a reason to come
// back tomorrow. Intermezzo's own identity carries it: Mezzo (the glasses
// mascot from the splash), the category color, and New York serif.

// MARK: - Edition

enum Edition {
    /// No. 1 is the first day of the daily question.
    static let firstDay = Day(year: 2026, month: 11, day: 28)

    static func number(for day: Day) -> Int { max(1, day.days(since: firstDay) + 1) }

    static func line(for day: Day) -> String {
        let date = day.date()?.formatted(.dateTime.weekday(.wide).day().month(.wide)) ?? day.iso
        return "No. \(number(for: day)) · \(date)"
    }

    /// Whether `day`'s fact comes with a question. Reads the shared pins but never
    /// stores them, so asking about tomorrow changes nothing.
    static func hasQuestion(on day: Day, in facts: [Fact], pins: DayPins = .stored) -> Bool {
        var copy = pins
        return DailyPick.fact(for: day, in: facts, pins: &copy)?.validQuiz != nil
    }
}

// MARK: - Mezzo

/// The mascot on a category-colored badge. When `playToken` changes it plays the end of
/// the splash animation once (the eyes look around), then rests on the final pose.
struct MezzoBadge: View {
    let color: Color
    var size: CGFloat = 28
    var playToken: Int = 0

    @State private var started: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let frames = 40...78
    private static let fps = 30.0
    private static var cache: [Int: UIImage] = [:]

    private static func image(_ index: Int) -> UIImage? {
        if let hit = cache[index] { return hit }
        let name = String(format: "splash_%04d", index)
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache[index] = image
        return image
    }

    var body: some View {
        TimelineView(.animation(paused: started == nil)) { context in
            let index = frameIndex(at: context.date)
            ZStack {
                color.mix(with: .black, by: 0.3)
                if let image = Self.image(index) {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.medium)
                        .scaledToFit()
                        .padding(size * 0.08)
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
        }
        .onChange(of: playToken) {
            guard !reduceMotion else { return }
            started = .now
        }
        .accessibilityHidden(true)
    }

    private func frameIndex(at date: Date) -> Int {
        guard let started else { return Self.frames.upperBound }
        let frame = Self.frames.lowerBound + Int(date.timeIntervalSince(started) * Self.fps)
        if frame >= Self.frames.upperBound {
            DispatchQueue.main.async { self.started = nil }
            return Self.frames.upperBound
        }
        return frame
    }
}

/// Toolbar masthead: Mezzo + wordmark.
struct Masthead: View {
    var body: some View {
        HStack(spacing: 8) {
            MezzoBadge(color: DSColors.Accent.primary, size: 26)
            Text("Intermezzos")
                .font(.system(.title3, design: .serif, weight: .bold))
                .foregroundStyle(DSColors.Text.primary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Intermezzos")
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Tiles

private let tileRadius: CGFloat = 14
private let tileDepth: CGFloat = 4

/// A tile with a solid edge under it, so it reads as something you can press.
private struct TileFace<Label: View>: View {
    let fill: Color
    let edge: Color
    var height: CGFloat = 62
    var pressed = false
    @ViewBuilder var label: Label

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: tileRadius, style: .continuous)
                .fill(edge)
                .offset(y: tileDepth)
            label
                .frame(maxWidth: .infinity, minHeight: height)
                .background(fill, in: RoundedRectangle(cornerRadius: tileRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: tileRadius, style: .continuous)
                    .strokeBorder(DSColors.border, lineWidth: 1))
                .offset(y: pressed ? tileDepth : 0)
        }
        .padding(.bottom, tileDepth)
    }
}

private struct TactileButtonStyle: ButtonStyle {
    let fill: Color
    let edge: Color
    var height: CGFloat = 62

    func makeBody(configuration: Configuration) -> some View {
        TileFace(fill: fill, edge: edge, height: height, pressed: configuration.isPressed) {
            configuration.label
        }
        .animation(.spring(duration: 0.12), value: configuration.isPressed)
    }
}

/// Flips around the horizontal axis; shows `back` once past 90°.
private struct FlipTile<Front: View, Back: View>: View, Animatable {
    var angle: Double
    let front: Front
    let back: Back

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    init(angle: Double, @ViewBuilder front: () -> Front, @ViewBuilder back: () -> Back) {
        self.angle = angle
        self.front = front()
        self.back = back()
    }

    var body: some View {
        ZStack {
            if angle < 90 {
                front
            } else {
                back.rotation3DEffect(.degrees(180), axis: (x: 1, y: 0, z: 0))
            }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), perspective: 0.4)
    }
}

private func tileText(_ text: String, color: Color) -> some View {
    Text(text.uppercased())
        .font(.system(.headline, design: .default, weight: .heavy))
        .tracking(0.8)
        .foregroundStyle(color)
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, DSSpacing.md)
}

// MARK: - Pieces

private struct EditionLine: View {
    let day: Day
    var body: some View {
        Text(Edition.line(for: day))
            .font(.footnote.weight(.semibold))
            .tracking(0.6)
            .textCase(.uppercase)
            .foregroundStyle(DSColors.Text.secondary)
    }
}

/// The category as a small colored chip, Connections-style.
private struct CategoryChip: View {
    let fact: Fact
    var body: some View {
        Text(fact.categoryName)
            .font(.caption.weight(.heavy))
            .tracking(0.6)
            .textCase(.uppercase)
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(fact.color.mix(with: .black, by: 0.3), in: Capsule())
    }
}

/// Right (of played) · countdown to tomorrow. Shown only after a question, and the
/// countdown says "Next question" only when tomorrow really has one. The collection
/// count lives on the collect card above it.
private struct RitualStats: View {
    let played: Int
    let right: Int
    let today: Day
    var nextHasQuestion = true

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            stat("\(right)/\(played)", "Right")
            TimelineView(.periodic(from: .now, by: 1)) { context in
                stat(countdown(from: context.date), nextHasQuestion ? "Next question" : "Next fact")
            }
        }
        .padding(.vertical, DSSpacing.md)
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .bottom) { Divider() }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(DSColors.Text.primary)
            Text(label)
                .font(.caption)
                .foregroundStyle(DSColors.Text.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func countdown(from now: Date) -> String {
        let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0),
                                                 matchingPolicy: .nextTime) ?? now
        let s = max(0, Int(midnight.timeIntervalSince(now)))
        return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }
}

/// One quiet line under a day without a question: no scores, no ticking clock.
/// It mentions tomorrow's question only when there is one.
private struct TomorrowLine: View {
    let nextHasQuestion: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            if nextHasQuestion {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    Label("Tomorrow's question opens in \(Self.untilMidnight(from: context.date))",
                          systemImage: "sparkles")
                }
            } else {
                Label("A new fact arrives tomorrow.", systemImage: "moon.stars")
            }
        }
        .font(.footnote)
        .foregroundStyle(DSColors.Text.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DSSpacing.md)
        .overlay(alignment: .top) { Divider() }
    }

    /// "5 h 12 min", or "12 min" in the last hour.
    static func untilMidnight(from now: Date) -> String {
        let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0),
                                                 matchingPolicy: .nextTime) ?? now
        let minutes = max(1, Int(midnight.timeIntervalSince(now) / 60))
        return minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }
}

/// Before today's question is answered: the fact is not collected yet, and it goes at
/// midnight. One calm line, no red, no ticking seconds.
private struct TodayOnlyLine: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            Label("Today only · answer to collect · \(TomorrowLine.untilMidnight(from: context.date)) left",
                  systemImage: "hourglass")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(DSColors.Text.secondary)
    }
}

private struct SourceCheckLine: View {
    let fact: Fact
    var body: some View {
        if let source = fact.sources?.first {
            let domain = source.domain.hasPrefix("www.") ? String(source.domain.dropFirst(4)) : source.domain
            Label {
                Text(fact.sourceVerified == true ? "Checked against \(domain)" : "Source: \(domain)")
            } icon: {
                Image(systemName: fact.sourceVerified == true ? "checkmark.seal.fill" : "link")
            }
            .font(.footnote)
            .foregroundStyle(DSColors.Text.secondary)
        }
    }
}

private struct StoryButtons: View {
    let fact: Fact
    let shareText: String
    var title = "The full story"
    /// The share card itself, rendered once, so the share sheet shows what goes out.
    @State private var preview: Image?

    var body: some View {
        HStack(spacing: DSSpacing.sm) {
            NavigationLink(value: fact) {
                tileText(title, color: DSColors.onInverse)
            }
            .buttonStyle(TactileButtonStyle(fill: DSColors.inverseFill, edge: DSColors.Text.tertiary, height: 54))
            .accessibilityHint("Opens the full fact and its sources")

            // The image card, as on the fact page, with the short text alongside.
            ShareLink(item: FactShareImage(fact: fact),
                      message: Text(shareText),
                      preview: SharePreview(fact.categoryName, image: preview ?? Image(systemName: "photo"))) {
                Image(systemName: "square.and.arrow.up")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(DSColors.Text.primary)
            }
            .buttonStyle(TactileButtonStyle(fill: DSColors.Surface.secondary, edge: DSColors.borderStrong, height: 54))
            .frame(width: 64)
            .accessibilityLabel("Share as image")
        }
        .task(id: fact.id) {
            if let image = ShareCard.image(for: fact) { preview = Image(uiImage: image) }
        }
    }
}

// MARK: - Quiz card

private let cardRadius: CGFloat = 28

/// The question on a rounded card. While it waits for an answer, two cards in the
/// category colour peek out underneath, like the next ones in a deck.
private struct QuizCard<Content: View>: View {
    let accent: Color
    var peeking = false
    /// Answered: a slim card, so the fact under it comes into view.
    var compact = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(compact ? DSSpacing.md : DSSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DSColors.Surface.primary,
                        in: RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                .strokeBorder(DSColors.border, lineWidth: 1))
            .shadow(color: DSColors.shadow, radius: 18, x: 0, y: 8)
            .background(alignment: .bottom) {
                ZStack(alignment: .bottom) {
                    deckCard(inset: 28, drop: 16, tint: 0.78)
                    deckCard(inset: 14, drop: 8, tint: 0.6)
                }
                .opacity(peeking ? 1 : 0)
            }
            .padding(.bottom, peeking ? 16 : 0)
    }

    private func deckCard(inset: CGFloat, drop: CGFloat, tint: Double) -> some View {
        RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
            .fill(accent.mix(with: DSColors.Surface.primary, by: tint))
            .padding(.horizontal, inset)
            .offset(y: drop)
            .accessibilityHidden(true)
    }
}

// MARK: - The question and its reveal

struct TodayQuizStage: View {
    let fact: Fact
    let quiz: Quiz
    let answer: QuizAnswer?
    /// The collect card, once the answer has collected the fact.
    var moment: CollectMoment?
    let played: Int
    let right: Int
    var onAnswer: (Int) -> Void

    @State private var flipped = false
    @State private var showReveal = false
    /// Once answered, the question folds to one line: the tiles have nothing left to do.
    @State private var folded = false
    @State private var mezzoToken = 0
    /// False until the card has slid in; the choices follow one by one.
    @State private var dealt = false
    var nextHasQuestion = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var today: Day { Day.today() }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.lg) {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                EditionLine(day: today)
                if answer == nil { TodayOnlyLine() }
                // Blurred until the reveal, so the picture can't give the answer away.
                FactPhoto(fact: fact, coarse: !showReveal, height: 160)
                if let image = fact.image { PhotoCredit(image: image) }
                CategoryChip(fact: fact)
                    .padding(.top, DSSpacing.xs)
            }

            QuizCard(accent: fact.color, peeking: answer == nil, compact: folded) {
                VStack(alignment: .leading, spacing: folded ? DSSpacing.sm : DSSpacing.lg) {
                    Text(quiz.question)
                        .font(folded ? .system(.subheadline, design: .serif, weight: .semibold)
                                     : .system(.title, design: .serif, weight: .bold))
                        .tracking(folded ? 0 : -0.4)
                        .foregroundStyle(folded ? DSColors.Text.secondary : DSColors.Text.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if folded, let answer {
                        answeredLine(answer)
                            .transition(.opacity)
                    } else {
                        choices
                    }
                }
            }
            .offset(y: dealt ? 0 : 28)
            .opacity(dealt ? 1 : 0)
            .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.15), value: dealt)
            .animation(DSMotion.standard, value: answer == nil)

            if showReveal, let answer {
                reveal(answer)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onAppear {
            // Already answered (here, on the widget or from a notification): no replay.
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) {
                flipped = answer != nil
                showReveal = answer != nil
                folded = answer != nil
                if answer != nil || reduceMotion { dealt = true }
            }
            if !dealt { dealt = true }
        }
        .onChange(of: answer) { _, new in
            // An answer that arrives from elsewhere while the screen is open.
            guard new != nil, !flipped else { return }
            runReveal()
        }
    }

    private var choices: some View {
        VStack(spacing: DSSpacing.xs) {
            ForEach(Array(quiz.choices.enumerated()), id: \.offset) { index, choice in
                FlipTile(angle: flipped ? 180 : 0) {
                    Button {
                        choose(index)
                    } label: {
                        tileText(choice, color: DSColors.Text.primary)
                    }
                    .buttonStyle(TactileButtonStyle(fill: DSColors.Background.primary, edge: DSColors.borderStrong))
                    .disabled(answer != nil)
                    .accessibilityLabel("Answer: \(choice)")
                } back: {
                    revealedTile(choice, index: index)
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.45).delay(Double(index) * 0.14),
                           value: flipped)
                // Dealt in from the right, one after another, once the card is up.
                .offset(x: dealt ? 0 : 48)
                .opacity(dealt ? 1 : 0)
                .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2)
                               .delay(0.18 + Double(index) * 0.07),
                           value: dealt)
            }
        }
    }

    private func choose(_ index: Int) {
        guard answer == nil else { return }
        let correct = index == quiz.answer
        UINotificationFeedbackGenerator().notificationOccurred(correct ? .success : .warning)
        onAnswer(index)
        runReveal()
    }

    private func runReveal() {
        flipped = true
        let wait = reduceMotion ? 0 : 0.75
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            withAnimation(.spring(duration: 0.45)) { showReveal = true }
            mezzoToken += 1
        }
        // A beat to read the flipped tiles, then they fold away and the fact moves up.
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 1.6)) {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.1)) { folded = true }
        }
    }

    /// The answered question in one line: the right answer, and yours when it differs.
    private func answeredLine(_ answer: QuizAnswer) -> some View {
        let right = quiz.choices.indices.contains(quiz.answer) ? quiz.choices[quiz.answer] : ""
        let yours = quiz.choices.indices.contains(answer.choice) ? quiz.choices[answer.choice] : ""
        return HStack(alignment: .firstTextBaseline, spacing: DSSpacing.xs) {
            Image(systemName: answer.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(answer.correct ? fact.color.mix(with: .black, by: 0.2) : DSColors.Text.tertiary)
            Text(right)
                .font(.headline)
                .foregroundStyle(DSColors.Text.primary)
            if !answer.correct {
                Text("· you picked \(yours)")
                    .font(.subheadline)
                    .foregroundStyle(DSColors.Text.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(answer.correct ? "Answered: \(right). You were right."
                                           : "Answered: \(right). You picked \(yours).")
    }

    @ViewBuilder
    private func revealedTile(_ choice: String, index: Int) -> some View {
        let isAnswer = index == quiz.answer
        let isYours = index == answer?.choice
        if isAnswer {
            TileFace(fill: fact.color.mix(with: .black, by: 0.3), edge: fact.color.mix(with: .black, by: 0.6)) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark").font(.headline.weight(.heavy))
                    tileText(choice, color: .white)
                }
                .foregroundStyle(.white)
            }
            .accessibilityLabel("\(choice), the answer")
        } else if isYours {
            TileFace(fill: DSColors.Text.tertiary, edge: DSColors.Text.secondary) {
                tileText(choice, color: DSColors.onInverse)
            }
            .accessibilityLabel("\(choice), your answer")
        } else {
            TileFace(fill: DSColors.Background.secondary, edge: DSColors.border) {
                tileText(choice, color: DSColors.Text.tertiary)
            }
            .accessibilityLabel(choice)
        }
    }

    private func reveal(_ answer: QuizAnswer) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.lg) {
            QuizCard(accent: fact.color) { revealCard(answer) }
            if let moment { moment }
            RitualStats(played: played, right: right, today: today,
                        nextHasQuestion: nextHasQuestion)
        }
    }

    private func revealCard(_ answer: QuizAnswer) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            HStack(spacing: DSSpacing.sm) {
                MezzoBadge(color: fact.color, size: 44, playToken: mezzoToken)
                Text(answer.correct ? "You knew it." : "Now you know.")
                    .font(.system(.title3, design: .serif, weight: .bold).italic())
                    .foregroundStyle(DSColors.Text.primary)
            }

            Text(fact.hookAndBody.hook ?? TodayFactStage.leadSentence(of: fact))
                .font(.system(.title2, design: .serif, weight: .semibold))
                .foregroundStyle(DSColors.Text.primary)
                .fixedSize(horizontal: false, vertical: true)

            SourceCheckLine(fact: fact)

            StoryButtons(fact: fact, shareText: shareText(answer))
        }
    }

    private func shareText(_ answer: QuizAnswer) -> String {
        let mark = answer.correct ? "✅" : "💡"
        return "Intermezzos No. \(Edition.number(for: today)) \(mark)\n\(quiz.question)\nOne question a day, with its source."
    }
}

// MARK: - A day without a question

struct TodayFactStage: View {
    let fact: Fact
    /// The collect card: today's fact joined the collection.
    var moment: CollectMoment?
    var nextHasQuestion = false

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
        let today = Day.today()
        VStack(alignment: .leading, spacing: DSSpacing.lg) {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                EditionLine(day: today)
                FactPhoto(fact: fact, height: 150)
                if let image = fact.image { PhotoCredit(image: image) }
                CategoryChip(fact: fact)
                    .padding(.top, DSSpacing.xs)
            }
            let lead = Self.leadSentence(of: fact)
            Text(lead)
                // Long first sentences step down sooner, so "The full story" stays on screen.
                .font(.system(lead.count <= 80 ? .largeTitle : (lead.count <= 140 ? .title : .title2),
                              design: .serif, weight: .bold))
                .foregroundStyle(DSColors.Text.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(fact.fact)

            SourceCheckLine(fact: fact)

            // Right under the fact, so the moment plays on screen when Today opens.
            if let moment { moment }

            StoryButtons(fact: fact,
                         shareText: "Intermezzos No. \(Edition.number(for: today))\n\(lead)")

            // No question today, so no scores and no clock.
            TomorrowLine(nextHasQuestion: nextHasQuestion)
                .padding(.top, DSSpacing.sm)
        }
    }
}

// MARK: - Quiet links

/// One line instead of the big widget card.
struct WidgetPromptRow: View {
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: DSSpacing.sm) {
            Button(action: onOpen) {
                Label("Play from your Home Screen: add the widget", systemImage: "rectangle.badge.plus")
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
