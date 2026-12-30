//
//  Avatar.swift
//  PolyQuiz
//
//  Created by Hussain Alaali on 29/11/2026.
//

import SwiftUI

/// Round person icon.
struct AvatarView: View {
    let name: String
    var systemImage: String = "person.crop.circle.fill"
    var size: CGFloat = 48

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.highlight)
                .frame(width: size, height: size)

            Image(systemName: systemImage)
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.65, height: size * 0.65)
                .foregroundStyle(Color.navyLink)
        }
        .accessibilityLabel(Text(name))
    }
}
