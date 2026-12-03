//
//  FactModel.swift
//  intermezzo
//
//  Created by Antigravity on 20/06/26.
//

import Foundation
import SwiftUI
import WidgetKit

// Model types are explicitly `nonisolated` because the app target defaults to
// MainActor isolation while the widget target does not. Keeping them
// nonisolated + Sendable lets us decode off the main thread in both targets.

public nonisolated struct Category: Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let color: String
    public let description: String
}

public nonisolated struct FactSource: Codable, Hashable, Sendable {
    public let url: String
    public let domain: String
    public let faviconUrl: String?
    public let publicationName: String?
    public let publicationYear: String?
}

/// A 3-option question about a fact ("guess first"). Options are short answers,
/// never statements, so nothing false is ever shown as a claim.
public nonisolated struct Quiz: Codable, Hashable, Sendable {
    public let question: String
    public let choices: [String]
    /// Index into `choices` of the correct option.
    public let answer: Int

    public init(question: String, choices: [String], answer: Int) {
        self.question = question
        self.choices = choices
        self.answer = answer
    }

    public static let maxQuestionLength = 110
    /// The question is shown on its own (widget, notification), so it must name its subject.
    public static let minQuestionLength = 30
    public static let minQuestionWords = 6
    public static let maxChoiceLength = 24

    /// Same rules as scripts/validate_facts.py. A quiz that breaks them is not shown.
    public var isValid: Bool {
        let q = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (Self.minQuestionLength...Self.maxQuestionLength).contains(q.count), q.hasSuffix("?"),
              q.split(whereSeparator: \.isWhitespace).count >= Self.minQuestionWords else { return false }
        guard choices.count == 3, (0..<3).contains(answer) else { return false }
        let trimmed = choices.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard trimmed.allSatisfy({ (1...Self.maxChoiceLength).contains($0.count) && !$0.contains(".") }) else { return false }
        return Set(trimmed.map { $0.lowercased() }).count == 3
    }

    public var correctChoice: String { choices[answer] }
}

/// Photo of the day: a freely licensed Wikimedia file (see scripts/images.py).
/// The app always shows it dithered, so the credit says so.
public nonisolated struct FactImage: Codable, Hashable, Sendable {
    public let url: String
    public let credit: String
    public let license: String
    public let licenseUrl: String?
    public let page: String

    /// Only https Wikimedia files are loaded; anything else is ignored.
    public var imageURL: URL? {
        guard let url = URL(string: url), url.scheme == "https",
              let host = url.host, host == "wikimedia.org" || host.hasSuffix(".wikimedia.org") else { return nil }
        return url
    }

    public var pageURL: URL? { URL(string: page) }

    /// "Photo: Jane Doe · CC BY-SA 4.0 · dithered"
    public var creditLine: String { "Photo: \(credit) · \(license) · dithered" }
}

public nonisolated struct Fact: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let categoryId: String
    public let topic: String
    public let fact: String
    public let deliveredAt: [String]
    public let count: Int
    public let sources: [FactSource]?
    // `var`, not `let`: a `let` with an initial value is never decoded by Codable,
    // so the JSON value was silently dropped. nil = pre-existing, true = URL verified,
    // false = unreachable.
    public var sourceVerified: Bool? = nil
    /// The line from `sources[0]` that backs the claim, copied verbatim by the
    /// pipeline's checker. nil on facts checked before this field existed.
    public var sourceQuote: String? = nil
    /// "YYYY-MM-DD" (UTC) of the last source check. nil = never checked.
    public var checkedAt: String? = nil
    /// The day's question. nil = statement mode (no quiz yet, or it failed its check).
    public var quiz: Quiz? = nil
    /// Photo of the day, or nil (the app shows Mezzo instead).
    public var image: FactImage? = nil

    enum CodingKeys: String, CodingKey {
        case id, categoryId, topic, fact, deliveredAt, count, sources, sourceVerified
        case sourceQuote, checkedAt, quiz, image
    }

    /// The quiz only when it passes every rule; anything else falls back to statement mode.
    public var validQuiz: Quiz? {
        guard let quiz, quiz.isValid else { return nil }
        return quiz
    }

    /// Day of the last source check, for display.
    public var checkedDay: Day? {
        checkedAt.flatMap(Day.init(isoPrefix:))
    }

    // Computed property for topic badge (uppercase)
    public var displayTopic: String {
        topic.uppercased()
    }

    // Computed property for capitalized display title
    public var displayTitle: String {
        id.replacingOccurrences(of: "-", with: " ").uppercased()
    }

    // Helper to get sentence detail points
    public var detailPoints: [String] {
        let sentences = fact.components(separatedBy: ". ")
        return sentences
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { sentence in
                sentence.hasSuffix(".") ? sentence : sentence + "."
            }
    }

    // Computed property for category color hex code
    @MainActor public var categoryColorHex: String {
        FactLoader.shared.categoryColor(for: categoryId)
    }

    // SwiftUI Color computed property
    @MainActor public var color: Color {
        Color(hex: categoryColorHex)
    }
}

