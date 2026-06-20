//
//  CardOfTheDay.swift
//  intermezzo
//
//  Created by Raditya Aydin on 20/06/26.
//

import SwiftUI

struct CardOtdComponent {
    var body: some View {
        VStack {
            HStack {
                Image("profile")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(.white, lineWidth: 3)
                    )
                    .shadow(radius: 5)
            }
        }
    }
    
}


#Preview {
    CardHeroComponent()
        .preferredColorScheme(.dark)
}
