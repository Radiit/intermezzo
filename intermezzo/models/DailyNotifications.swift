//
//  DailyNotifications.swift
//  intermezzo
//
//  Opt-in daily reminder. Local notifications only: nothing leaves the device
//  and there is no push server. The next 7 days are scheduled from the facts
//  already in facts.json (scheduled facts are on the device before their day),
//  and rescheduled whenever the toggle, the time or the data changes, so a fact
//  that was removed never shows up in a notification.
//

import Foundation
import UserNotifications

// MARK: - Plan (pure, unit-tested)

public nonisolated struct PlannedNotification: Equatable, Sendable {
    public let id: String        // "daily-2026-12-01"
    public let day: Day
    public let hour: Int
    public let minute: Int
    public let title: String
    public let body: String
    public let factID: String
}

public nonisolated enum NotificationPlan {
    public static let idPrefix = "daily-"

    /// The notifications to schedule: one per day for `days` days starting at `today`.
    /// A day with no fact is skipped, and so is today when its time has already passed.
    public static func plan(
        facts: [Fact],
        categoryNames: [String: String],
        today: Day,
        now: Date,
        minutes: Int,
        days: Int = 7,
        calendar: Calendar = .current
    ) -> [PlannedNotification] {
        let hour = minutes / 60
        let minute = minutes % 60
        var result: [PlannedNotification] = []
        for offset in 0..<days {
            let day = today.adding(days: offset)
            guard let fact = DailyPick.fact(for: day, in: facts) else { continue }
            if offset == 0 {
                let fire = calendar.date(from: DateComponents(
                    year: day.year, month: day.month, day: day.day, hour: hour, minute: minute))
                if let fire, fire <= now { continue }
            }
            result.append(PlannedNotification(
                id: idPrefix + day.iso,
                day: day,
                hour: hour,
                minute: minute,
                title: categoryNames[fact.categoryId] ?? "Fact of the day",
                body: preview(of: fact),
                factID: fact.id
            ))
        }
        return result
    }

    /// The hook sentence, or the first 120 characters when there is no short hook.
    public static func preview(of fact: Fact) -> String {
        if let hook = fact.hookAndBody.hook { return hook }
        guard fact.fact.count > 120 else { return fact.fact }
        return String(fact.fact.prefix(120)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

// MARK: - System side

@MainActor
enum DailyNotifications {
    static let enabledKey = "dailyNotification.enabled"
    static let minutesKey = "dailyNotification.minutes"
    static let defaultMinutes = 8 * 60

    static var isEnabled: Bool { UserDefaults.standard.bool(forKey: enabledKey) }
    static var minutes: Int {
        UserDefaults.standard.object(forKey: minutesKey) as? Int ?? defaultMinutes
    }

    /// Asks for permission (only ever called from the toggle), then schedules.
    /// Returns false when permission was refused; the toggle then turns itself off.
    static func enable() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound])) ?? false
        UserDefaults.standard.set(granted, forKey: enabledKey)
        if granted { await reschedule() }
        return granted
    }

    static func disable() async {
        UserDefaults.standard.set(false, forKey: enabledKey)
        await reschedule()
    }

    /// Replaces every pending `daily-` request with the current plan.
    static func reschedule() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(NotificationPlan.idPrefix) })
        guard isEnabled else { return }

        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional || status == .ephemeral else {
            // Permission was revoked in Settings: reflect it in the toggle.
            UserDefaults.standard.set(false, forKey: enabledKey)
            return
        }

        let loader = FactLoader.shared
        let names = Dictionary(loader.categories.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let items = NotificationPlan.plan(
            facts: loader.scheduledFacts,
            categoryNames: names,
            today: Day(.now),
            now: .now,
            minutes: minutes
        )
        for item in items {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default
            content.userInfo = ["factID": item.factID]
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: DateComponents(year: item.day.year, month: item.day.month, day: item.day.day,
                                             hour: item.hour, minute: item.minute),
                repeats: false)
            try? await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
        }
    }
}

// MARK: - Tap handling

/// Opens the fact when its notification is tapped. On a cold launch the tap can
/// arrive before the UI exists, so the id is kept until a handler is set.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    @MainActor static let shared = NotificationDelegate()

    @MainActor var handler: ((String) -> Void)? {
        didSet { deliverPending() }
    }
    @MainActor private var pendingFactID: String?

    @MainActor private func deliverPending() {
        guard let handler, let id = pendingFactID else { return }
        pendingFactID = nil
        handler(id)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard let id = response.notification.request.content.userInfo["factID"] as? String else { return }
        await MainActor.run {
            pendingFactID = id
            deliverPending()
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
