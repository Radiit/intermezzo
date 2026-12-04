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

        public init(ids: Set<String> = [], firstDay: String? = nil, migrated: Bool = false) {
            self.ids = ids
            self.firstDay = firstDay
            self.migrated = migrated
        }

        public var first: Day? { firstDay.flatMap(Day.init(isoPrefix:)) }

        public func contains(_ id: String) -> Bool { ids.contains(id) }

        /// Adds `id`. Returns false when it was already collected.
        @discardableResult
        public mutating func collect(_ id: String, on day: Day) -> Bool {
            noteDay(day)
            return ids.insert(id).inserted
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
            }
        }

        /// Union with another copy (iCloud). Never loses a fact.
        public mutating func merge(ids other: Set<String>, firstDay otherFirst: String?) {
            ids.formUnion(other)
            if let day = otherFirst.flatMap(Day.init(isoPrefix:)) { noteDay(day) }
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
    public static func collect(factID: String, today: Day = Day(.now)) {
        update { $0.collect(factID, on: today) }
    }
}
