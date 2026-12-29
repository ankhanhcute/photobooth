import SwiftUI

/// A bouncy 3-2-1 bubble shown over the camera before each shot.
/// Labels sit on frosted white chips so they read over any camera image or frost.
struct CountdownOverlay: View {
    let number: Int
    let shot: Int
    let totalShots: Int

    var body: some View {
        VStack(spacing: 16) {
            Text("Shot \(shot) of \(totalShots)")
                .font(.system(.title3, design: .rounded).bold())
                .foregroundStyle(Theme.rose)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(FrostedGlass(shape: Capsule()))

            Text("\(number)")
                .font(.system(size: 110, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 190, height: 190)
                .background(Circle().fill(Theme.rose))
                .overlay(Circle().strokeBorder(.white, lineWidth: 6))
                .shadow(color: Theme.rose.opacity(0.3), radius: 18, y: 8)
                // A new id per number makes each one pop in with the transition.
                .id(number)
                .transition(.scale(scale: 0.3).combined(with: .opacity))

            Text(number == 1 ? "Smile! 😊" : "Get ready ✨")
                .font(.system(.title2, design: .rounded).bold())
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 20)
                .padding(.vertical, 8)
                .background(FrostedGlass(shape: Capsule()))
        }
    }
}

#Preview {
    CountdownOverlay(number: 3, shot: 1, totalShots: 4)
        .padding(40)
        .background(.gray)
        .preferredColorScheme(.light)
}
