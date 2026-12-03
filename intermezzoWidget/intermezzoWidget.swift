//
//  intermezzoWidget.swift
//  intermezzoWidget
//
//  Created by Antigravity on 19/06/26.
//

import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Timeline Entry Model
struct FactEntry: TimelineEntry {
    let date: Date
    let fact: Fact
    var categoryName: String? = nil
    var isBookmarked: Bool = false
    /// Which page of the fact to show (long facts are paged, never truncated).
    var page: Int = 0
    /// Today's answer to the fact's quiz, if given (widget, app or notification).
    var answer: QuizAnswer? = nil
    /// Days with an answer, shown quietly after answering (not a streak).
    var answeredDays: Int = 0
}

// MARK: - Timeline Provider
struct Provider: TimelineProvider {
    private static let fallbackFact = Fact(
        id: "crocodile-cardiac-system",
        categoryId: "life-sciences",
        topic: "FACT OF THE DAY",
        fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
        deliveredAt: [],
        count: 2,
        sources: []
    )

    func placeholder(in context: Context) -> FactEntry {
        Self.makeTimeline(data: FactStore.loadBestLocal(), now: Date()).entries.first
            ?? FactEntry(date: Date(), fact: Self.fallbackFact)
    }

    func getSnapshot(in context: Context, completion: @escaping (FactEntry) -> ()) {
        completion(placeholder(in: context))
    }

    /// The widget fetches on its own only when nobody (app or widget) has reached
    /// the remote for this long.
    static let widgetRefreshInterval: TimeInterval = 24 * 60 * 60

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        // Read the App Group file fresh on every timeline request: the widget
        // process outlives reloadAllTimelines(), so a cached singleton would stay stale.
        let local = FactStore.loadBestLocal()

        guard FactStore.isRemoteCheckStale(maxAge: Self.widgetRefreshInterval) else {
            completion(Self.makeTimeline(data: local, now: Date()))
            return
        }

        nonisolated(unsafe) let completion = completion
        Task {
            var data = local
            do {
                if case .updated(let fresh) = try await FactStore.fetchRemote(currentVersion: local?.version ?? 0) {
                    data = fresh
                }
            } catch {
                print("Widget: fetch error — \(error)")
            }
            completion(Self.makeTimeline(data: data, now: Date()))
        }
    }

    private static func makeTimeline(data: FactData?, now currentDate: Date) -> Timeline<FactEntry> {
        let allFacts = data?.delivered ?? []
        let today = Day(currentDate)
        let facts = FactStore.released(allFacts, today: today)
        let categoryNames = Dictionary(uniqueKeysWithValues: (data?.categories ?? []).map { ($0.id, $0.name) })
        let bookmarks = WidgetState.bookmarks

        guard !facts.isEmpty else {
            let fallback = Fact(
                id: "no-facts-available",
                categoryId: "life-sciences",
                topic: "INFO",
                fact: "No facts loaded in the system.",
                deliveredAt: [],
                count: 0,
                sources: []
            )
            return Timeline(entries: [FactEntry(date: currentDate, fact: fallback)], policy: .atEnd)
        }

        // One fact per day: same pick for every widget size, changes at midnight.
        let fact = DailyPick.pinnedFact(for: today, in: facts, today: today) ?? facts[0]
        let log = QuizLog.core
        let answer = log.answer(for: today).flatMap { $0.factID == fact.id ? $0 : nil }
        let entries = [FactEntry(
            date: currentDate,
            fact: fact,
            categoryName: categoryNames[fact.categoryId],
            isBookmarked: bookmarks.contains(fact.id),
            page: WidgetState.page(for: fact.id),
            answer: answer,
            answeredDays: log.answeredDays
        )]
        // Facts are released by local calendar day, so the next change is local midnight.
        let midnight = Calendar.current.nextDate(
            after: currentDate,
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) ?? currentDate.addingTimeInterval(3_600)
        return Timeline(entries: entries, policy: .after(midnight))
    }
}

