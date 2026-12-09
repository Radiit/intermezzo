import SwiftUI

// MARK: - Model helpers

extension Fact {
    @MainActor var category: Category? {
        FactLoader.shared.categories.first { $0.id == categoryId }
    }

    @MainActor var categoryName: String {
        category?.name ?? "Fact"
    }
}

extension Category: Identifiable {}

extension Category {
    var tint: Color { Color(hex: color) }
}

// MARK: - Category swatch

/// Small square of category color. Used as the leading image in list rows and
/// as category tiles — color identifies the category without a text label.
struct CategorySwatch: View {
    let color: Color
    var size: CGFloat = 44

    var body: some View {
        CategoryFill(color: color)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.xs, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - Fact row (lists)

/// Standard list row: category swatch + 3-line serif preview + category caption.
/// Used inside `List` so rows get native swipe actions, context menus and selection.
struct FactRow: View {
    let fact: Fact
    /// Hidden inside a single-category list, where it would repeat on every row.
    var showsCategory = true
    /// Short date shown before the category, e.g. "Thu 26" in the archive.
    var dateCaption: String? = nil
    @Environment(BookmarkManager.self) private var bookmarkManager
    @State private var collection = CollectedFacts.shared

    var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.sm) {
            CategorySwatch(color: fact.color)
                .overlay {
                    if collection.isGold(fact) {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(DSColors.Gold.primary, lineWidth: 2.5)
                            .padding(-3)
                    }
                }
            VStack(alignment: .leading, spacing: DSSpacing.xxs) {
                Text(fact.fact)
                    .font(DSType.cardFact)
                    .foregroundStyle(DSColors.Text.primary)
                    .lineLimit(3)
                HStack(spacing: 6) {
                    if let dateCaption { Text(dateCaption).fontWeight(.semibold) }
                    if showsCategory { Text(fact.categoryName) }
                    if bookmarkManager.isBookmarked(fact) {
                        Image(systemName: "bookmark.fill")
                            .foregroundStyle(DSColors.Accent.primary)
                            .accessibilityLabel("Saved")
                    }
                    if collection.isGold(fact) {
                        Text("Gold")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(DSColors.Gold.onTint)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(DSColors.Gold.tint, in: Capsule())
                            .overlay(Capsule().strokeBorder(DSColors.Gold.primary.opacity(0.6), lineWidth: 1))
                    }
                    if fact.sourceVerified == false {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(DSColors.Status.warning)
                            .accessibilityLabel("Source not verified")
                    }
                }
                .font(.footnote)
                .foregroundStyle(DSColors.Text.secondary)
            }
        }
        .padding(.vertical, DSSpacing.xxs)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Fact detail (pushed)

/// Reading a fact is content navigation, so it is pushed onto the stack
/// (back button + edge swipe) rather than presented as a modal sheet.
struct FactDetailView: View {
    let fact: Fact
    @Environment(BookmarkManager.self) private var bookmarkManager
    @State private var collection = CollectedFacts.shared

    /// "Today" for today's fact (a past date on it reads as "this is old"),
    /// otherwise the day the fact was released. Undated facts show nothing.
    private var dateLabel: String? {
        if DailyPick.pinnedFact(for: Day.today(), in: FactLoader.shared.facts)?.id == fact.id { return "Today" }
        return fact.releaseDay?.date()?.formatted(.dateTime.month(.wide).day().year())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.section) {
                // Category gradient header carries the color; the nav title names it.
                Group {
                    if fact.image?.imageURL != nil {
                        FactPhoto(fact: fact, height: 210)
                    } else {
                        CategoryMesh(color: fact.color, scrim: false)
                            .frame(height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
                    }
                }
                    .overlay(alignment: .bottomLeading) {
                        if let label = dateLabel {
                            Text(label)
                                .font(DSType.meta)
                                .foregroundStyle(.white)
                                .padding(.horizontal, DSSpacing.sm)
                                .padding(.vertical, 5)
                                .background(.black.opacity(0.55), in: Capsule())
                                .padding(DSSpacing.sm)
                        }
                    }
                    .accessibilityHidden(true)

                if let image = fact.image {
                    PhotoCredit(image: image)
                        .padding(.top, -DSSpacing.md)
                }

                if let day = collection.goldDay(of: fact) {
                    Label("Gold card · \(PackReveal.dayText(day))", systemImage: "crown.fill")
                        .font(DSType.meta)
                        .foregroundStyle(DSColors.Gold.onTint)
                        .padding(.horizontal, DSSpacing.sm)
                        .padding(.vertical, 6)
                        .background(DSColors.Gold.tint, in: Capsule())
                        .overlay(Capsule().strokeBorder(DSColors.Gold.primary, lineWidth: 1.5))
                }

                if let quiz = fact.validQuiz, let answer = QuizState.shared.answer(for: fact) {
                    Label {
                        Text("\(quiz.question) You said \(quiz.choices[answer.choice])"
                             + (answer.correct ? ". Right." : ". The answer is \(quiz.correctChoice)."))
                    } icon: {
                        Image(systemName: answer.correct ? "checkmark.circle.fill" : "lightbulb.fill")
                            .foregroundStyle(DSColors.Accent.primary)
                    }
                    .font(.footnote)
                    .foregroundStyle(DSColors.Text.secondary)
                }

                Text(fact.fact)
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(DSColors.Text.primary)
                    .lineSpacing(5)
                    .textSelection(.enabled)

                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    if let quote = fact.sourceQuote, !quote.isEmpty {
                        SourceQuoteBlock(quote: quote, source: fact.sources?.first)
                    }
                    CheckStatusLine(fact: fact)
                }

                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    SectionHeader(title: "Sources")
                    CardSourcesComponent(fact: fact)
                }

                HonestyFooter(fact: fact)
            }
            .readableWidth()
            .padding(.horizontal, DSSpacing.gutter)
            .padding(.vertical, DSSpacing.md)
        }
        .background(DSColors.Background.primary)
        .navigationTitle(fact.categoryName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    ShareLink(item: FactShareImage(fact: fact),
                              message: Text(fact.shareText),
                              preview: SharePreview(fact.categoryName, image: Image(systemName: "text.quote"))) {
                        Label("Share as Image", systemImage: "photo")
                    }
                    ShareLink(item: fact.shareText) {
                        Label("Share as Text", systemImage: "text.quote")
                    }
                } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                let saved = bookmarkManager.isBookmarked(fact)
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    bookmarkManager.toggleBookmark(fact)
                } label: {
                    Label(saved ? "Remove from Saved" : "Save",
                          systemImage: saved ? "bookmark.fill" : "bookmark")
                }
            }
        }
    }
}

// MARK: - Layout

extension View {
    /// Caps line length for comfortable reading on iPad / landscape (≈ 70 characters).
    func readableWidth(_ max: CGFloat = 680) -> some View {
        frame(maxWidth: max, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}
