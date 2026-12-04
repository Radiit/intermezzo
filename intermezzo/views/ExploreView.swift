import SwiftUI

/// Explore tab: browse by category (hierarchical drill-down).
/// Replaces the filter chips that used to re-shuffle the Home screen.
struct ExploreView: View {
    private var facts: [Fact] { FactLoader.shared.facts }

    private var categories: [(category: Category, count: Int)] {
        FactLoader.shared.categories.compactMap { category in
            let count = facts.filter { $0.categoryId == category.id }.count
            return count > 0 ? (category, count) : nil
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
                            Label("All Facts", systemImage: "square.grid.2x2")
                                .font(.headline)
                            Spacer()
                            Text("\(facts.count)")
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

                    LazyVGrid(columns: columns, spacing: DSSpacing.sm) {
                        ForEach(categories, id: \.category.id) { item in
                            NavigationLink(value: FactList.category(item.category)) {
                                CategoryTile(category: item.category, count: item.count)
                            }
                            .buttonStyle(PressableButtonStyle())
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

private struct CategoryTile: View {
    let category: Category
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xxs) {
            Spacer(minLength: 0)
            Text(category.name)
                .font(.headline)
                .multilineTextAlignment(.leading)
            Text(count == 1 ? "1 fact" : "\(count) facts")
                .font(.subheadline)
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(DSSpacing.md)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .bottomLeading)
        .background(CategoryMesh(color: category.tint))
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Fact list (all / one category)

enum FactList: Hashable {
    case all
    case category(Category)

    var title: String {
        switch self {
        case .all: "All Facts"
        case .category(let c): c.name
        }
    }

    @MainActor func facts() -> [Fact] {
        switch self {
        case .all: FactLoader.shared.facts
        case .category(let c): FactLoader.shared.facts.filter { $0.categoryId == c.id }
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
