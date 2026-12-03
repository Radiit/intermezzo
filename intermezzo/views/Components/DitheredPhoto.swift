import SwiftUI

/// The photo of the day, always shown as a 1-bit duotone dither in the
/// category colour ("dither is for pictures"). `coarse` blurs it into a soft
/// dithered haze so the picture can't give the answer away; clearing the blur
/// "develops" it. Without a photo, Mezzo stands in.
struct DitheredPhoto: View {
    let fact: Fact
    var coarse = false
    var height: CGFloat = 190

    private var dark: Color { fact.color.mix(with: .black, by: 0.62) }
    private var light: Color { fact.color.mix(with: .white, by: 0.78) }

    var body: some View {
        ZStack {
            dark
            if let url = fact.image?.imageURL {
                AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.4))) { phase in
                    switch phase {
                    case .success(let image):
                        // "Develop" = a focus pull: the photo is blurred before it is dithered,
                        // so it reads as a soft haze until the reveal animates the blur away.
                        dithered(image)
                            .animation(.easeInOut(duration: 1.1), value: coarse)
                            .transition(.opacity)
                    case .failure:
                        mezzo
                    default:
                        Color.clear
                    }
                }
            } else {
                mezzo
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: DSRadius.md, style: .continuous))
        .accessibilityHidden(true)
    }

    private func dithered(_ image: Image) -> some View {
        image
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipped()
            // Diagrams from Commons (SVG thumbnails) are mostly transparent with dark
            // strokes; on the dark fill they vanished. Put every picture on paper first.
            .background(Color.white)
            .compositingGroup()
            .blur(radius: coarse ? 22 : 0, opaque: true)
            .ditherDuotone(dark: dark, light: light, dot: 2)
    }

    private var mezzo: some View {
        MezzoBadge(color: fact.color, size: height * 0.62)
    }
}

/// "Photo: Jane Doe · CC BY-SA 4.0 · dithered", linking to the file page.
struct PhotoCredit: View {
    let image: FactImage

    var body: some View {
        if let url = image.pageURL {
            Link(destination: url) { label }
                .accessibilityHint("Opens the photo's page on Wikimedia Commons")
        } else {
            label
        }
    }

    private var label: some View {
        Text(image.creditLine)
            .font(.caption2)
            .foregroundStyle(DSColors.Text.tertiary)
            .lineLimit(1)
            .truncationMode(.middle)
    }
}
