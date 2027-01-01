import SwiftUI

/// The strip itself: photos stacked vertically on the chosen frame.
/// DecoratedStripView adds stickers on top, and that is what's shown and saved.
struct PhotoStripView: View {
    /// Width of every strip, in its own points.
    static let width: CGFloat = 300
    private static let margin: CGFloat = 20

    let photos: [CGImage]
    let design: StripFrame

    var body: some View {
        VStack(spacing: 12) {
            ForEach(photos.indices, id: \.self) { index in
                Image(decorative: photos[index], scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: Self.width - Self.margin * 2)
                    .clipShape(.rect(cornerRadius: design.photoCornerRadius))
                    .overlay {
                        if let border = design.photoBorder {
                            RoundedRectangle(cornerRadius: design.photoCornerRadius)
                                .strokeBorder(border, lineWidth: 2.5)
                        }
                    }
            }

            Text("📸 \(Date.now.formatted(date: .abbreviated, time: .omitted))")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(design.captionColor)
                .padding(.horizontal, 12)
                .frame(height: 26)
                .background {
                    if let label = design.captionLabel {
                        Capsule().fill(label)
                    }
                }
        }
        .padding(.horizontal, Self.margin)
        .padding(.top, Self.margin)
        .padding(.bottom, 14)
        .background(StripCardView(design: design))
        .overlay(StripCharmsView(charms: design.charms))
    }
}
