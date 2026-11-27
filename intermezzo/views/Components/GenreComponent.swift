//
//  GenreComponent.swift
//  intermezzo
//
//  Created by Raditya Aydin on 16/06/26.
//

import SwiftUI

struct CategoryItem: Identifiable {
    let id: String
    let name: String
    let color: Color
}

struct GenreComponent: View {
    @Binding var selectedGenre: String
    
    private var categoriesList: [CategoryItem] {
        var list = [CategoryItem(id: "All", name: "All", color: DSColors.Accent.primary)]
        let facts = FactLoader.shared.facts
        for cat in FactLoader.shared.categories {
            let count = facts.filter { $0.categoryId == cat.id }.count
            if count >= 3 {
                list.append(CategoryItem(id: cat.id, name: cat.name, color: Color(hex: cat.color)))
            }
        }
        return list
    }

    @Namespace private var selection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DSSpacing.xs) {
                    ForEach(categoriesList) { item in
                        let isSelected = selectedGenre == item.id
                        Button {
                            withAnimation(reduceMotion ? nil : DSMotion.standard) {
                                selectedGenre = item.id
                            }
                        } label: {
                            Text(item.name)
                                .font(DSType.meta)
                                .foregroundStyle(selectedForeground(for: item, isSelected: isSelected))
                            .padding(.horizontal, DSSpacing.md)
                            .frame(height: 36)
                            .background {
                                // One pill that travels between chips — state change reads as motion, not a swap.
                                // Category color lives in the selected state only (dithered),
                                // instead of a dot on every chip.
                                if isSelected {
                                    selectedFill(for: item)
                                        .clipShape(Capsule())
                                        .matchedGeometryEffect(id: "selected-chip", in: selection)
                                }
                            }
                            .modifier(UnselectedGlass(isSelected: isSelected))
                        }
                        .buttonStyle(PressableButtonStyle())
                        .id(item.id)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, DSSpacing.gutter) // Match parent gutter for "overflow" effect
                .padding(.vertical, DSSpacing.xxs)
            }
            .scrollClipDisabled()
            .sensoryFeedback(.selection, trigger: selectedGenre)
            .onChange(of: selectedGenre) { _, newValue in
                withAnimation(reduceMotion ? nil : DSMotion.standard) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
    }
}

private extension GenreComponent {
    @ViewBuilder
    func selectedFill(for item: CategoryItem) -> some View {
        if item.id == "All" {
            DSColors.inverseFill
        } else {
            DitherFill(color: item.color)
        }
    }

    func selectedForeground(for item: CategoryItem, isSelected: Bool) -> Color {
        guard isSelected else { return DSColors.Text.primary }
        return item.id == "All" ? DSColors.onInverse : DSColors.Text.onAccent
    }
}

/// Unselected chips are glass; the selected chip is a solid inverse fill for contrast.
private struct UnselectedGlass: ViewModifier {
    let isSelected: Bool
    func body(content: Content) -> some View {
        if isSelected {
            content
        } else {
            content.dsGlass(in: Capsule(), interactive: true)
        }
    }
}

#Preview {
    GenreComponent(selectedGenre: .constant("All"))
        .preferredColorScheme(.dark)
}
