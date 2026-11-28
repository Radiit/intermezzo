import SwiftUI

// The trust layer: what makes Intermezzo different is that it shows its evidence
// and admits it can be wrong. These pieces sit on the fact detail page.

// MARK: - "What the source says"

/// The line from the source that backs the claim, with a link to the page.
/// Shown only when the pipeline recorded a quote for this fact.
struct SourceQuoteBlock: View {
    let quote: String
    let source: FactSource?

    private var domain: String {
        guard let source else { return "" }
        let name = source.domain.isEmpty ? (URL(string: source.url)?.host ?? "") : source.domain
        return name.hasPrefix("www.") ? String(name.dropFirst(4)) : name
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Text("What the source says")
                .font(DSType.meta)
                .textCase(.uppercase)
                .foregroundStyle(DSColors.Text.secondary)

            Text("“\(quote)”")
                .font(.system(.callout, design: .serif))
                .foregroundStyle(DSColors.Text.primary)
                .lineSpacing(3)
                .textSelection(.enabled)

            if let source, let url = URL(string: source.url), !domain.isEmpty {
                Link(destination: url) {
                    Label(domain, systemImage: "arrow.up.right")
                        .labelStyle(TrailingIconLabelStyle())
                        .font(DSType.meta)
                        .foregroundStyle(DSColors.Accent.primary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DSSpacing.md)
        .background(DSColors.Accent.tint, in: RoundedRectangle(cornerRadius: DSRadius.sm, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Check status

/// One line under the quote: when the source was checked, or that it could not be.
/// Nothing is shown for facts that were never checked.
struct CheckStatusLine: View {
    let fact: Fact

    var body: some View {
        switch fact.sourceVerified {
        case .some(true):
            Label {
                if let day = fact.checkedDay?.date() {
                    Text("Checked against this page on \(day.formatted(date: .abbreviated, time: .omitted))")
                } else {
                    Text("Checked against this page")
                }
            } icon: {
                Image(systemName: "checkmark.circle.fill")
            }
            .font(.footnote)
            .foregroundStyle(DSColors.Text.secondary)
        case .some(false):
            Label("We couldn't confirm this against the source.",
                  systemImage: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(DSColors.Status.warning)
        case .none:
            EmptyView()
        }
    }
}

// MARK: - Honesty footer

/// The honest label plus the way to report a mistake.
struct HonestyFooter: View {
    let fact: Fact

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Text("AI-drafted and checked automatically. It can still be wrong — tap a source to see for yourself.")
                .font(.footnote)
                .foregroundStyle(DSColors.Text.secondary)

            if let url = ReportMistake.url(for: fact) {
                Link(destination: url) {
                    Label("Report a mistake", systemImage: "flag")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(DSColors.Accent.primary)
                }
                .accessibilityHint("Opens an email to the developer about this fact")
            }
        }
    }
}
