import SwiftUI

// Shared building blocks. Each was previously copy-pasted (with drifting
// paddings/radii) across Card, CardRecentComponent, SavedView and AllFactsView.

// MARK: - Screen header

struct ScreenHeader: View {
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xxs) {
            Text(eyebrow.uppercased())
                .font(DSType.eyebrow)
                .tracking(DSType.eyebrowTracking)
                .foregroundStyle(DSColors.Accent.primary)
            Text(title)
                .font(DSType.display)
                .tracking(DSType.displayTracking)
                .foregroundStyle(DSColors.Text.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Section header

struct SectionHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(DSType.sectionTitle)
                .foregroundStyle(DSColors.Text.primary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            trailing
        }
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(title: String) {
        self.title = title
        self.trailing = EmptyView()
    }
}

// MARK: - Search field (glass)

struct DSSearchField: View {
    let placeholder: String
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: DSSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.medium))
                .foregroundStyle(DSColors.Text.secondary)

            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(.body)
                .foregroundStyle(DSColors.Text.primary)
                .focused(isFocused)
                .submitLabel(.search)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DSColors.Text.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, DSSpacing.md)
        .frame(minHeight: 48)
        .dsGlass(in: Capsule(), interactive: true)
    }
}

// MARK: - Pills

struct SourceCountPill: View {
    let count: Int

    var body: some View {
        Label("\(count) sources", systemImage: "books.vertical")
            .font(DSType.meta)
            .foregroundStyle(DSColors.Text.secondary)
            .padding(.horizontal, DSSpacing.sm)
            .frame(height: 30)
            .background(DSColors.Surface.secondary, in: Capsule())
    }
}

struct UnverifiedBadge: View {
    var body: some View {
        Label("Unverified", systemImage: "exclamationmark.triangle.fill")
            .font(DSType.meta)
            .foregroundStyle(DSColors.Status.warning)
            .padding(.horizontal, DSSpacing.sm)
            .frame(height: 30)
            .background(DSColors.Status.warningTint, in: Capsule())
    }
}

// MARK: - Bookmark button

/// Haptic + toggle, same as before. Motion: the symbol itself replaces and bounces
/// on the same frame as the haptic (causality + harmony), instead of a timer-driven scale.
/// Visual: 36pt circle with a 44pt hit target (HIG minimum).
struct BookmarkButton: View {
    let fact: Fact
    @Environment(BookmarkManager.self) private var bookmarkManager

    var body: some View {
        let isBookmarked = bookmarkManager.isBookmarked(fact)
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(DSMotion.standard) {
                bookmarkManager.toggleBookmark(fact)
            }
        } label: {
            Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isBookmarked ? DSColors.Accent.primary : DSColors.Text.primary)
                .contentTransition(.symbolEffect(.replace.downUp))
                .symbolEffect(.bounce.down, value: isBookmarked)
                .frame(width: 36, height: 36)
                .background(isBookmarked ? DSColors.Accent.tint : DSColors.Surface.secondary, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.9))
        .accessibilityLabel(isBookmarked ? "Remove bookmark" : "Bookmark")
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: DSSpacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(DSColors.Accent.primary)
                .frame(width: 72, height: 72)
                .background(DSColors.Accent.tint, in: Circle())

            VStack(spacing: DSSpacing.xs) {
                Text(title)
                    .font(DSType.sectionTitle)
                    .foregroundStyle(DSColors.Text.primary)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(DSColors.Text.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, DSSpacing.xxl)
        .padding(.vertical, DSSpacing.xxl)
        .frame(maxWidth: .infinity)
    }
}
