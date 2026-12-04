import SwiftUI

/// Explore tab: browse the collection by category (hierarchical drill-down).
/// Only collected facts open; every category shows how much of it is collected,
/// so the rest of the library is something to look forward to, not a list to binge.
struct ExploreView: View {
    @State private var collection = CollectedFacts.shared

    private var facts: [Fact] { FactLoader.shared.facts }
    private var collectedCount: Int { collection.filter(facts).count }

    private var categories: [(category: Category, collected: Int, total: Int)] {
        let progress = FactCollection.progress(of: facts, collected: collection.ids)
        return FactLoader.shared.categories.compactMap { category in
            guard let p = progress[category.id], p.total > 0 else { return nil }
            return (category, p.collected, p.total)
        }
    }

    private let columns = [GridItem(.adaptive(minimum: 160), spacing: DSSpacing.sm)]

    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.lg) {
                    NavigationLink(value: FactList.all) {
                        HStack {
                            Label("Your Collection", systemImage: "square.stack")
                                .font(.headline)
                            Spacer()
                            Text("\(collectedCount) of \(facts.count)")
                                .monospacedDigit()
                                .foregroundStyle(DSColors.Text.secondary)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(DSColors.Text.tertiary)
                        }
                        .foregroundStyle(DSColors.Text.primary)
                        .padding(DSSpacing.md)
                        .frame(minHeight: 44)
                        .dsCard(radius: DSRadius.sm)
                    }
                    .buttonStyle(PressableButtonStyle(scale: 0.98))
                    .disabled(collectedCount == 0)

                    if collectedCount < facts.count {
                        Text("Every day adds a fact to your collection.")
                            .font(.footnote)
                            .foregroundStyle(DSColors.Text.secondary)
                    }

                    LazyVGrid(columns: columns, spacing: DSSpacing.sm) {
                        ForEach(categories, id: \.category.id) { item in
                            if item.collected > 0 {
                                NavigationLink(value: FactList.category(item.category)) {
                                    CategoryTile(category: item.category, collected: item.collected, total: item.total)
                                }
                                .buttonStyle(PressableButtonStyle())
                            } else {
                                CategoryTile(category: item.category, collected: 0, total: item.total)
                            }
                        }
                    }
                }
                .readableWidth(900)
                .padding(.horizontal, DSSpacing.gutter)
                .padding(.bottom, DSSpacing.xl)
            }
            .background(DSBackground())
            .navigationTitle("Explore")
            .navigationDestination(for: FactList.self) { FactListView(list: $0) }
            .navigationDestination(for: Fact.self) { FactDetailView(fact: $0) }
        }
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "debugExploreAll") { path.append(FactList.all) } }
        #endif
    }
}

/// A category and how much of it is collected. With nothing collected yet it is
/// shown locked: muted, with a lock, and it does not open.
private struct CategoryTile: View {
    let category: Category
    let collected: Int
    let total: Int

    private var locked: Bool { collected == 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xxs) {
            if locked {
                Image(systemName: "lock.fill")
                    .font(.subheadline)
                    .opacity(0.85)
            }
            Spacer(minLength: 0)
            Text(category.name)
                .font(.headline)
                .multilineTextAlignment(.leading)
            Text("\(collected) of \(total)")
                .font(.subheadline)
                .monospacedDigit()
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(DSSpacing.md)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .bottomLeading)
        .background(CategoryMesh(color: category.tint).saturation(locked ? 0.15 : 1).opacity(locked ? 0.55 : 1))
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(locked ? "\(category.name), locked, \(total) facts to collect"
                                   : "\(category.name), \(collected) of \(total) collected")
    }
}

// MARK: - Fact list (all / one category)

enum FactList: Hashable {
    case all
    case category(Category)

    var title: String {
        switch self {
        case .all: "Your Collection"
        case .category(let c): c.name
        }
    }

    /// Collected facts only.
    @MainActor func facts() -> [Fact] {
        let collected = CollectedFacts.shared.filter(FactLoader.shared.facts)
        switch self {
        case .all: return collected
        case .category(let c): return collected.filter { $0.categoryId == c.id }
        }
    }
}

/// Native list: rows get swipe-to-save, context menus, and standard push behaviour.
struct FactListView: View {
    let list: FactList
    @Environment(BookmarkManager.self) private var bookmarkManager

    var body: some View {
        List(list.facts()) { fact in
            NavigationLink(value: fact) {
                FactRow(fact: fact, showsCategory: list == .all)
            }
            .swipeActions(edge: .leading) {
                let saved = bookmarkManager.isBookmarked(fact)
                Button {
                    bookmarkManager.toggleBookmark(fact)
                } label: {
                    Label(saved ? "Unsave" : "Save", systemImage: saved ? "bookmark.slash" : "bookmark")
                }
                .tint(DSColors.Accent.primary)
            }
            .factContextMenu(fact)
        }
        .listStyle(.plain)
        .navigationTitle(list.title)
    }
}
