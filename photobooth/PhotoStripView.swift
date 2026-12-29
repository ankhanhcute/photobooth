import SwiftUI

/// The strip itself: photos stacked vertically on a white card.
/// DecoratedStripView adds gems on top, and that is what's shown and saved.
struct PhotoStripView: View {
    let photos: [CGImage]

    var body: some View {
        VStack(spacing: 12) {
            ForEach(photos.indices, id: \.self) { index in
                Image(decorative: photos[index], scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 260)
                    .clipShape(.rect(cornerRadius: 6))
            }

            Text("📸 \(Date.now.formatted(date: .abbreviated, time: .omitted))")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(Theme.rose)
                .padding(.top, 4)
        }
        .padding(16)
        .background(.white)
    }
}
