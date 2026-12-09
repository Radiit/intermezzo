import SwiftUI

// MARK: - Tutorial screen

/// How to put today's fact on the Home Screen and Lock Screen. Pushed from About,
/// or shown in a sheet from the Today card.
struct WidgetTutorialView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.section) {
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    WidgetPreviewMock()
                    Text("This is what you'll see.")
                        .font(.footnote)
                        .foregroundStyle(DSColors.Text.secondary)
                }

                stepsSection("On your Home Screen", steps: WidgetTutorial.homeScreenSteps, numbered: true)
                stepsSection("On your Lock Screen", steps: WidgetTutorial.lockScreenSteps, numbered: true)
                stepsSection("Using the widget", steps: WidgetTutorial.widgetTips, numbered: false)
            }
            .readableWidth()
            .padding(.horizontal, DSSpacing.gutter)
            .padding(.vertical, DSSpacing.md)
        }
        .background(DSColors.Background.primary)
        .navigationTitle("Add the Widget")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stepsSection(_ title: String, steps: [WidgetTutorial.Step], numbered: Bool) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            SectionHeader(title: title)
            VStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    StepRow(step: step, numbered: numbered)
                    if index < steps.count - 1 {
                        Divider().padding(.leading, DSSpacing.md + 36 + DSSpacing.sm)
                    }
                }
            }
            .dsCard(radius: DSRadius.sm)
        }
    }
}

/// One step: a number (or icon) badge, a short title and one sentence of detail.
private struct StepRow: View {
    let step: WidgetTutorial.Step
    let numbered: Bool

    var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.sm) {
            ZStack {
                Circle().fill(DSColors.Accent.tint)
                if numbered {
                    Text("\(step.id)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DSColors.Accent.primary)
                } else {
                    Image(systemName: step.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DSColors.Accent.primary)
                }
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DSColors.Text.primary)
                Text(step.detail)
                    .font(.footnote)
                    .foregroundStyle(DSColors.Text.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(DSSpacing.md)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(numbered ? "Step \(step.id): \(step.title). \(step.detail)" : "\(step.title). \(step.detail)")
    }
}

/// A picture of the medium widget, built from today's fact, so people know
/// what they are looking for in the widget gallery.
private struct WidgetPreviewMock: View {
    private var fact: Fact? { DailyPick.pinnedFact(for: Day.today(), in: FactLoader.shared.facts) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            CategoryMesh(color: fact?.color ?? DSColors.Accent.primary)

            VStack(alignment: .leading, spacing: 6) {
                Text(fact?.categoryName ?? "Intermezzos")
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.85))
                Text(fact?.hookAndBody.hook ?? fact?.fact ?? "One sourced fact a day.")
                    .font(.system(.callout, design: .serif, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(4)
                Spacer(minLength: 0)
                HStack {
                    Label(fact?.sources?.first.map { $0.domain.isEmpty ? "source" : $0.domain } ?? "source",
                          systemImage: "arrow.up.right")
                        .labelStyle(TrailingIconLabelStyle())
                        .font(.caption2)
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .background(.white.opacity(0.18), in: Capsule())
                    Spacer()
                    Image(systemName: "bookmark")
                        .font(.caption.weight(.semibold))
                        .frame(width: 28, height: 28)
                        .background(.white.opacity(0.18), in: Circle())
                }
                .foregroundStyle(.white)
            }
            .padding(DSSpacing.md)
        }
        .frame(height: 158)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the Intermezzos widget showing today's fact")
    }
}

// MARK: - Sheet wrapper (from the Today card)

struct WidgetTutorialSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            WidgetTutorialView()
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { dismiss() }
                            .fontWeight(.semibold)
                    }
                }
        }
        .tint(DSColors.Accent.primary)
    }
}

// MARK: - Today card

/// Shown on Today until the widget is installed or the person closes it.
struct WidgetTutorialCard: View {
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onOpen) {
                HStack(spacing: DSSpacing.sm) {
                    Image(systemName: "rectangle.badge.plus")
                        .font(.title3)
                        .foregroundStyle(DSColors.Accent.primary)
                        .frame(width: 36, height: 36)
                        .background(DSColors.Accent.tint, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Add the widget")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(DSColors.Text.primary)
                        Text("See today's fact on your Home Screen. Takes four steps.")
                            .font(.footnote)
                            .foregroundStyle(DSColors.Text.secondary)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, DSSpacing.sm)
                .padding(.leading, DSSpacing.md)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle(scale: 0.98))
            .accessibilityHint("Opens a short guide to adding the widget")

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(DSColors.Text.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
            .accessibilityHint("Hides this card")
        }
        .frame(maxWidth: .infinity)
        .dsCard(radius: DSRadius.sm)
    }
}