// MARK: - Widget Entry View
//
// The widget is the product: everything needed to read a fact is here without
// opening the app — today's fact in full (paged, never truncated), category,
// sources that open straight in Safari, verification status, and bookmarking
// that syncs with the app's Saved tab (App Group, see WidgetState).
// One fact per day by design: no next/previous.
//
// Visual language matches the app: category color carried by an ordered-dither
// dot field (template mask, see scripts/icon/make_widget_assets.py), fact set in
// serif, no labels. White text stays ≥ 4.5:1 on both tones for every category hue:
// base = color + 45–60% black, dots = color + 20% black (lightest hue #B8830F → 4.9:1).
struct intermezzoWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular, .accessoryInline:
                LockScreenView(entry: entry)
            case _ where entry.fact.validQuiz != nil:
                // Guess first: today's fact has a checked question.
                QuizWidgetView(entry: entry, quiz: entry.fact.validQuiz!)
            case .systemMedium:
                MediumWidgetView(entry: entry)
            case .systemLarge:
                LargeWidgetView(entry: entry)
            default:
                SmallWidgetView(entry: entry)
            }
        }
        .containerBackground(for: .widget) {
            // The Lock Screen renders in the system's own style: no dither, no tint.
            if family == .accessoryRectangular || family == .accessoryInline {
                Color.clear
            } else {
                WidgetBackdrop(color: entry.fact.color, family: family)
            }
        }
        // Accessibility sizes would leave a few words per page; cap at xxxLarge.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        // Tapping anywhere except the buttons/source links opens this fact in the app.
        .widgetURL(WidgetState.url(forFact: entry.fact.id))
    }
}

/// Lock Screen: the category and the fact's hook, nothing else. No paging and no
/// buttons: the Lock Screen is for a glance, the tap opens the fact in the app.
private struct LockScreenView: View {
    let entry: FactEntry
    @Environment(\.widgetFamily) private var family

    private var hook: String { entry.fact.hookAndBody.hook ?? entry.fact.fact }

    var body: some View {
        if let quiz = entry.fact.validQuiz {
            quizBody(quiz)
        } else {
            factBody
        }
    }

