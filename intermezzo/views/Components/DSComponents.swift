import SwiftUI

// Shared building blocks. Each was previously copy-pasted (with drifting
// paddings/radii) across Card, CardRecentComponent, SavedView and AllFactsView.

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

// MARK: - Pills

struct SourceCountPill: View {
    let count: Int

    var body: some View {
        Label(count == 1 ? "1 source" : "\(count) sources", systemImage: "books.vertical")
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

// MARK: - Sharing & context menu

extension Fact {
    /// Plain text for the share sheet: the fact, its first source, the app name.
    var shareText: String {
        var text = fact
        if let url = sources?.first?.url, !url.isEmpty { text += "\n\nSource: \(url)" }
        return text + "\n\n— Intermezzos"
    }
}

/// Long-press actions shared by every fact card: bookmark, share, open source.
private struct FactContextMenu: ViewModifier {
    let fact: Fact
    @Environment(BookmarkManager.self) private var bookmarkManager

    func body(content: Content) -> some View {
        content.contextMenu {
            let saved = bookmarkManager.isBookmarked(fact)
            Button {
                bookmarkManager.toggleBookmark(fact)
            } label: {
                Label(saved ? "Remove Bookmark" : "Bookmark", systemImage: saved ? "bookmark.slash" : "bookmark")
            }
            ShareLink(item: fact.shareText) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            if let source = fact.sources?.first, let url = URL(string: source.url) {
                Link(destination: url) {
                    Label("Open \(source.publicationName ?? source.domain)", systemImage: "safari")
                }
            }
        }
    }
}

extension View {
    func factContextMenu(_ fact: Fact) -> some View {
        modifier(FactContextMenu(fact: fact))
    }
}

// MARK: - Labels

/// "2 sources ›" — text first, icon after.
struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon.imageScale(.small)
        }
    }
}
