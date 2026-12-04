import SwiftUI

enum Theme {
    // Brand colors
    static let navy    = Color(red: 0.149, green: 0.208, blue: 0.412)
    static let cyan    = Color(red: 0.184, green: 0.902, blue: 0.941)
    static let success = Color(red: 0.122, green: 0.651, blue: 0.290)
    static let danger  = Color(red: 0.894, green: 0.000, blue: 0.169)
    static let warning = Color(red: 0.961, green: 0.639, blue: 0.000)

    static let background = Color(.systemGroupedBackground)           // light grey page
    static let surface    = Color(.secondarySystemGroupedBackground)  // white cards
    static let highlight  = cyan.opacity(0.15)                        // light-cyan cards
    static let ink        = Color.primary                             // borders, shadows, text
    static let muted      = Color(.systemGray5)                       // disabled answers

    // Sizes
    static let radius: CGFloat = 10
    static let border: CGFloat = 1.5
    static let shadowOffset: CGFloat = 3
}

// MARK: - Card

struct PQCard: ViewModifier {
    var fill: Color = Theme.surface
    var shadow: Bool = true

    func body(content: Content) -> some View {
        content
            .background(fill, in: .rect(cornerRadius: Theme.radius))
            .background(fill, in: .rect(cornerRadius: Theme.radius))
            .background(Theme.surface, in: .rect(cornerRadius: Theme.radius))   // solid layer so the shadow doesn't show through
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .stroke(Theme.ink, lineWidth: Theme.border)
            )
            .background(
                RoundedRectangle(cornerRadius: Theme.radius)
                    .fill(Theme.ink)
                    .offset(x: Theme.shadowOffset, y: Theme.shadowOffset)
                    .opacity(shadow ? 1 : 0)
            )
    }
}

extension View {
    func pqCard(fill: Color = Theme.surface, shadow: Bool = true) -> some View {
        modifier(PQCard(fill: fill, shadow: shadow))
    }
}

#Preview("Card") {
    VStack(spacing: 16) {
        Text("Normal card")
            .frame(maxWidth: .infinity)
            .padding()
            .pqCard()

        Text("4 8 2 1")
            .font(.largeTitle.bold())
            .frame(maxWidth: .infinity)
            .padding()
            .pqCard(fill: Theme.highlight)
    }
    .padding()
    .background(Theme.background)
}
