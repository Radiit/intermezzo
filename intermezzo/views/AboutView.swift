import SwiftUI

/// About Intermezzo: how facts are made (AI disclosure), privacy policy and
/// support links (App Review 5.1.1 requires the policy to be reachable in-app).
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(DailyNotifications.enabledKey) private var reminderOn = false
    @AppStorage(DailyNotifications.minutesKey) private var reminderMinutes = DailyNotifications.defaultMinutes
    @State private var reminderDenied = false
    @State private var versionTaps = 0
    @State private var showingDebug = false

    static let privacyPolicyURL = URL(string: "https://radiit.github.io/intermezzo/privacy.html")!
    static let supportURL = URL(string: "https://radiit.github.io/intermezzo/support.html")!

    static let notificationSettingsURL = URL(string: UIApplication.openNotificationSettingsURLString)
        ?? URL(string: UIApplication.openSettingsURLString)!

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60,
                                      second: 0, of: .now) ?? .now
            },
            set: { date in
                let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderMinutes = (c.hour ?? 8) * 60 + (c.minute ?? 0)
                Task { await DailyNotifications.reschedule() }
            }
        )
    }

    private func setReminder(_ on: Bool) {
        reminderOn = on
        if on {
            Task {
                let granted = await DailyNotifications.enable()
                reminderOn = granted
                reminderDenied = !granted
            }
        } else {
            reminderDenied = false
            Task { await DailyNotifications.disable() }
        }
    }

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
                        Text("Intermezzos")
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
                    NavigationLink {
                        WidgetTutorialView()
                    } label: {
                        Label("How to add the widget", systemImage: "rectangle.badge.plus")
                    }
                } footer: {
                    Text("The widget shows today's fact on your Home Screen or Lock Screen.")
                }

                Section {
                    Toggle("Daily fact", isOn: Binding(
                        get: { reminderOn },
                        set: { setReminder($0) }
                    ))
                    if reminderOn {
                        DatePicker("Time", selection: reminderTime, displayedComponents: .hourAndMinute)
                    }
                    if reminderDenied {
                        Link("Open Settings", destination: Self.notificationSettingsURL)
                    }
                } header: {
                    Text("Reminder")
                } footer: {
                    Text(reminderDenied
                         ? "Notifications are off for Intermezzos. Turn them on in Settings."
                         : "A notification with the day's fact. It is scheduled on this device; nothing is sent anywhere.")
                }

                Section {
                    Link(destination: Self.privacyPolicyURL) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                    Link(destination: Self.supportURL) {
                        Label("Support & Feedback", systemImage: "questionmark.bubble")
                    }
                } footer: {
                    Text("Intermezzos has no accounts and collects no data. Bookmarks stay on this device.")
                }

                Section {
                    LabeledContent("Version", value: version)
                        .contentShape(Rectangle())
                        // Seven taps open the debug menu, in Debug builds (installed from Xcode) only.
                        .onTapGesture {
                            guard DebugClock.isAllowed else { return }
                            versionTaps += 1
                            if versionTaps >= 7 {
                                versionTaps = 0
                                showingDebug = true
                            }
                        }
                }
            }
            .sheet(isPresented: $showingDebug) { DebugMenuView() }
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
