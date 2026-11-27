import SwiftUI

struct AllFactsView: View {
    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool

    private var allFacts: [Fact] {
        FactLoader.shared.facts
    }

    private var filteredFacts: [Fact] {
        if searchText.isEmpty {
            return allFacts
        } else {
            return allFacts.filter { fact in
                fact.fact.localizedCaseInsensitiveContains(searchText) ||
                fact.topic.localizedCaseInsensitiveContains(searchText) ||
                fact.displayTitle.localizedCaseInsensitiveContains(searchText)
            }
        }
    }

    var body: some View {
        ZStack {
            DSBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.lg) {
                    ScreenHeader(eyebrow: "Explore", title: "All Facts")
                        .padding(.horizontal, DSSpacing.gutter)

                    DSSearchField(placeholder: "Search facts", text: $searchText, isFocused: $isSearchFocused)
                        .padding(.horizontal, DSSpacing.gutter)

                    // Content
                    if filteredFacts.isEmpty {
                        EmptyStateView(
                            systemImage: "doc.text.magnifyingglass",
                            title: "No Results Found",
                            message: "We couldn't find any facts matching \"\(searchText)\". Try another query."
                        )
                    } else {
                        VStack(spacing: DSSpacing.sm) {
                            ForEach(filteredFacts) { fact in
                                Card(fact: fact)
                            }
                        }
                        .padding(.horizontal, DSSpacing.gutter)
                    }
                }
                .padding(.top, DSSpacing.xs)
                .padding(.bottom, DSSpacing.xl)
            }
        }
        .navigationTitle("All Facts")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        AllFactsView()
            .environment(BookmarkManager.shared)
    }
    .preferredColorScheme(.dark)
}