public nonisolated struct FactData: Codable, Sendable {
    /// Shape of the JSON. Bumped only on incompatible changes. Missing = 1.
    public let schemaVersion: Int
    /// Content revision. Bumped by `generate_facts.py` on every new batch.
    public let version: Int
    public let categories: [Category]
    public let delivered: [Fact]

    enum CodingKeys: String, CodingKey {
        case schemaVersion, version, categories, delivered
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        version = try c.decode(Int.self, forKey: .version)
        categories = try c.decode([Category].self, forKey: .categories)
        delivered = try c.decode([Fact].self, forKey: .delivered)
    }
}

// MARK: - Store (files + network, no UI state)

/// File and network access for facts.json. Nonisolated so both the app
/// (via `FactLoader`) and the widget's `TimelineProvider` can use it off the main thread.
public nonisolated enum FactStore {
    /// Highest `schemaVersion` this build understands. Remote data with a higher
    /// value is ignored until the app is updated.
    public static let supportedSchemaVersion = 1

    static let appGroupID = "group.app.intermezzo"
    private static let productionURL = URL(string:
        "https://raw.githubusercontent.com/Radiit/intermezzo/main/intermezzo/viewmodels/facts.json"
    )
    private static let etagKey = "FactStore.remoteETag"
    private static let lastCheckKey = "FactStore.lastRemoteCheck"

    /// Remote source. In DEBUG builds it can be overridden for testing with the
    /// launch argument `-FactsRemoteURL http://localhost:8000/facts.json`.
    static var remoteURL: URL? {
        #if DEBUG
        if let override = UserDefaults.standard.string(forKey: "FactsRemoteURL"),
           let url = URL(string: override) {
            return url
        }
        #endif
        return productionURL
    }

    /// Shared between app and widget when the App Group is entitled.
    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    static var cacheURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("facts.json")
    }

    static var appGroupURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("facts.json")
    }

    /// Time of the last successful response (200 or 304) from the remote.
    public static var lastRemoteCheck: Date? {
        sharedDefaults.object(forKey: lastCheckKey) as? Date
    }

    public static func isRemoteCheckStale(maxAge: TimeInterval) -> Bool {
        guard let last = lastRemoteCheck else { return true }
        return Date().timeIntervalSince(last) >= maxAge
    }

    // MARK: Release schedule

    /// Facts released on the user's local `today` (or that have no release day),
    /// in file order. Release is by calendar day, see `DailyPick`.
    public static func released(_ facts: [Fact], today: Day = Day(.now)) -> [Fact] {
        DailyPick.released(facts, today: today)
    }

    // MARK: Local

    private final class BundleToken {}

    /// Reads every local copy (App Group, Documents, bundles) and returns the one
    /// with the highest content `version`. Picking the max (instead of the first
    /// file found) means an app update that ships newer bundled data wins over a
    /// stale cache.
    public static func loadBestLocal() -> FactData? {
        var candidates: [URL] = []
        if let url = appGroupURL { candidates.append(url) }
        candidates.append(cacheURL)
        if let url = Bundle(for: BundleToken.self).url(forResource: "facts", withExtension: "json") {
            candidates.append(url)
        }
        if let url = Bundle.main.url(forResource: "facts", withExtension: "json") {
            candidates.append(url)
        }

        var best: FactData?
        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            do {
                let data = try Data(contentsOf: url)
                guard let decoded = try decodeSupported(data) else {
                    print("FactStore: skipping \(url.lastPathComponent) — unsupported schema")
                    continue
                }
                if decoded.version > (best?.version ?? Int.min) {
                    best = decoded
                }
            } catch {
                print("FactStore: error decoding \(url.path): \(error)")
            }
        }
        return best
    }

    private struct Header: Decodable {
        let schemaVersion: Int?
    }

    /// Decodes facts.json, or returns nil when its schema is newer than this build
    /// supports. The schema is checked first with a tiny header decode, so an
    /// incompatible future shape is rejected instead of throwing.
    static func decodeSupported(_ data: Data) throws -> FactData? {
        let header = try JSONDecoder().decode(Header.self, from: data)
        guard (header.schemaVersion ?? 1) <= supportedSchemaVersion else { return nil }
        return try JSONDecoder().decode(FactData.self, from: data)
    }

    // MARK: Remote

    public enum RemoteResult: Sendable {
        /// 304 — the stored ETag still matches.
        case notModified
        /// 200, but not newer than what is already loaded.
        case notNewer(remoteVersion: Int)
        /// 200 with a schemaVersion this build cannot read.
        case unsupportedSchema
        /// New data was written to disk.
        case updated(FactData)
    }

    public enum FetchError: Error {
        case noURL
        case badStatus(Int)
    }

    /// Conditional GET (If-None-Match). On newer, supported data it writes to the
    /// App Group container and the Documents cache. Runs off the main actor.
    @concurrent
    public static func fetchRemote(currentVersion: Int) async throws -> RemoteResult {
        guard let url = remoteURL else { throw FetchError.noURL }

        // Ignore URLCache so our own ETag logic decides; otherwise URLSession can
        // turn a 304 into a cached 200 and we would re-decode every time.
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        let defaults = sharedDefaults
        if let etag = defaults.string(forKey: etagKey) {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw FetchError.badStatus(-1) }

        if http.statusCode == 304 {
            defaults.set(Date(), forKey: lastCheckKey)
            return .notModified
        }
        guard http.statusCode == 200 else { throw FetchError.badStatus(http.statusCode) }

        guard let remote = try decodeSupported(data) else {
            // Do not store the ETag: once the app supports this schema it must
            // download the body again instead of getting a 304.
            defaults.set(Date(), forKey: lastCheckKey)
            return .unsupportedSchema
        }

        if remote.version > currentVersion {
            try persist(data)
        }

        // Store the ETag only after the body is safely on disk (or not needed).
        if let etag = http.value(forHTTPHeaderField: "ETag") {
            defaults.set(etag, forKey: etagKey)
        }
        defaults.set(Date(), forKey: lastCheckKey)

        return remote.version > currentVersion ? .updated(remote) : .notNewer(remoteVersion: remote.version)
    }

    private static func persist(_ data: Data) throws {
        if let appGroup = appGroupURL {
            try data.write(to: appGroup, options: .atomic)
        }
        try data.write(to: cacheURL, options: .atomic)
    }
}