    /// Lock Screen widgets cannot hold answer buttons: they ask, and the tap opens the app.
    @ViewBuilder
    private func quizBody(_ quiz: Quiz) -> some View {
        switch family {
        case .accessoryInline:
            if let answer = entry.answer {
                Text(answer.correct ? "✓ \(quiz.correctChoice)" : "Answer: \(quiz.correctChoice)")
            } else {
                Text(quiz.question)
            }
        default:
            VStack(alignment: .leading, spacing: 2) {
                if let answer = entry.answer {
                    Text(answer.correct ? "✓ \(quiz.correctChoice)" : "Answer: \(quiz.correctChoice)")
                        .font(.caption.weight(.semibold))
                        .widgetAccentable()
                    Text(hook)
                        .font(.system(.footnote, design: .serif))
                        .lineLimit(2)
                } else {
                    Text("Today's question")
                        .font(.caption2.weight(.semibold))
                        .textCase(.uppercase)
                        .widgetAccentable()
                    Text(quiz.question)
                        .font(.system(.footnote, design: .serif))
                        .lineLimit(3)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var factBody: some View {
        switch family {
        case .accessoryInline:
            Text(hook)
        default:
            VStack(alignment: .leading, spacing: 2) {
                if let name = entry.categoryName {
                    Text(name)
                        .font(.caption2.weight(.semibold))
                        .textCase(.uppercase)
                        .widgetAccentable()
                }
                Text(hook)
                    .font(.system(.footnote, design: .serif))
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Category-tinted base + dithered dot field. In accented/tinted Home Screen
/// modes the system drops the container background, so nothing here carries meaning.
private struct WidgetBackdrop: View {
    let color: Color
    let family: WidgetFamily

    private var maskName: String {
        switch family {
        case .systemMedium: "widget_dither_medium"
        case .systemLarge: "widget_dither_large"
        default: "widget_dither_small"
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [color.mix(with: .black, by: 0.45), color.mix(with: .black, by: 0.6)],
                startPoint: .top,
                endPoint: .bottom
            )
            Image(maskName)
                .renderingMode(.template)
                .resizable()
                .interpolation(.none) // keep dots square when scaled to the device's widget size
                .scaledToFill()
                .foregroundStyle(color.mix(with: .black, by: 0.2))
        }
    }
}

// MARK: - Shared pieces

private enum WidgetType {
    /// Text styles (not fixed sizes) so the widget follows the user's text size.
    static func fact(_ style: Font.TextStyle) -> Font {
        .system(style, design: .serif, weight: .semibold)
    }
    static let meta = Font.system(.caption, weight: .semibold)
    static let sourceDetail = Font.system(.caption)

    /// Per-family fact style. Default sizes: footnote 13 / subheadline 15 / callout 16 pt.
    static func factStyle(for family: WidgetFamily) -> Font.TextStyle {
        switch family {
        case .systemLarge: .callout
        case .systemMedium: .subheadline
        default: .footnote
        }
    }
}

/// Fact text sized for its page. No `lineLimit`: pages are built to fit
/// (see `FactPager` budgets), so the text never ends in "…".
private struct FactText: View {
    let text: String
    let style: Font.TextStyle

    var body: some View {
        Text(text)
            .font(WidgetType.fact(style))
            .tracking(style == .callout ? -0.2 : 0)
            .foregroundStyle(.white)
            .lineSpacing(style == .footnote ? 1 : 2)
            .minimumScaleFactor(0.85) // safety net only; budgets keep pages within the box
            .multilineTextAlignment(.leading)
            .widgetAccentable()
            .layoutPriority(1)
    }
}

/// Per-family page budget (characters) at the default text size, scaled for the
/// user's Dynamic Type setting: text area grows with the square of the type scale.
private enum PageBudget {
    static func chars(for family: WidgetFamily, typeSize: DynamicTypeSize) -> Int {
        let base: Double
        switch family {
        case .systemLarge: base = 560   // every current fact (max 524) fits on one page
        case .systemMedium: base = 205
        default: base = 135
        }
        let scale = typeScale(typeSize)
        return max(60, Int(base / (scale * scale)))
    }

    /// Approximate body-size ratio vs. the default (.large) setting.
    private static func typeScale(_ size: DynamicTypeSize) -> Double {
        switch size {
        case .xSmall: 0.82
        case .small: 0.88
        case .medium: 0.94
        case .large: 1.0
        case .xLarge: 1.12
        case .xxLarge: 1.24
        default: 1.35 // xxxLarge; larger sizes are capped by the widget
        }
    }
}

/// Paging state for one entry in one widget family.
private struct Paged {
    let pages: [String]
    let current: Int

    init(_ entry: FactEntry, family: WidgetFamily, typeSize: DynamicTypeSize) {
        pages = FactPager.pages(for: entry.fact.fact,
                                budget: PageBudget.chars(for: family, typeSize: typeSize))
        current = min(max(entry.page, 0), pages.count - 1)
    }

    var text: String { pages[current] }
    var hasMore: Bool { current < pages.count - 1 }
    var isPaged: Bool { pages.count > 1 }
}

/// Page dots (current = solid).
private struct PageDots: View {
    let paged: Paged
    var body: some View {
        if paged.isPaged {
            HStack(spacing: 4) {
                ForEach(0..<paged.pages.count, id: \.self) { i in
                    Circle()
                        .fill(.white.opacity(i == paged.current ? 0.95 : 0.35))
                        .frame(width: 5, height: 5)
                }
            }
            .accessibilityLabel("Page \(paged.current + 1) of \(paged.pages.count)")
        }
    }
}

/// "Continue reading" — next page of the same fact; on the last page, back to page 1.
private struct PageControl: View {
    let entry: FactEntry
    let paged: Paged
    var body: some View {
        if paged.isPaged {
            WidgetControl(
                intent: ShowPageIntent(factID: entry.fact.id, page: paged.hasMore ? paged.current + 1 : 0),
                systemImage: paged.hasMore ? "arrow.down" : "arrow.up.to.line",
                label: paged.hasMore ? "Continue reading" : "Back to start",
                active: paged.hasMore
            )
        }
    }
}

private struct BrandGlyph: View {
    var body: some View {
        Image("widget_glyph")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(height: 12)
            .foregroundStyle(.white.opacity(0.9))
            .accessibilityHidden(true)
    }
}

/// Round 30 pt control backed by an App Intent (runs without opening the app).
private struct WidgetControl<Intent: AppIntent>: View {
    let intent: Intent
    let systemImage: String
    let label: String
    var active = false

    var body: some View {
        Button(intent: intent) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.bold))
                .foregroundStyle(active ? Color.black.opacity(0.85) : .white)
                .frame(width: 30, height: 30)
                .background(active ? Color.white : Color.white.opacity(0.16), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .widgetAccentable()
    }
}

private extension FactEntry {
    var sourcesCount: Int { fact.sources?.count ?? 0 }
    var sourcesLabel: String { sourcesCount == 1 ? "1 source" : "\(sourcesCount) sources" }
}

private struct BookmarkControl: View {
    let entry: FactEntry
    var body: some View {
        WidgetControl(
            intent: ToggleBookmarkIntent(factID: entry.fact.id),
            systemImage: entry.isBookmarked ? "bookmark.fill" : "bookmark",
            label: entry.isBookmarked ? "Remove bookmark" : "Bookmark",
            active: entry.isBookmarked
        )
    }
}

private struct UnverifiedMark: View {
    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .font(.caption2.weight(.bold))
            .foregroundStyle(Color(red: 1, green: 0.75, blue: 0.36))
            .accessibilityLabel("Source not verified")
    }
}

/// Source chip that opens the page directly in Safari (no app launch).
private struct SourceLink: View {
    let source: FactSource

    private var domain: String {
        let d = source.domain.isEmpty ? (URL(string: source.url)?.host ?? "Source") : source.domain
        return d.hasPrefix("www.") ? String(d.dropFirst(4)) : d
    }

    var body: some View {
        let chip = HStack(spacing: 4) {
            Text(domain).font(WidgetType.sourceDetail.weight(.semibold)).lineLimit(1)
            Image(systemName: "arrow.up.right").font(.caption2.weight(.bold)).imageScale(.small)
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 9)
        .frame(height: 24)
        .background(.white.opacity(0.12), in: Capsule())
        .accessibilityLabel("Open source: \(source.publicationName ?? domain)")

        if let url = URL(string: source.url) {
            Link(destination: url) { chip }
        } else {
            chip
        }
    }
}

// MARK: - Guess first

/// Today's question on the Home Screen. Medium and large widgets answer in place
/// (AppIntent buttons, no app launch); the small widget asks and the tap opens the app.
/// After answering it shows the result and the fact's hook; "Read why" opens the app.
struct QuizWidgetView: View {
    let entry: FactEntry
    let quiz: Quiz
    @Environment(\.widgetFamily) private var family

    private var hook: String {
        let parts = entry.fact.hookAndBody
        return parts.hook ?? entry.fact.fact
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 10) {
            if family != .systemSmall {
                HStack(spacing: 6) {
                    Text(entry.categoryName ?? "Today's question")
                        .font(WidgetType.meta).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(entry.date, format: .dateTime.month(.abbreviated).day())
                        .font(WidgetType.meta).foregroundStyle(.white.opacity(0.6))
                }
            }
            if let answer = entry.answer {
                result(answer)
            } else {
                ask
            }
        }
        .padding(family == .systemSmall ? 14 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Ask

    @ViewBuilder
    private var ask: some View {
        Text(quiz.question)
            .font(WidgetType.fact(family == .systemLarge ? .title3 : .subheadline))
            .foregroundStyle(.white)
            .lineLimit(family == .systemSmall ? 5 : 3)
            .minimumScaleFactor(0.8)
            .widgetAccentable()
        Spacer(minLength: 4)
        if family == .systemSmall {
            HStack(spacing: 6) {
                BrandGlyph()
                Text("Tap to answer").font(WidgetType.meta).foregroundStyle(.white.opacity(0.8))
            }
        } else if family == .systemLarge {
            VStack(spacing: 8) { choiceButtons(height: 44) }
        } else {
            HStack(spacing: 8) { choiceButtons(height: 40) }
        }
    }

    @ViewBuilder
    private func choiceButtons(height: CGFloat) -> some View {
        ForEach(Array(quiz.choices.enumerated()), id: \.offset) { index, choice in
            Button(intent: AnswerQuizIntent(factID: entry.fact.id, choice: index)) {
                Text(choice)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, minHeight: height)
                    .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Answer: \(choice)")
            .widgetAccentable()
        }
    }

    // MARK: Result

    @ViewBuilder
    private func result(_ answer: QuizAnswer) -> some View {
        Label {
            Text(answer.correct ? "Right: \(quiz.correctChoice)" : "Not quite: it's \(quiz.correctChoice)")
        } icon: {
            Image(systemName: answer.correct ? "checkmark.circle.fill" : "lightbulb.fill")
        }
        .font(.subheadline.weight(.bold))
        .foregroundStyle(.white)
        .lineLimit(2)
        .minimumScaleFactor(0.8)
        .widgetAccentable()

        Text(family == .systemLarge ? entry.fact.fact : hook)
            .font(WidgetType.fact(family == .systemLarge ? .callout : .footnote))
            .foregroundStyle(.white.opacity(0.9))
            .lineLimit(family == .systemLarge ? 9 : (family == .systemSmall ? 3 : 2))
            .minimumScaleFactor(0.85)

        Spacer(minLength: 2)
        HStack(spacing: 8) {
            BrandGlyph()
            if family != .systemSmall {
                Text(entry.answeredDays == 1 ? "1 day" : "\(entry.answeredDays) days")
                    .font(WidgetType.meta).foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 4)
            Text("Read why ›").font(WidgetType.meta).foregroundStyle(.white)
        }
    }
}

// MARK: - Subviews for Different Sizes

struct SmallWidgetView: View {
    var entry: FactEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let paged = Paged(entry, family: family, typeSize: typeSize)
        VStack(alignment: .leading, spacing: 0) {
            FactText(text: paged.text, style: WidgetType.factStyle(for: family))
            Spacer(minLength: 6)
            HStack(spacing: 6) {
                if paged.isPaged { PageDots(paged: paged) } else { BrandGlyph() }
                Spacer(minLength: 2)
                PageControl(entry: entry, paged: paged)
                BookmarkControl(entry: entry)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct MediumWidgetView: View {
    var entry: FactEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let paged = Paged(entry, family: family, typeSize: typeSize)
        VStack(alignment: .leading, spacing: 0) {
            FactText(text: paged.text, style: WidgetType.factStyle(for: family))
            Spacer(minLength: 6)
            HStack(spacing: 8) {
                BrandGlyph()
                if paged.isPaged {
                    PageDots(paged: paged)
                } else {
                    Text(entry.sourcesLabel)
                        .font(WidgetType.meta)
                        .foregroundStyle(.white.opacity(0.8))
                }
                if entry.fact.sourceVerified == false { UnverifiedMark() }
                Spacer(minLength: 4)
                PageControl(entry: entry, paged: paged)
                BookmarkControl(entry: entry)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct LargeWidgetView: View {
    var entry: FactEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let paged = Paged(entry, family: family, typeSize: typeSize)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if let name = entry.categoryName {
                    Text(name).font(WidgetType.meta).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                }
                if entry.fact.sourceVerified == false { UnverifiedMark() }
                Spacer(minLength: 4)
                Text(entry.date, format: .dateTime.month(.abbreviated).day())
                    .font(WidgetType.meta)
                    .foregroundStyle(.white.opacity(0.6))
            }

            FactText(text: paged.text, style: WidgetType.factStyle(for: family))

            Spacer(minLength: 0)

            if let sources = entry.fact.sources, !sources.isEmpty {
                HStack(spacing: 6) {
                    ForEach(sources.prefix(2), id: \.self) { SourceLink(source: $0) }
                }
            }

            HStack(spacing: 8) {
                BrandGlyph()
                PageDots(paged: paged)
                Spacer(minLength: 4)
                PageControl(entry: entry, paged: paged)
                BookmarkControl(entry: entry)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Widget Definition
struct intermezzoWidget: Widget {
    let kind: String = "intermezzoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            intermezzoWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Fact of the Day")
        .description("One sourced fact a day. Read it in full, open its sources, and save it.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

// MARK: - Previews

private let previewFact: Fact = FactStore.released(FactStore.loadBestLocal()?.delivered ?? []).first
    ?? Fact(
        id: "crocodile-cardiac-system",
        categoryId: "life-sciences",
        topic: "FACT OF THE DAY",
        fact: "Unlike every other four-chambered heart animal, crocodiles have an active-right-to-left blood shunt that bypasses their lungs entirely.",
        deliveredAt: [],
        count: 2,
        sources: []
    )

#Preview(as: .systemSmall) {
    intermezzoWidget()
} timeline: {
    FactEntry(date: .now, fact: previewFact)
}

#Preview(as: .systemMedium) {
    intermezzoWidget()
} timeline: {
    FactEntry(date: .now, fact: previewFact)
}

#Preview(as: .accessoryRectangular) {
    intermezzoWidget()
} timeline: {
    FactEntry(date: .now, fact: previewFact, categoryName: "Space & Physics")
}

#Preview(as: .accessoryInline) {
    intermezzoWidget()
} timeline: {
    FactEntry(date: .now, fact: previewFact)
}

private let previewQuizFact: Fact = {
    var fact = previewFact
    fact.quiz = Quiz(question: "How many hearts does an octopus have?", choices: ["One", "Two", "Three"], answer: 2)
    return fact
}()

#Preview("Question", as: .systemMedium) {
    intermezzoWidget()
} timeline: {
    FactEntry(date: .now, fact: previewQuizFact, categoryName: "Life & Biology")
    FactEntry(date: .now, fact: previewQuizFact, categoryName: "Life & Biology",
              answer: QuizAnswer(day: Day(.now).iso, factID: previewQuizFact.id, choice: 2, correct: true, at: .now),
              answeredDays: 12)
}

#Preview(as: .systemLarge) {
    intermezzoWidget()
} timeline: {
    FactEntry(date: .now, fact: previewFact)
}
