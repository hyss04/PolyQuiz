import SwiftUI

enum Theme {
    static let navy    = Color(red: 0.149, green: 0.208, blue: 0.412)
    static let cyan    = Color(red: 0.184, green: 0.902, blue: 0.941)
    static let success = Color(red: 0.122, green: 0.651, blue: 0.290)
    static let danger  = Color(red: 0.894, green: 0.000, blue: 0.169)
    static let warning = Color(red: 0.961, green: 0.639, blue: 0.000)

    static let background = Color(.systemGroupedBackground)
    static let surface    = Color(.secondarySystemGroupedBackground)
    static let highlight  = cyan.opacity(0.18)
    static let ink        = Color.primary
    static let muted      = Color(.systemGray4)

    static let radius: CGFloat = 10
    static let border: CGFloat = 1.5
    static let shadowOffset: CGFloat = 3

    enum Spacing {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 10
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
    }
}

struct PQCard: ViewModifier {
    var fill: Color = Theme.surface
    var shadow: Bool = true

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)

        content
            .background {
                ZStack {
                    shape.fill(Theme.surface)
                    shape.fill(fill)
                }
            }
            .overlay {
                shape.stroke(Theme.ink, lineWidth: Theme.border)
            }
            .background {
                if shadow {
                    shape
                        .fill(Theme.ink.opacity(0.85))
                        .offset(x: Theme.shadowOffset, y: Theme.shadowOffset)
                }
            }
    }
}

struct PQPrimaryButtonStyle: ButtonStyle {
    var fill: Color = Theme.navy

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .padding(.horizontal, Theme.Spacing.md)
            .background(fill.opacity(configuration.isPressed ? 0.82 : 1.0))
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.ink, lineWidth: Theme.border)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

extension View {
    func pqCard(fill: Color = Theme.surface, shadow: Bool = true) -> some View {
        modifier(PQCard(fill: fill, shadow: shadow))
    }
}

#Preview("Card") {
    VStack(spacing: Theme.Spacing.md) {
        Text("Normal card")
            .frame(maxWidth: .infinity)
            .padding()
            .pqCard()

        Text("4 8 2 1")
            .font(.largeTitle.bold())
            .frame(maxWidth: .infinity)
            .padding()
            .pqCard(fill: Theme.highlight)

        Button("Primary Action") {}
            .buttonStyle(PQPrimaryButtonStyle())
    }
    .padding()
    .background(Theme.background)
}
