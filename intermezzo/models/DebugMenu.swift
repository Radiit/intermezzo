//
//  DebugMenu.swift
//  intermezzo
//
//  Testing on a real phone without waiting for real days. Opens from About (tap
//  Version seven times) in builds from Xcode or TestFlight only. The first change
//  saves the real collection, answers and day pins; "Back to real data" puts them
//  back. While it is in use, iCloud sync of the collection is paused so pretend
//  days never reach the person's other phones.
//

import Foundation
import Observation
import StoreKit
import WidgetKit

@MainActor
@Observable
final class DebugMenu {
    static let shared = DebugMenu()

    /// Bumps on every change, so views that read "today" redraw.
    private(set) var revision = 0
    private(set) var offset = DebugClock.offset

    nonisolated static let activeKey = "debug.active"
    private static let snapshotKey = "debug.snapshot"
    /// Saved and restored with the real state.
    private static let groupKeys = ["collection.v1", "quiz.answers", "dailyPick.pins"]
    private static let standardKeys = ["collectMoment.day", "packReveal.day"]

    private init() {}

    /// True while pretend data is in place (and the build allows it).
    nonisolated static var isActive: Bool {
        DebugClock.isAllowed && WidgetState.defaults.bool(forKey: activeKey)
    }

    // MARK: Which builds may use it

    /// Called at every launch. Debug builds and TestFlight (sandbox) may use the menu.
    /// An App Store build turns it off and puts any pretend data back to real.
    static func refreshAllowed() async {
        let allowed = await buildAllowsDebug()
        if !allowed, isActive { shared.backToReal() }
        WidgetState.defaults.set(allowed, forKey: DebugClock.allowedKey)
        if !allowed { WidgetState.defaults.removeObject(forKey: DebugClock.offsetKey) }
        shared.offset = DebugClock.offset
    }

    private static func buildAllowsDebug() async -> Bool {
        #if DEBUG
        return true
        #else
        return await isTestBuild()
        #endif
    }

    private static func isTestBuild() async -> Bool {
        guard let result = try? await AppTransaction.shared else { return false }
        let environment: AppStore.Environment
        switch result {
        case .verified(let transaction): environment = transaction.environment
        case .unverified(let transaction, _): environment = transaction.environment
        }
        return environment == .sandbox || environment == .xcode
    }

    // MARK: Changes

    /// Moves today by `days`. Collecting, stamps, Past facts and the widget follow.
    func shiftDay(by days: Int) {
        begin()
        DebugClock.setOffset(DebugClock.offset + days)
        changed()
    }

    /// Back to the real date (keeps any other pretend data).
    func resetDay() {
        DebugClock.setOffset(0)
        changed()
    }

    /// Puts `count` stamps on the days before today, so today's fact adds the next one.
    /// Clears the last two weeks of stamps first (older cards stay as they were).
    func setStamps(beforeToday count: Int) {
        begin()
        let today = Day.today()
        let facts = FactLoader.shared.facts
        FactCollection.update { core in
            var stamps = (core.stamps ?? [:]).filter { key, _ in
                guard let day = Day(isoPrefix: key) else { return false }
                return day == today || today.days(since: day) >= 14
            }
            for n in stride(from: 1, through: count, by: 1) {
                let day = today.adding(days: -n)
                stamps[day.iso] = DailyPick.fact(for: day, in: facts)?.id ?? "debug-\(day.iso)"
            }
            core.debugSetStamps(stamps)
        }
        changed()
    }

    /// Adds one rewind: a full card a month before the earliest stamp.
    func addRewind() {
        begin()
        FactCollection.update { core in
            var stamps = core.stamps ?? [:]
            let earliest = stamps.keys.compactMap(Day.init(isoPrefix:)).min() ?? Day.today()
            let start = earliest.adding(days: -30)
            for n in 0..<FactCollection.StampCard.size {
                let day = start.adding(days: n)
                stamps[day.iso] = "debug-\(day.iso)"
            }
            core.debugSetStamps(stamps)
        }
        changed()
    }

    /// Today's fact is not collected, its question unanswered, and its pack unopened.
    func resetToday() {
        begin()
        let today = Day.today()
        if let fact = DailyPick.pinnedFact(for: today, in: FactLoader.shared.facts) {
            FactCollection.update { $0.debugForget(fact.id, day: today) }
        }
        QuizLog.debugForget(day: today)
        for key in Self.standardKeys { UserDefaults.standard.removeObject(forKey: key) }
        changed()
    }

    /// Plays today's pack and collect moment again without touching the collection.
    func replayReveal() {
        for key in Self.standardKeys { UserDefaults.standard.removeObject(forKey: key) }
        changed()
    }

    /// Puts the real collection, answers and pins back, and clears every debug setting.
    func backToReal() {
        let defaults = WidgetState.defaults
        if let saved = defaults.dictionary(forKey: Self.snapshotKey) {
            let group = saved["group"] as? [String: Any] ?? [:]
            let standard = saved["standard"] as? [String: Any] ?? [:]
            for key in Self.groupKeys { defaults.set(group[key], forKey: key) }
            for key in Self.standardKeys { UserDefaults.standard.set(standard[key], forKey: key) }
        }
        defaults.removeObject(forKey: Self.snapshotKey)
        defaults.removeObject(forKey: Self.activeKey)
        defaults.removeObject(forKey: DebugClock.offsetKey)
        changed()
        CollectedFacts.shared.sync()
    }

    // MARK: Plumbing

    /// Saves the real state the first time anything changes.
    private func begin() {
        let defaults = WidgetState.defaults
        guard DebugClock.isAllowed, !defaults.bool(forKey: Self.activeKey) else { return }
        var group: [String: Any] = [:]
        for key in Self.groupKeys { group[key] = defaults.object(forKey: key) }
        var standard: [String: Any] = [:]
        for key in Self.standardKeys { standard[key] = UserDefaults.standard.object(forKey: key) }
        defaults.set(["group": group, "standard": standard], forKey: Self.snapshotKey)
        defaults.set(true, forKey: Self.activeKey)
    }

    private func changed() {
        offset = DebugClock.offset
        FactLoader.shared.refreshReleasedFacts()
        CollectedFacts.shared.reload()
        QuizState.shared.reload()
        WidgetCenter.shared.reloadAllTimelines()
        revision += 1
    }
}
