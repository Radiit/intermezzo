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
    /// The stamp card as it stands today.
    private(set) var card = FactCollection.StampCard(stamps: [], today: Day.today())
    /// Facts that came out gold (one per completed card).
    private(set) var gold: Set<String> = []
    /// Rewinds earned and not used yet.
    private(set) var rewindsLeft = 0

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
    func progress(in fact: Fact) -> (collected: Int, total: Int) {
        FactCollection.progress(of: FactLoader.shared.facts, collected: ids)[fact.categoryId] ?? (0, 0)
    }

    /// The collected facts among `facts`, in the same order.
    func filter(_ facts: [Fact]) -> [Fact] { facts.filter { ids.contains($0.id) } }

    func reload() {
        let core = FactCollection.core
        if core.ids != ids { ids = core.ids }
        if core.first != firstDay { firstDay = core.first }
        let order = core.ordered
        if order != ordered { ordered = order }
        let today = Day.today()
        let newCard = core.card(today: today)
        if newCard != card { card = newCard }
        let newGold = core.gold(today: today)
        if newGold != gold { gold = newGold }
        let left = core.rewindsLeft(today: today)
        if left != rewindsLeft { rewindsLeft = left }
    }

    func isGold(_ fact: Fact) -> Bool { gold.contains(fact.id) }

    /// The day `fact` came out gold, for "Gold card · Dec 10".
    func goldDay(of fact: Fact) -> Day? {
        guard gold.contains(fact.id) else { return nil }
        let core = FactCollection.core
        return core.card(today: Day.today()).rewards.first { core.stamps?[$0.iso] == fact.id }
    }

    /// Opens a missed day with a rewind. Only for a fact Past facts lists as missed.
    @discardableResult
    func rewind(_ fact: Fact) -> Bool {
        let today = Day.today()
        guard let day = DailyPick.releaseDay(fact), day < today, !ids.contains(fact.id) else { return false }
        var done = false
        FactCollection.update { done = $0.rewind(fact.id, today: today) }
        guard done else { return false }
        reload()
        CollectionCloud.push(FactCollection.core)
        return true
    }

    func collect(_ id: String) {
        guard !ids.contains(id) else { return }
        FactCollection.collect(factID: id)
        reload()
        CollectionCloud.push(FactCollection.core)
    }

    /// Collects `fact` when it is today's fact. A stale widget from yesterday, or a
    /// typed link, does not unlock anything.
    func collectIfToday(_ fact: Fact, today: Day = Day.today()) {
        guard DailyPick.pinnedFact(for: today, in: FactLoader.shared.facts, today: today)?.id == fact.id else { return }
        collect(fact.id)
    }

    /// Opening the app on a day collects that day's fact, whichever tab opens first.
    /// A fact with a question is the exception: answering it is what collects it.
    func collectToday(today: Day = Day.today()) {
        guard let fact = DailyPick.pinnedFact(for: today, in: FactLoader.shared.facts, today: today),
              !Self.waitsForAnswer(fact, today: today) else { return }
        collect(fact.id)
    }

    /// True when `fact` has a question nobody has answered today, so it is not
    /// collected yet. The widget and notification taps still collect: they show the fact.
    static func waitsForAnswer(_ fact: Fact, today: Day = Day.today()) -> Bool {
        fact.validQuiz != nil && QuizLog.core.answer(for: today)?.factID != fact.id
    }

    /// Pulls the iCloud copy in and pushes the merged one back.
    func sync() {
        let cloud = CollectionCloud.read()
        let merged = FactCollection.update {
            $0.merge(ids: cloud.ids, firstDay: cloud.firstDay, days: cloud.days,
                     stamps: cloud.stamps, rewinds: cloud.rewinds)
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
        WidgetState.defaults.removeObject(forKey: DebugMenu.activeKey)
        if mode == "new" { CollectionCloud.clear() }
        FactCollection.update {
            $0.migrate(hadPriorUse: mode == "all", released: FactLoader.shared.facts, keep: [],
                       launchDay: PastFacts.launchDay)
        }
        // `some`: a fresh install that has collected a fortnight of facts, so the
        // collect moment shows a believable number. Today's fact is left out.
        if mode == "some" {
            let today = UserDefaults.standard.string(forKey: "debugTodayFact")
            // `-debugCollectedBefore 30`: that many instead of 14 (screenshots vary the card number).
            let count = UserDefaults.standard.object(forKey: "debugCollectedBefore") != nil
                ? UserDefaults.standard.integer(forKey: "debugCollectedBefore") : 14
            let earlier = FactLoader.shared.facts.filter { $0.id != today }.prefix(count)
            FactCollection.update { core in
                for (i, fact) in earlier.enumerated() {
                    core.collect(fact.id, on: Day.today().adding(days: i - count))
                }
            }
        }
        // `-debugStamps 4`: that many stamps on the days before today (4 makes today gold).
        // `-debugRewinds 1`: that many rewinds to use in Past facts.
        let args = UserDefaults.standard
        if args.object(forKey: "debugStamps") != nil {
            DebugMenu.shared.setStamps(beforeToday: args.integer(forKey: "debugStamps"))
        }
        for _ in 0..<max(0, args.integer(forKey: "debugRewinds")) { DebugMenu.shared.addRewind() }
        // Launch arguments are not the debug menu: no DEBUG pill, iCloud sync as usual.
        WidgetState.defaults.removeObject(forKey: DebugMenu.activeKey)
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
    private static let stampsKey = "collection.stamps"
    private static let rewindsKey = "collection.rewinds"

    private static var store: NSUbiquitousKeyValueStore { .default }

    /// Paused while the debug menu is in use, so pretend days never reach the
    /// person's real collection on their other phones.
    private static var paused: Bool { DebugMenu.isActive }

    struct Copy {
        var ids: Set<String> = []
        var firstDay: String?
        var days: [String: String] = [:]
        var stamps: [String: String] = [:]
        var rewinds: Set<String> = []
    }

    static func read() -> Copy {
        guard !paused else { return Copy() }
        return Copy(ids: Set(store.array(forKey: idsKey) as? [String] ?? []),
                    firstDay: store.string(forKey: firstDayKey),
                    days: store.dictionary(forKey: daysKey) as? [String: String] ?? [:],
                    stamps: store.dictionary(forKey: stampsKey) as? [String: String] ?? [:],
                    rewinds: Set(store.array(forKey: rewindsKey) as? [String] ?? []))
    }

    static func push(_ core: FactCollection.Core) {
        guard !paused else { return }
        let cloud = read()
        var merged = core
        merged.merge(ids: cloud.ids, firstDay: cloud.firstDay, days: cloud.days,
                     stamps: cloud.stamps, rewinds: cloud.rewinds)
        let days = merged.days ?? [:], stamps = merged.stamps ?? [:], rewinds = merged.rewinds ?? []
        guard merged.ids != cloud.ids || merged.firstDay != cloud.firstDay || days != cloud.days
                || stamps != cloud.stamps || rewinds != cloud.rewinds else { return }
        store.set(Array(merged.ids).sorted(), forKey: idsKey)
        if let first = merged.firstDay { store.set(first, forKey: firstDayKey) }
        store.set(days, forKey: daysKey)
        store.set(stamps, forKey: stampsKey)
        store.set(Array(rewinds).sorted(), forKey: rewindsKey)
        store.synchronize()
    }

    #if DEBUG
    /// Empties the iCloud copy. Only the debug launch argument calls this.
    static func clear() {
        store.removeObject(forKey: idsKey)
        store.removeObject(forKey: firstDayKey)
        store.removeObject(forKey: daysKey)
        store.removeObject(forKey: stampsKey)
        store.removeObject(forKey: rewindsKey)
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
