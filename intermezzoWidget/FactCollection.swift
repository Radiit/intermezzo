//
//  FactCollection.swift
//  intermezzo
//
//  The facts this person has collected. Explore, Search and Past facts show only
//  these. A fact is collected when it is today's fact and the person meets it:
//  Today shows it, they open it from the widget or a notification, answer its
//  question (widget, app or notification) or save it.
//  Lives in intermezzoWidget/ so the widget's answer and save buttons collect too.
//

import Foundation

public nonisolated enum FactCollection {
    /// Pure state, so the rules are unit-tested without UserDefaults.
    public struct Core: Codable, Equatable, Sendable {
        public private(set) var ids: Set<String> = []
        /// Day.iso of the first day in the collection. Past facts start here.
        public private(set) var firstDay: String?
        /// True once the one-time move to collections has run on this device.
        public private(set) var migrated = false
        /// Day.iso each fact was collected on. Optional so collections saved before
        /// numbering decode; a fact missing here counts as collected before the rest.
        public private(set) var days: [String: String]?
        /// Stamps for the stamp card: Day.iso -> the fact collected as that day's fact,
        /// on that day. Optional so older collections decode (with no stamps).
        public private(set) var stamps: [String: String]?
        /// Facts collected with a rewind (a missed day opened later).
        public private(set) var rewinds: Set<String>?

        public init(ids: Set<String> = [], firstDay: String? = nil, migrated: Bool = false,
                    days: [String: String]? = nil, stamps: [String: String]? = nil,
                    rewinds: Set<String>? = nil) {
            self.ids = ids
            self.firstDay = firstDay
            self.migrated = migrated
            self.days = days
            self.stamps = stamps
            self.rewinds = rewinds
        }

        public var first: Day? { firstDay.flatMap(Day.init(isoPrefix:)) }

        public func contains(_ id: String) -> Bool { ids.contains(id) }

        /// Adds `id`, and stamps `day` on the stamp card. Every surface that collects
        /// (Today, an answer, a widget or notification tap, a save) only ever collects
        /// that day's fact, so a new fact here is always "today's fact, today".
        /// Returns false when it was already collected.
        @discardableResult
        public mutating func collect(_ id: String, on day: Day) -> Bool {
            noteDay(day)
            guard ids.insert(id).inserted else { return false }
            noteCollected(id, on: day.iso)
            stamp(day, with: id)
            return true
        }

        // MARK: Stamp card

        /// The stamp card as it stands on `today`.
        public func card(today: Day) -> StampCard {
            StampCard(stamps: (stamps ?? [:]).compactMap { Day(isoPrefix: $0.key) }, today: today)
        }

        /// Facts that came out gold: the fact stamped on each day a card was completed.
        public func gold(today: Day) -> Set<String> {
            Set(card(today: today).rewards.compactMap { stamps?[$0.iso] })
        }

        /// Rewinds earned (one per full card) and not used yet.
        public func rewindsLeft(today: Day) -> Int {
            max(0, card(today: today).rewards.count - (rewinds?.count ?? 0))
        }

        /// Collects a missed fact with a rewind. No stamp: a rewind is not a visit on
        /// that day. Returns false when there is no rewind left or it is already collected.
        /// The caller checks that `id` is a missed day listed in Past facts.
        @discardableResult
        public mutating func rewind(_ id: String, today: Day) -> Bool {
            guard rewindsLeft(today: today) > 0, !ids.contains(id) else { return false }
            ids.insert(id)
            noteCollected(id, on: today.iso)
            var used = rewinds ?? []
            used.insert(id)
            rewinds = used
            return true
        }

        private mutating func stamp(_ day: Day, with id: String) {
            var all = stamps ?? [:]
            guard all[day.iso] == nil else { return }
            all[day.iso] = id
            stamps = all
        }

        /// The fact's place in this collection, from 1: ordered by the day it was
        /// collected, then by id. Facts with no day (kept from before numbering) come first.
        public func number(of id: String) -> Int? {
            guard ids.contains(id) else { return nil }
            return ordered.firstIndex(of: id).map { $0 + 1 }
        }

        /// Collected ids in numbering order.
        public var ordered: [String] {
            ids.sorted { a, b in
                let da = days?[a] ?? "", db = days?[b] ?? ""
                return da == db ? a < b : da < db
            }
        }

        /// One-time move to collections. People who used the app before keep every
        /// fact released so far (and Past facts from `launchDay`); a fresh install
        /// starts empty. Anything already saved or answered is kept either way.
        public mutating func migrate(hadPriorUse: Bool, released: [Fact], keep: Set<String>,
                                     launchDay: Day) {
            guard !migrated else { return }
            migrated = true
            ids.formUnion(keep)
            if hadPriorUse {
                ids.formUnion(released.map(\.id))
                noteDay(launchDay)
                // Kept facts are numbered in release order, before anything collected later.
                for fact in released {
                    noteCollected(fact.id, on: (DailyPick.releaseDay(fact) ?? launchDay).iso)
                }
            }
        }

        /// Union with another copy (iCloud). Never loses a fact; each fact keeps the
        /// earlier of the two days, so numbers agree across phones once both have synced.
        public mutating func merge(ids other: Set<String>, firstDay otherFirst: String?,
                                   days otherDays: [String: String] = [:],
                                   stamps otherStamps: [String: String] = [:],
                                   rewinds otherRewinds: Set<String> = []) {
            ids.formUnion(other)
            if let day = otherFirst.flatMap(Day.init(isoPrefix:)) { noteDay(day) }
            for (id, day) in otherDays where ids.contains(id) { noteCollected(id, on: day) }
            // Stamps and rewinds are unions too, so both phones compute the same card.
            if !otherStamps.isEmpty {
                var all = stamps ?? [:]
                for (day, id) in otherStamps where all[day] == nil { all[day] = id }
                stamps = all
            }
            if !otherRewinds.isEmpty { rewinds = (rewinds ?? []).union(otherRewinds) }
        }

        // MARK: Debug menu

        /// Forgets `id` and the stamp on `day`, as if it was never collected.
        /// Only the debug menu calls this.
        public mutating func debugForget(_ id: String, day: Day) {
            ids.remove(id)
            days?[id] = nil
            if stamps?[day.iso] == id { stamps?[day.iso] = nil }
            rewinds?.remove(id)
        }

        /// Replaces the stamps with one on each of `days` (debug menu).
        public mutating func debugSetStamps(_ newStamps: [String: String]) {
            stamps = newStamps
        }

        /// Records `day` for `id` unless an earlier day is already recorded.
        private mutating func noteCollected(_ id: String, on day: String) {
            var all = days ?? [:]
            if let current = all[id], current <= day { return }
            all[id] = day
            days = all
        }

        private mutating func noteDay(_ day: Day) {
            if let current = first, current <= day { return }
            firstDay = day.iso
        }
    }

    /// Whether this device used the app before collections shipped. Generous on
    /// purpose: wrongly keeping a new person's library costs nothing, wrongly
    /// emptying a long-time user's library costs their trust.
    public static func hadPriorUse(bookmarks: Set<String>, answeredDays: Int,
                                   lastRemoteCheck: Date?, appSettingsKeys: Set<String>) -> Bool {
        !bookmarks.isEmpty || answeredDays > 0 || lastRemoteCheck != nil || !appSettingsKeys.isEmpty
    }

    /// The stamp card: a stamp for each day today's fact was collected. Each stamp lasts
    /// `lifetime` days, and `size` stamps within that time complete a card. A completed
    /// card makes that day's fact gold and earns one rewind; the next card starts empty.
    /// Pure and computed from the stamps alone, so two phones with the same stamps agree.
    public struct StampCard: Equatable, Sendable {
        public static let size = 5
        public static let lifetime = 7

        /// Days a card was completed on, oldest first.
        public let rewards: [Day]
        /// Stamps on the current card, oldest first.
        public let current: [Day]
        /// Stamps on the current card that drop off tomorrow.
        public let fading: Int

        public var filled: Int { current.count }
        public var left: Int { Self.size - filled }

        public init(stamps: [Day], today: Day) {
            var open: [Day] = []
            var rewards: [Day] = []
            for day in Set(stamps).sorted() where day <= today {
                open.removeAll { day.days(since: $0) >= Self.lifetime }
                open.append(day)
                if open.count == Self.size {
                    rewards.append(day)
                    open = []
                }
            }
            open.removeAll { today.days(since: $0) >= Self.lifetime }
            self.rewards = rewards
            self.current = open
            self.fading = open.filter { today.days(since: $0) == Self.lifetime - 1 }.count
        }

        /// True when a card was completed on `day`.
        public func completed(on day: Day) -> Bool { rewards.last == day }
    }

    /// Collected / total facts per category id.
    public static func progress(of facts: [Fact], collected: Set<String>) -> [String: (collected: Int, total: Int)] {
        var result: [String: (collected: Int, total: Int)] = [:]
        for fact in facts {
            var entry = result[fact.categoryId] ?? (collected: 0, total: 0)
            entry.total += 1
            if collected.contains(fact.id) { entry.collected += 1 }
            result[fact.categoryId] = entry
        }
        return result
    }

    // MARK: Persistence (App Group)

    private static let key = "collection.v1"

    public static var core: Core {
        guard let data = WidgetState.defaults.data(forKey: key),
              let core = try? JSONDecoder().decode(Core.self, from: data) else { return Core() }
        return core
    }

    /// Reads, changes and saves the stored collection. Returns it afterwards.
    @discardableResult
    public static func update(_ change: (inout Core) -> Void) -> Core {
        var state = core
        let before = state
        change(&state)
        if state != before, let data = try? JSONEncoder().encode(state) {
            WidgetState.defaults.set(data, forKey: key)
        }
        return state
    }

    /// Collects `factID` on `today`, from any surface (widget, app, notification).
    public static func collect(factID: String, today: Day = Day.today()) {
        update { $0.collect(factID, on: today) }
    }
}
