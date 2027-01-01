import SwiftUI

/// The app's clean white look: off-white surfaces, frosted white glass,
/// a pastel pink accent, and soft shadows.
///
/// Contrast ratios on white are noted so text stays readable (WCAG AA asks
/// for 4.5:1 for normal text, 3:1 for large or bold text).
enum Theme {
    /// Main accent, for the primary button and highlights. Deep enough that
    /// white text on it reaches 4.7:1.
    static let rose = Color(red: 0.82, green: 0.20, blue: 0.47)
    /// Pastel pink for hover fills.
    static let blush = Color(red: 1.0, green: 0.89, blue: 0.94)
    /// Slightly stronger pastel pink for borders on blush fills.
    static let blushBorder = Color(red: 0.96, green: 0.74, blue: 0.84)

    /// Primary text and icons: a soft near-black (about 15:1 on white).
    static let ink = Color(red: 0.17, green: 0.16, blue: 0.19)
    /// Secondary text: light gray that still reads on white (about 5.3:1).
    static let secondaryText = Color(white: 0.42)

    /// Page background: white fading to a faint blush.
    static let backgroundTop = Color(red: 0.99, green: 0.985, blue: 0.99)
    static let backgroundBottom = Color(red: 0.995, green: 0.96, blue: 0.972)
    static var background: LinearGradient {
        LinearGradient(colors: [backgroundTop, backgroundBottom], startPoint: .top, endPoint: .bottom)
    }

    /// Soft drop shadow color for panels and cards.
    static let shadow = Color.black.opacity(0.08)
}

/// Frosted white glass in any shape: blurred material, a milky white wash,
/// a bright inner edge, a hairline outline, and a soft shadow.
struct FrostedGlass<S: InsettableShape>: View {
    let shape: S

    var body: some View {
        shape
            .fill(.ultraThinMaterial)
            .overlay(shape.fill(Color.white.opacity(0.6)))
            .overlay(shape.strokeBorder(Color.white.opacity(0.95), lineWidth: 1))
            .overlay(shape.strokeBorder(Color.black.opacity(0.06), lineWidth: 0.5))
            .shadow(color: Theme.shadow, radius: 14, y: 6)
    }
}

/// The main pink pill button, with white text.
struct PrimaryPillButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Capsule().fill(Theme.rose))
            .shadow(color: Theme.rose.opacity(0.28), radius: 10, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A frosted white pill button, with dark text.
struct FrostedPillButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background {
                FrostedGlass(shape: Capsule())
                    .overlay(Capsule().fill(Theme.blush.opacity(configuration.isPressed ? 0.8 : 0)))
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// An on/off pill: pink with a rose outline when on, frosted white when off.
struct PillToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .foregroundStyle(configuration.isOn ? Theme.rose : Theme.secondaryText)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background {
                    FrostedGlass(shape: Capsule())
                        .overlay(Capsule().fill(Theme.blush.opacity(configuration.isOn ? 1 : 0)))
                        .overlay(Capsule().strokeBorder(Theme.rose.opacity(configuration.isOn ? 0.6 : 0), lineWidth: 1.5))
                }
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

#Preview("Theme") {
    VStack(spacing: 20) {
        HStack(spacing: 12) {
            Button {} label: { Label("Start Photo Booth", systemImage: "camera.fill") }
                .buttonStyle(PrimaryPillButtonStyle())
            Button {} label: { Label("Reset frost", systemImage: "snowflake") }
                .buttonStyle(FrostedPillButtonStyle())
            Button {} label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                .buttonStyle(FrostedPillButtonStyle())
                .disabled(true)
        }
        .font(.system(.title3, design: .rounded).bold())

        Text("Secondary text on frosted glass")
            .font(.system(.caption, design: .rounded).bold())
            .foregroundStyle(Theme.secondaryText)
            .padding()
            .background(FrostedGlass(shape: RoundedRectangle(cornerRadius: 20)))
    }
    .padding(40)
    .background(Theme.background)
    .preferredColorScheme(.light)
}
