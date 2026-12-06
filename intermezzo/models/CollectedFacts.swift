//
//  CollectedFacts.swift
//  intermezzo
//
//  App-side view of the shared FactCollection, kept in step with iCloud so a new
//  phone or a reinstall keeps the collection. The widget collects too (answers,
//  saves), so views reload when the app becomes active.
//

import Foundation
import Observation

@MainActor
@Observable
final class CollectedFacts {
    static let shared = CollectedFacts()

    private(set) var ids: Set<String> = []
    /// First day in the collection; Past facts start here.
    private(set) var firstDay: Day?
    /// Numbering order (see FactCollection.Core.number(of:)).
    private(set) var ordered: [String] = []

    @ObservationIgnored private var cloudObserver: NSObjectProtocol?

    private init() {
        reload()
        cloudObserver = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default, queue: .main
        ) { _ in
            MainActor.assumeIsolated { CollectedFacts.shared.sync() }
        }
    }

    var count: Int { ids.count }

    func contains(_ fact: Fact) -> Bool { ids.contains(fact.id) }

    /// The fact's place in the collection ("#38"), or nil when not collected.
    func number(of fact: Fact) -> Int? {
        guard ids.contains(fact.id) else { return nil }
        return ordered.firstIndex(of: fact.id).map { $0 + 1 }
    }

    /// Collected and total facts in `fact`'s category, among the released facts.
    func progress(in fact: Fact, facts: [Fact] = FactLoader.shared.facts) -> (collected: Int, total: Int) {
        FactCollection.progress(of: facts, collected: ids)[fact.categoryId] ?? (0, 0)
    }

    /// The collected facts among `facts`, in the same order.
    func filter(_ facts: [Fact]) -> [Fact] { facts.filter { ids.contains($0.id) } }

    func reload() {
        let core = FactCollection.core
        if core.ids != ids { ids = core.ids }
        if core.first != firstDay { firstDay = core.first }
        let order = core.ordered
        if order != ordered { ordered = order }
    }

    func collect(_ id: String) {
        guard !ids.contains(id) else { return }
        FactCollection.collect(factID: id)
        reload()
        CollectionCloud.push(FactCollection.core)
    }

    /// Collects `fact` when it is today's fact. A stale widget from yesterday, or a
    /// typed link, does not unlock anything.
    func collectIfToday(_ fact: Fact, today: Day = Day(.now)) {
        guard DailyPick.pinnedFact(for: today, in: FactLoader.shared.facts, today: today)?.id == fact.id else { return }
        collect(fact.id)
    }

    /// Opening the app on a day collects that day's fact, whichever tab opens first.
    /// A fact with a question is the exception: answering it is what collects it.
    func collectToday(today: Day = Day(.now)) {
        guard let fact = DailyPick.pinnedFact(for: today, in: FactLoader.shared.facts, today: today),
              !Self.waitsForAnswer(fact, today: today) else { return }
        collect(fact.id)
    }

    /// True when `fact` has a question nobody has answered today, so it is not
    /// collected yet. The widget and notification taps still collect: they show the fact.
    static func waitsForAnswer(_ fact: Fact, today: Day = Day(.now)) -> Bool {
        fact.validQuiz != nil && QuizLog.core.answer(for: today)?.factID != fact.id
    }

    /// Pulls the iCloud copy in and pushes the merged one back.
    func sync() {
        let cloud = CollectionCloud.read()
        let merged = FactCollection.update {
            $0.merge(ids: cloud.ids, firstDay: cloud.firstDay, days: cloud.days)
        }
        CollectionCloud.push(merged)
        reload()
    }

    /// One-time move to collections, before anything else touches the collection.
    func migrateIfNeeded() {
        guard !FactCollection.core.migrated else { return }
        let quiz = QuizLog.core
        let keep = WidgetState.bookmarks.union(quiz.answers.values.map(\.factID))
        let prior = FactCollection.hadPriorUse(
            bookmarks: WidgetState.bookmarks,
            answeredDays: quiz.answeredDays,
            lastRemoteCheck: FactStore.lastRemoteCheck,
            appSettingsKeys: Self.storedSettingsKeys()
        )
        FactCollection.update {
            $0.migrate(hadPriorUse: prior, released: FactLoader.shared.facts, keep: keep,
                       launchDay: PastFacts.launchDay)
        }
        reload()
    }

    /// Settings the app itself saved before (not launch arguments): any of them
    /// means this phone has run the app.
    private static func storedSettingsKeys() -> Set<String> {
        let saved = Bundle.main.bundleIdentifier
            .flatMap { UserDefaults.standard.persistentDomain(forName: $0) } ?? [:]
        let known = [WidgetTutorial.dismissedKey, WidgetTutorial.autoShownKey,
                     DailyNotifications.enabledKey, DailyNotifications.minutesKey,
                     "review.saveCount"]
        return Set(known.filter { saved[$0] != nil })
    }

    #if DEBUG
    /// Testing: `-debugCollection new` starts as a fresh install, `-debugCollection all`
    /// as someone who had the app before collections. `new` also empties the iCloud
    /// copy, which a reinstall would otherwise pull back in, so it works on a phone
    /// signed in to iCloud. It resets on every launch while the argument is set.
    func applyDebugLaunchArgument() {
        // `-debugResetQuiz YES` forgets every answer, so today's question shows unanswered.
        if UserDefaults.standard.bool(forKey: "debugResetQuiz") {
            WidgetState.defaults.removeObject(forKey: "quiz.answers")
            QuizState.shared.reload()
        }
        guard let mode = UserDefaults.standard.string(forKey: "debugCollection") else { return }
        WidgetState.defaults.removeObject(forKey: "collection.v1")
        if mode == "new" { CollectionCloud.clear() }
        FactCollection.update {
            $0.migrate(hadPriorUse: mode == "all", released: FactLoader.shared.facts, keep: [],
                       launchDay: PastFacts.launchDay)
        }
        // `some`: a fresh install that has collected a fortnight of facts, so the
        // collect moment shows a believable number. Today's fact is left out.
        if mode == "some" {
            let today = UserDefaults.standard.string(forKey: "debugTodayFact")
            let earlier = FactLoader.shared.facts.filter { $0.id != today }.prefix(14)
            FactCollection.update { core in
                for (i, fact) in earlier.enumerated() {
                    core.collect(fact.id, on: Day(.now).adding(days: i - 14))
                }
            }
        }
        reload()
    }
    #endif
}

