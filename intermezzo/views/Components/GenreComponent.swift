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
    var rotationOffset: Int = 0
    
    private var categoriesList: [CategoryItem] {
        var list = [CategoryItem(id: "All", name: "All", color: DSColors.Accent.primary)]
        let facts = FactLoader.shared.facts
        for cat in FactLoader.shared.categories {
            let count = facts.filter { $0.categoryId == cat.id }.count
            if count >= 3 {
                list.append(CategoryItem(id: cat.id, name: cat.name, color: Color(hex: cat.color)))
            }
        }
        if list.count > 1 {
            let items = Array(list.dropFirst())
            let offset = rotationOffset % items.count
            let rotated = Array(items[offset...] + items[..<offset])
            list = [list[0]] + rotated
        }
        return list
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categoriesList) { item in
                    Button {
                        selectedGenre = item.id
                    } label: {
                        Text(item.name)
                            .font(.caption2.bold())
                            .foregroundColor(
                                selectedGenre == item.id
                                ? DSColors.Text.onAccent
                                : DSColors.Text.primary
                            )
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .background(
                                selectedGenre == item.id
                                ? item.color
                                : DSColors.Surface.secondary
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
            }
            .padding(.horizontal, 18) // Match parent horizontal padding for "overflow" effect
        }
    }
}

struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

#Preview {
    GenreComponent(selectedGenre: .constant("All"))
        .preferredColorScheme(.dark)
}
