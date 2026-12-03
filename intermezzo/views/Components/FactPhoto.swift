import SwiftUI

/// The photo of the day, shown clean (no dither: dithering turned fine detail,
/// like the dots of the Ulam spiral, into noise). `coarse` blurs it until the
/// answer, so the picture can't give it away; clearing the blur is the reveal.
/// Without a photo, Mezzo stands in.
struct FactPhoto: View {
    let fact: Fact
    var coarse = false
    var height: CGFloat = 190

    var body: some View {
        ZStack {
            fact.color.mix(with: .black, by: 0.3)
            if let url = fact.image?.imageURL {
                AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.4))) { phase in
                    switch phase {
                    case .success(let image):
                        photo(image)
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

    /// Diagrams (Commons SVG files, rendered as PNG) are shown whole: cropping a
    /// diagram to a wide strip keeps a meaningless middle patch. Photos fill.
    private var isDiagram: Bool {
        guard let image = fact.image else { return false }
        return image.page.lowercased().hasSuffix(".svg") || image.url.lowercased().contains(".svg")
    }

    @ViewBuilder
    private func photo(_ image: Image) -> some View {
        let base = image.resizable()
        Group {
            if isDiagram {
                base.scaledToFit().padding(DSSpacing.xs)
            } else {
                base.scaledToFill()
            }
        }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipped()
            // Diagrams from Commons (SVG thumbnails) are mostly transparent with dark
            // strokes; they need paper behind them to be visible in dark mode.
            .background(Color.white)
            .compositingGroup()
            .blur(radius: coarse ? 22 : 0, opaque: true)
    }

    private var mezzo: some View {
        MezzoBadge(color: fact.color, size: height * 0.62)
    }
}

/// "Photo: Jane Doe · CC BY-SA 4.0", linking to the file page.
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