// MARK: - Loader (observable UI state)

@MainActor
@Observable
public final class FactLoader {
    public static let shared = FactLoader()

    /// Foreground refresh throttle (app). Cold launch always checks.
    public nonisolated static let foregroundRefreshInterval: TimeInterval = 6 * 60 * 60

    // MARK: - State
    /// Facts visible right now (release date passed).
    public private(set) var facts: [Fact] = []
    public private(set) var categories: [Category] = []
    /// Content version of the data currently shown.
    public private(set) var version: Int = 0

    @ObservationIgnored private var allFacts: [Fact] = []
    /// Every fact in the file, including ones scheduled for later days.
    /// Used to plan ahead (notifications); views should read `facts`.
    public var scheduledFacts: [Fact] { allFacts }
    @ObservationIgnored private var categoryMap: [String: Category] = [:]
    @ObservationIgnored private var inFlight: Task<Void, Never>?

    private init() {
        if let data = FactStore.loadBestLocal() {
            apply(data)
        } else {
            print("FactLoader: no local facts.json found")
        }
    }

    private func apply(_ data: FactData) {
        allFacts = data.delivered
        facts = FactStore.released(allFacts)
        categories = data.categories
        version = data.version
        categoryMap = Dictionary(data.categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Re-applies the release schedule, so a fact scheduled for today appears
    /// without new data. Cheap; call when the app becomes active.
    public func refreshReleasedFacts(now: Date = .now) {
        let visible = FactStore.released(allFacts, today: Day(now))
        if visible.map(\.id) != facts.map(\.id) {
            facts = visible
            print("FactLoader: \(visible.count)/\(allFacts.count) facts released")
        }
    }

    // MARK: - Remote Fetch

    /// Fetches only if the last successful remote check is older than `maxAge`.
    public func refreshIfStale(maxAge: TimeInterval = FactLoader.foregroundRefreshInterval) async {
        var maxAge = maxAge
        #if DEBUG
        // Testing: `-FactsRefreshInterval 0` checks on every foreground.
        if let override = UserDefaults.standard.object(forKey: "FactsRefreshInterval") as? String,
           let seconds = TimeInterval(override) {
            maxAge = seconds
        }
        #endif
        guard FactStore.isRemoteCheckStale(maxAge: maxAge) else { return }
        await fetchRemoteIfNewer()
    }

    /// Conditional fetch of facts.json. If the remote content version is newer than
    /// the one loaded, it is saved, published to observers and the widget is reloaded.
    /// Concurrent calls share one request.
    public func fetchRemoteIfNewer() async {
        if let inFlight {
            await inFlight.value
            return
        }
        let task = Task { await performFetch() }
        inFlight = task
        await task.value
        inFlight = nil
    }

    private func performFetch() async {
        do {
            // Network + decode run off the main actor (@concurrent); only the
            // Sendable FactData result comes back here.
            let result = try await FactStore.fetchRemote(currentVersion: version)
            switch result {
            case .updated(let data):
                apply(data)
                WidgetCenter.shared.reloadAllTimelines()
                print("FactLoader: updated to version \(data.version), \(facts.count)/\(allFacts.count) facts released")
            case .notModified:
                print("FactLoader: remote not modified (304)")
            case .notNewer(let remoteVersion):
                print("FactLoader: remote version \(remoteVersion) is not newer than \(version)")
            case .unsupportedSchema:
                print("FactLoader: remote schemaVersion newer than supported (\(FactStore.supportedSchemaVersion)); ignored")
            }
        } catch {
            print("FactLoader: fetch error — \(error)")
        }
    }

    public func categoryColor(for id: String) -> String {
        return categoryMap[id]?.color ?? "#6B5CFF" // Fallback color
    }
}

extension Fact {
    /// Editorial split: the first sentence as a hook, the rest as body.
    /// Falls back to no hook when the first sentence is too long to headline.
    public nonisolated var hookAndBody: (hook: String?, body: String) {
        let chars = Array(fact)
        for i in chars.indices where ".!?".contains(chars[i]) {
            let next = i + 1
            guard next < chars.count, chars[next] == " " else { continue }
            let hook = String(chars[...i]).trimmingCharacters(in: .whitespaces)
            let rest = String(chars[next...]).trimmingCharacters(in: .whitespaces)
            guard hook.count >= 20, hook.count <= 120, !rest.isEmpty else { break }
            return (hook, rest)
        }
        return (nil, fact)
    }
}

// MARK: - Hex Color Support
extension Color {
    public init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Previews Mock Data
extension Fact {
    public static let mock = Fact(
        id: "octopus-hearts",
        categoryId: "life-sciences",
        topic: "Animals/Biology",
        fact: "Octopuses have three hearts. Two pump blood to the gills, while the third (systemic) heart pumps oxygenated blood to the organs. During jet-propelled swimming, the pressure inside the mantle compresses the vein feeding the systemic heart, causing it to stop momentarily.",
        deliveredAt: ["2026-03-23T01:31:00+08:00"],
        count: 4,
        sources: [
            FactSource(url: "https://www.smithsonianmag.com/science-nature/ten-wild-facts-about-octopuses-they-have-three-hearts-big-brains-and-blue-blood-7625828/", domain: "smithsonianmag.com", faviconUrl: nil, publicationName: "Smithsonian Magazine", publicationYear: "2013")
        ]
    )
}