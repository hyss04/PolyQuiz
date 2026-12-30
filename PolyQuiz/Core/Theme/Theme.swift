import SwiftUI

/// The PolyQuiz colours. Light mode is the Figma palette. Dark mode has its own soft navy set:
/// pure black with white outlines was too hard on the eyes.
enum Theme {
    // MARK: Brand
    /// Headers in both modes, and text on cyan.
    static let navy    = Color(red: 0.149, green: 0.208, blue: 0.412)
    static let cyan    = dynamic(light: 0x2FE6F0, dark: 0x45CFE0)
    static let success = dynamic(light: 0x1FA64A, dark: 0x23A457)
    static let danger  = dynamic(light: 0xE4002B, dark: 0xEE5361)
    static let warning = dynamic(light: 0xF5A300, dark: 0xF2B134)
    /// Main buttons, progress bars and switches: navy, a brighter blue in dark mode.
    static let action  = dynamic(light: 0x263569, dark: 0x3F5BC4)

    // MARK: Surfaces
    static let background = dynamic(light: .systemGroupedBackground, dark: rgb(0x0F1729))
    static let surface    = dynamic(light: .secondarySystemGroupedBackground, dark: rgb(0x1B2540))
    static let sheet      = dynamic(light: .systemBackground, dark: rgb(0x141D33))
    static let highlight  = dynamic(light: rgb(0x2FE6F0).withAlphaComponent(0.18),
                                    dark: rgb(0x45CFE0).withAlphaComponent(0.16))
    static let muted      = dynamic(light: .systemGray4, dark: rgb(0x3A4767))

    // MARK: Text and lines
    static let ink     = Color.primary
    /// Card, button and field borders.
    static let outline = dynamic(light: .label, dark: rgb(0x4B5B85))
    /// The hard offset shadow under cards and buttons.
    static let shadow  = dynamic(light: UIColor.label.withAlphaComponent(0.85), dark: rgb(0x070B16))
    /// A chosen chip or segment, and the text on it.
    static let selected   = dynamic(light: .label, dark: rgb(0x45CFE0))
    static let onSelected = dynamic(light: .systemBackground, dark: rgb(0x0F1729))

    static let radius: CGFloat = 10
    static let border: CGFloat = 1.5
    static let shadowOffset: CGFloat = 3

    /// Standard gaps between views.
    enum Spacing {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 10
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
    }

    // MARK: Helpers

    /// A colour that changes with light and dark mode.
    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        dynamic(light: rgb(light), dark: rgb(dark))
    }

    private static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// Card with a border and a hard shadow. Use it with `.pqCard()`.
struct PQCard: ViewModifier {
    var fill: Color = Theme.surface
    var shadow: Bool = true

    /// Fill, border and shadow.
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
                shape.stroke(Theme.outline, lineWidth: Theme.border)
            }
            .background {
                if shadow {
                    shape
                        .fill(Theme.shadow)
                        .offset(x: Theme.shadowOffset, y: Theme.shadowOffset)
                }
            }
    }
}

/// Filled main button.
struct PQPrimaryButtonStyle: ButtonStyle {
    var fill: Color = Theme.action
    @Environment(\.isEnabled) private var isEnabled

    /// Pressed buttons get a little smaller.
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
                    .stroke(Theme.outline, lineWidth: Theme.border)
            )
            .opacity(isEnabled ? 1 : 0.5)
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
