import SwiftUI
import UniformTypeIdentifiers

/// The image people share: the fact on its category dither, with its source and
/// the app name. Laid out at 360x450 pt and rendered at 3x = 1080x1350 px, so the
/// dither dots keep the same proportion as in the app.
struct ShareCardView: View {
    static let size = CGSize(width: 360, height: 450)
    static let renderScale: CGFloat = 3

    let fact: Fact
    let categoryName: String

    private var parts: (hook: String?, body: String) { fact.hookAndBody }

    /// Smaller type for longer facts, so the longest ones still fit without cutting words.
    private var bodySize: CGFloat {
        switch parts.body.count {
        case ..<200: 17
        case ..<350: 15
        default: 13
        }
    }

    private var hookSize: CGFloat { (parts.hook?.count ?? 0) > 80 ? 22 : 26 }

    private var sourceDomain: String? {
        guard let source = fact.sources?.first else { return nil }
        let name = source.domain.isEmpty ? (URL(string: source.url)?.host ?? "") : source.domain
        let clean = name.hasPrefix("www.") ? String(name.dropFirst(4)) : name
        return clean.isEmpty ? nil : clean
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            DitherMesh(color: fact.color)

            VStack(alignment: .leading, spacing: 14) {
                Text(categoryName)
                    .font(.system(size: 11, weight: .semibold))
                    .textCase(.uppercase)
                    .tracking(1.6)
                    .foregroundStyle(.white.opacity(0.85))

                if let hook = parts.hook {
                    Text(hook)
                        .font(.system(size: hookSize, weight: .bold, design: .serif))
                        .tracking(-0.4)
                        .foregroundStyle(.white)
                        .lineLimit(4)
                        .minimumScaleFactor(0.8)
                }
                Text(parts.body)
                    .font(.system(size: bodySize, design: .serif))
                    .foregroundStyle(.white.opacity(parts.hook == nil ? 1 : 0.86))
                    .lineSpacing(3)
                    .lineLimit(14)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                HStack(alignment: .lastTextBaseline) {
                    if let domain = sourceDomain {
                        Text("Source: \(domain)")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 12)
                    Text("Intermezzos")
                        .font(.system(size: 15, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                }
            }
            .padding(28)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Rendering and sharing

@MainActor
enum ShareCard {
    /// The card as an image, or nil if rendering fails.
    static func image(for fact: Fact) -> UIImage? {
        let name = fact.categoryName
        let renderer = ImageRenderer(content: ShareCardView(fact: fact, categoryName: name))
        renderer.scale = ShareCardView.renderScale
        renderer.proposedSize = ProposedViewSize(ShareCardView.size)
        return renderer.uiImage
    }

    static func pngData(for fact: Fact) -> Data? {
        image(for: fact)?.pngData()
    }
}

enum ShareCardError: Error { case renderFailed }

/// A fact exported as its share-card PNG. The image is rendered only when a
/// destination asks for it, never while the share sheet is merely open.
struct FactShareImage: Transferable {
    let fact: Fact

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { item in
            try await MainActor.run {
                guard let data = ShareCard.pngData(for: item.fact) else { throw ShareCardError.renderFailed }
                return data
            }
        }
    }
}
