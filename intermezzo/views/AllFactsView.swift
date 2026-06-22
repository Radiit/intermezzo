import SwiftUI

struct AllFactsView: View {
    @State private var searchText = ""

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
            DSColors.Background.primary
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Explore")
                            .font(.callout.bold())
                            .foregroundStyle(DSColors.Accent.primary)

                        Text("All Facts")
                            .font(.largeTitle.bold())
                            .foregroundStyle(DSColors.Text.primary)
                    }
                    .padding(.horizontal, 18)

                    // Search
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline)
                            .foregroundColor(DSColors.Text.secondary)

                        TextField("Search facts...", text: $searchText)
                            .textFieldStyle(.plain)
                            .font(.subheadline)
                            .foregroundStyle(DSColors.Text.primary)

                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(DSColors.Text.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(DSColors.Surface.primary)
                    .cornerRadius(12)
                    .padding(.horizontal, 18)

                    // Content
                    if filteredFacts.isEmpty {
                        noResultsView
                    } else {
                        VStack(spacing: 16) {
                            ForEach(filteredFacts) { fact in
                                Card(fact: fact)
                                    .scrollTransition { content, phase in
                                        content
                                            .opacity(phase.isIdentity ? 1.0 : 0.8)
                                            .scaleEffect(phase.isIdentity ? 1.0 : 0.96)
                                    }
                            }
                        }
                        .padding(.horizontal, 18)
                    }
                }
                .padding(.vertical, 20)
            }
        }
        .navigationTitle("All Facts")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var noResultsView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(DSColors.Surface.secondary)
                    .frame(width: 80, height: 80)
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 30))
                    .foregroundStyle(DSColors.Text.secondary)
            }
            .padding(.top, 40)

            Text("No Results Found")
                .font(.headline)
                .foregroundStyle(DSColors.Text.primary)

            Text("We couldn't find any facts matching \"\(searchText)\". Try another query.")
                .font(.subheadline)
                .foregroundStyle(DSColors.Text.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

#Preview {
    NavigationStack {
        AllFactsView()
            .environment(BookmarkManager.shared)
    }
    .preferredColorScheme(.dark)
}
