//
//  GenreComponent.swift
//  intermezzo
//
//  Created by Raditya Aydin on 16/06/26.
//

import SwiftUI

struct GenreComponent: View {
    private let genres = ["All", "Biology", "Physics", "History", "Space", "Art", "Math", "Philosophy"]

    @State private var selectedGenre = "All"

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(genres, id: \.self) { genre in
                    Button {
                        selectedGenre = genre
                    } label: {
                        Text(genre)
                            .font(.caption2.bold())
                            .foregroundColor(
                                selectedGenre == genre
                                ? DSColors.Text.onAccent
                                : DSColors.Text.primary
                            )
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .background(
                                selectedGenre == genre
                                ? DSColors.Accent.primary
                                : DSColors.Surface.secondary
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18) // Match parent horizontal padding for "overflow" effect
        }
    }
}

#Preview {
    GenreComponent()
        .preferredColorScheme(.dark)
}