/// The iCloud key-value copy of the collection: fact ids and the first day.
/// Union-merged, so two phones never take a fact away from each other.
enum CollectionCloud {
    private static let idsKey = "collection.ids"
    private static let firstDayKey = "collection.firstDay"
    private static let daysKey = "collection.days"

    private static var store: NSUbiquitousKeyValueStore { .default }

    static func read() -> (ids: Set<String>, firstDay: String?, days: [String: String]) {
        (Set(store.array(forKey: idsKey) as? [String] ?? []), store.string(forKey: firstDayKey),
         store.dictionary(forKey: daysKey) as? [String: String] ?? [:])
    }

    static func push(_ core: FactCollection.Core) {
        let cloud = read()
        var merged = core
        merged.merge(ids: cloud.ids, firstDay: cloud.firstDay, days: cloud.days)
        let days = merged.days ?? [:]
        guard merged.ids != cloud.ids || merged.firstDay != cloud.firstDay || days != cloud.days else { return }
        store.set(Array(merged.ids).sorted(), forKey: idsKey)
        if let first = merged.firstDay { store.set(first, forKey: firstDayKey) }
        store.set(days, forKey: daysKey)
        store.synchronize()
    }

    #if DEBUG
    /// Empties the iCloud copy. Only the debug launch argument calls this.
    static func clear() {
        store.removeObject(forKey: idsKey)
        store.removeObject(forKey: firstDayKey)
        store.removeObject(forKey: daysKey)
        store.synchronize()
    }
    #endif
}

// MARK: - Search

enum CollectionSearch {
    /// Matches among collected facts, and how many uncollected facts also match.
    @MainActor
    static func results(in facts: [Fact], query: String, collected: Set<String>) -> (found: [Fact], locked: Int) {
        guard !query.isEmpty else { return ([], 0) }
        var found: [Fact] = []
        var locked = 0
        for fact in facts where fact.matches(query) {
            if collected.contains(fact.id) { found.append(fact) } else { locked += 1 }
        }
        return (found, locked)
    }
}
