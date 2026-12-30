//
//  Starburst.swift
//  PolyQuiz
//
//  The spiky cyan burst from the "Badge unlocked!" modal. Will also be
//  used by the "Perfect day!" screen.
//

import SwiftUI

/// Star shape behind badges and trophies.
struct BadgeStarburstShape: Shape {
    var points: Int = 14
    var innerRatio: CGFloat = 0.72

    /// Draws the star: every second point is closer to the middle.
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * innerRatio
        let count = points * 2

        for i in 0..<count {
            let angle = Double(i) * Double.pi / Double(points) - Double.pi / 2
            let radius = i.isMultiple(of: 2) ? outer : inner
            let point = CGPoint(
                x: center.x + CGFloat(cos(angle)) * radius,
                y: center.y + CGFloat(sin(angle)) * radius
            )
            if i == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

/// Burst with a white circle and an icon in the middle.
struct StarburstBadge: View {
    var icon: String = "star"

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)

            ZStack {
                BadgeStarburstShape().fill(Theme.cyan)
                BadgeStarburstShape().stroke(Theme.outline, style: StrokeStyle(lineWidth: 3, lineJoin: .round))

                Circle()
                    .fill(Theme.surface)
                    .overlay(Circle().stroke(Theme.outline, lineWidth: Theme.border))
                    .frame(width: side * 0.42, height: side * 0.42)

                Image(systemName: icon)
                    .font(.system(size: side * 0.18))
                    .foregroundStyle(Theme.ink)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

#Preview {
    StarburstBadge()
        .frame(width: 200, height: 200)
}
