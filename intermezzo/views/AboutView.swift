import SwiftUI

/// About Intermezzo: how facts are made (AI disclosure), privacy policy and
/// support links (App Review 5.1.1 requires the policy to be reachable in-app).
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    static let privacyPolicyURL = URL(string: "https://radiit.github.io/intermezzo/privacy.html")!
    static let supportURL = URL(string: "https://radiit.github.io/intermezzo/support.html")!

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: DSSpacing.xs) {
                        Text("Intermezzo")
                            .font(DSType.display)
                            .tracking(DSType.displayTracking)
                        Text("One sourced fact a day, on your Home Screen.")
                            .font(.subheadline)
                            .foregroundStyle(DSColors.Text.secondary)
                    }
                    .padding(.vertical, DSSpacing.xs)
                }

                Section {
                    Label {
                        Text("Facts are drafted with AI, then checked automatically against the source they cite. The checker can miss things, so every fact links its sources. Spotted a mistake? Report it and we'll fix or remove it.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "sparkles")
                            .foregroundStyle(DSColors.Accent.primary)
                    }
                } header: {
                    Text("How facts are made")
                }

                Section {
                    Link(destination: Self.privacyPolicyURL) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                    Link(destination: Self.supportURL) {
                        Label("Support & Feedback", systemImage: "questionmark.bubble")
                    }
                } footer: {
                    Text("Intermezzo has no accounts and collects no data. Bookmarks stay on this device.")
                }

                Section {
                    LabeledContent("Version", value: version)
                }
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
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

#Preview {
    AboutView()
}
