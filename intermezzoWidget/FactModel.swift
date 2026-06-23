//
//  FactModel.swift
//  intermezzo
//
//  Created by Antigravity on 20/06/26.
//

import Foundation
import SwiftUI

public struct Category: Codable, Hashable {
    public let id: String
    public let name: String
    public let color: String
    public let description: String
}

public struct FactSource: Codable, Hashable {
    public let url: String
    public let domain: String
    public let faviconUrl: String?
    public let publicationName: String?
    public let publicationYear: String?
}

public struct Fact: Codable, Identifiable, Hashable {
    public let id: String
    public let categoryId: String
    public let topic: String
    public let fact: String
    public let deliveredAt: [String]
    public let count: Int
    public let sources: [FactSource]?
    public let sourceVerified: Bool? = nil  // nil = pre-existing, true = URL verified, false = unreachable
    
    enum CodingKeys: String, CodingKey {
        case id, categoryId, topic, fact, deliveredAt, count, sources, sourceVerified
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
    public var categoryColorHex: String {
        FactLoader.shared.categoryColor(for: categoryId)
    }
    
    // SwiftUI Color computed property
    public var color: Color {
        Color(hex: categoryColorHex)
    }
}

public struct FactData: Codable {
    public let version: Int
    public let categories: [Category]
    public let delivered: [Fact]
}

public class FactLoader {
    public static let shared = FactLoader()
    
    // MARK: - URLs
    private static let remoteURL = URL(string:
        "https://raw.githubusercontent.com/radityaaydin/intermezzo/main/intermezzo/viewmodels/facts.json"
    )
    private static let appGroupID = "group.app.intermezzo"
    
    private static let cacheURL: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("facts.json")
    }()
    
    private static let appGroupURL: URL? = {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("facts.json")
    }()
    
    // MARK: - State
    public private(set) var facts: [Fact] = []
    public private(set) var categories: [Category] = []
    private var categoryMap: [String: Category] = [:]
    
    private init() {
        loadFromBestSource()
    }
    
    // MARK: - Loading
    
    private func loadFromBestSource() {
        var foundURL: URL? = nil
        
        // 1. App Group container (populated by main app fetch)
        if let url = Self.appGroupURL, FileManager.default.fileExists(atPath: url.path) {
            foundURL = url
        }
        
        // 2. Documents cache
        if foundURL == nil, FileManager.default.fileExists(atPath: Self.cacheURL.path) {
            foundURL = Self.cacheURL
        }
        
        // 3. Class bundle (widget target)
        if foundURL == nil {
            let classBundle = Bundle(for: FactLoader.self)
            if let url = classBundle.url(forResource: "facts", withExtension: "json") {
                foundURL = url
            }
        }
        
        // 4. Main bundle
        if foundURL == nil, let url = Bundle.main.url(forResource: "facts", withExtension: "json") {
            foundURL = url
        }
        
        guard let url = foundURL else {
            self.facts = []
            self.categories = []
            self.categoryMap = [:]
            return
        }
        
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(FactData.self, from: data)
            self.facts = decoded.delivered
            self.categories = decoded.categories
            
            var map: [String: Category] = [:]
            for category in decoded.categories {
                map[category.id] = category
            }
            self.categoryMap = map
        } catch {
            print("Error decoding facts.json: \(error)")
            self.facts = []
            self.categories = []
            self.categoryMap = [:]
        }
    }
    
    // MARK: - Remote Fetch
    
    /// Fetches facts.json from GitHub Raw. If remote version is newer than cache,
    /// saves to both Documents cache and App Group container, then reloads.
    public func fetchRemoteIfNewer() async {
        guard let url = Self.remoteURL else { return }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }
            
            let remote = try JSONDecoder().decode(FactData.self, from: data)
            
            // Check version: only reload if remote is newer
            let currentVersion: Int
            if let cacheData = try? Data(contentsOf: Self.cacheURL),
               let cached = try? JSONDecoder().decode(FactData.self, from: cacheData) {
                currentVersion = cached.version
            } else {
                currentVersion = 0
            }
            
            guard remote.version > currentVersion else { return }
            
            // Save to cache + App Group
            try data.write(to: Self.cacheURL, options: .atomic)
            if let appGroup = Self.appGroupURL {
                try data.write(to: appGroup, options: .atomic)
            }
            
            // Reload
            loadFromBestSource()
            
        } catch {
            print("FactLoader: fetch error — \(error)")
        }
    }
    
    public func categoryColor(for id: String) -> String {
        return categoryMap[id]?.color ?? "#6B5CFF" // Fallback color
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