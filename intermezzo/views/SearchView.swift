import SwiftUI

/// Search tab (iOS 26 `Tab(role: .search)`): searches the collection.
/// Facts not collected yet never show, but a match among them is counted, so
/// people know there is more to come. Before typing, suggests categories to jump into.
struct SearchView: View {
    @State private var query = ""
    @State private var collection = CollectedFacts.shared

    private var results: (found: [Fact], locked: Int) {
        CollectionSearch.results(in: FactLoader.shared.facts, query: query, collected: collection.ids)
    }

    /// Categories with at least one collected fact.
    private var browsable: [Category] {
        let progress = FactCollection.progress(of: FactLoader.shared.facts, collected: collection.ids)
        return FactLoader.shared.categories.filter { (progress[$0.id]?.collected ?? 0) > 0 }
    }

    var body: some View {
        let results = results
        NavigationStack {
            List {
                if query.isEmpty {
                    Section("Browse your collection") {
                        ForEach(browsable) { category in
                            NavigationLink(value: FactList.category(category)) {
                                Label {
                                    Text(category.name)
                                } icon: {
                                    CategorySwatch(color: category.tint, size: 28)
                                }
                            }
                        }
                    }
                } else {
                    ForEach(results.found) { fact in
                        NavigationLink(value: fact) {
                            FactRow(fact: fact)
                        }
                        .factContextMenu(fact)
                    }
                    if results.locked > 0 && !results.found.isEmpty {
                        LockedMatchesRow(count: results.locked)
                    }
                }
            }
            .listStyle(.plain)
            .overlay {
                if !query.isEmpty && results.found.isEmpty {
                    if results.locked > 0 {
                        ContentUnavailableView {
                            Label("Not in Your Collection Yet", systemImage: "lock")
                        } description: {
                            Text(results.locked == 1
                                 ? "1 fact matches, but you haven't collected it. Every day adds one."
                                 : "\(results.locked) facts match, but you haven't collected them. Every day adds one.")
                        }
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                }
            }
            .navigationTitle("Search")
            .searchable(text: $query, prompt: "Your facts, topics, categories")
            .navigationDestination(for: FactList.self) { FactListView(list: $0) }
            .navigationDestination(for: Fact.self) { FactDetailView(fact: $0) }
        }
        #if DEBUG
        .task { if let q = UserDefaults.standard.string(forKey: "debugSearch") { query = q } }
        #endif
    }
}

/// Quiet last row: how many more facts match outside the collection.
private struct LockedMatchesRow: View {
    let count: Int

    var body: some View {
        Label(count == 1 ? "1 more in facts you haven't collected yet"
                         : "\(count) more in facts you haven't collected yet",
              systemImage: "lock")
            .font(.footnote)
            .foregroundStyle(DSColors.Text.secondary)
            .listRowSeparator(.hidden)
    }
}
