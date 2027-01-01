import SwiftUI

/// The 3-2-1 before each shot: one thin number, and a dot per photo.
/// A soft shadow keeps the white readable over any camera image or frost.
struct CountdownOverlay: View {
    let number: Int
    let shot: Int
    let totalShots: Int

    var body: some View {
        VStack(spacing: 20) {
            Text("\(number)")
                .font(.system(size: 200, weight: .thin))
                .monospacedDigit()
                // A new id per number makes each one fade in with the transition.
                .id(number)
                .transition(.scale(scale: 0.92).combined(with: .opacity))

            HStack(spacing: 10) {
                ForEach(1...totalShots, id: \.self) { index in
                    Circle()
                        .fill(.white.opacity(index <= shot ? 1 : 0.35))
                        .frame(width: 7, height: 7)
                }
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 1.5)
        .shadow(color: .black.opacity(0.35), radius: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(number), photo \(shot) of \(totalShots)")
    }
}

#Preview {
    CountdownOverlay(number: 3, shot: 2, totalShots: 4)
        .padding(40)
        .background(.gray)
}
