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

extension Fact {
    /// Editorial split: the first sentence as a hook, the rest as body.
    /// Falls back to no hook when the first sentence is too long to headline.
    var hookAndBody: (hook: String?, body: String) {
        let chars = Array(fact)
        for i in chars.indices where ".!?".contains(chars[i]) {
            let next = i + 1
            guard next < chars.count, chars[next] == " " else { continue }
            let hook = String(chars[...i]).trimmingCharacters(in: .whitespaces)
            let rest = String(chars[next...]).trimmingCharacters(in: .whitespaces)
            guard hook.count >= 20, hook.count <= 120, !rest.isEmpty else { break }
            return (hook, rest)
        }
        return (nil, fact)
    }
}

extension Category: Identifiable {}

extension Category {
    var tint: Color { Color(hex: color) }
}

// MARK: - Dither tile

/// Small square of category dither. Used as the leading image in list rows and
/// as category tiles — color identifies the category without a text label.
struct DitherTile: View {
    let color: Color
    var size: CGFloat = 44

    var body: some View {
        DitherFill(color: color)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.xs, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - Fact row (lists)

/// Standard list row: dither tile + 3-line serif preview + category caption.
/// Used inside `List` so rows get native swipe actions, context menus and selection.
struct FactRow: View {
    let fact: Fact
    /// Hidden inside a single-category list, where it would repeat on every row.
    var showsCategory = true
    @Environment(BookmarkManager.self) private var bookmarkManager

    var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.sm) {
            DitherTile(color: fact.color)
            VStack(alignment: .leading, spacing: DSSpacing.xxs) {
                Text(fact.fact)
                    .font(DSType.cardFact)
                    .foregroundStyle(DSColors.Text.primary)
                    .lineLimit(3)
                HStack(spacing: 6) {
                    if showsCategory { Text(fact.categoryName) }
                    if bookmarkManager.isBookmarked(fact) {
                        Image(systemName: "bookmark.fill")
                            .foregroundStyle(DSColors.Accent.primary)
                            .accessibilityLabel("Saved")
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.section) {
                // Category dither header carries the color; the nav title names it.
                DitherMesh(color: fact.color, scrim: false)
                    .frame(height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        if let date = fact.releaseDay?.date() {
                            Text(date, format: .dateTime.month(.wide).day().year())
                                .font(DSType.meta)
                                .foregroundStyle(.white.opacity(0.9))
                                .padding(DSSpacing.md)
                        }
                    }
                    .accessibilityHidden(true)

                Text(fact.fact)
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(DSColors.Text.primary)
                    .lineSpacing(5)
                    .textSelection(.enabled)

                if fact.sourceVerified == false {
                    Label("One or more sources could not be reached when this fact was checked.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(DSColors.Status.warning)
                }

                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    SectionHeader(title: "Sources")
                    CardSourcesComponent(fact: fact)
                }

                Text("AI-drafted and checked automatically. It can still be wrong — tap a source to see for yourself.")
                    .font(.footnote)
                    .foregroundStyle(DSColors.Text.secondary)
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
                ShareLink(item: fact.shareText) {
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
