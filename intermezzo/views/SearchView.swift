import SwiftUI

/// Search tab (iOS 26 `Tab(role: .search)`): searches every fact.
/// Before typing, suggests categories to jump into.
struct SearchView: View {
    @State private var query = ""

    private var results: [Fact] {
        FactLoader.shared.facts.filter { $0.matches(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    Section("Browse") {
                        ForEach(FactLoader.shared.categories) { category in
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
                    ForEach(results) { fact in
                        NavigationLink(value: fact) {
                            FactRow(fact: fact)
                        }
                        .factContextMenu(fact)
                    }
                }
            }
            .listStyle(.plain)
            .overlay {
                if !query.isEmpty && results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle("Search")
            .searchable(text: $query, prompt: "Facts, topics, categories")
            .navigationDestination(for: FactList.self) { FactListView(list: $0) }
            .navigationDestination(for: Fact.self) { FactDetailView(fact: $0) }
        }
    }
}
