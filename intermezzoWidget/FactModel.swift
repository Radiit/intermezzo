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
    
    public let facts: [Fact]
    public let categories: [Category]
    private let categoryMap: [String: Category]
    
    private init() {
        var foundURL: URL? = nil
        
        // 1. Try class bundle
        let classBundle = Bundle(for: FactLoader.self)
        if let url = classBundle.url(forResource: "facts", withExtension: "json") {
            foundURL = url
        }
        
        // 2. Try main bundle
        if foundURL == nil, let url = Bundle.main.url(forResource: "facts", withExtension: "json") {
            foundURL = url
        }
        
        // 3. Try absolute path fallback for local simulator/preview (Instant & safe)
        #if targetEnvironment(simulator)
        if foundURL == nil {
            let paths = [
                "/Users/radityaaydin/repos/intermezzo/intermezzoWidget/facts.json",
                "/Users/radityaaydin/repos/intermezzo/intermezzo/viewmodels/facts.json"
            ]
            for path in paths {
                if FileManager.default.fileExists(atPath: path) {
                    foundURL = URL(fileURLWithPath: path)
                    break
                }
            }
        }
        #endif
        
        guard let url = foundURL else {
            print("Error: facts.json not found in any bundle or fallback path")
            self.facts = []
            self.categories = []
            self.categoryMap = [:]
            return
        }
        
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            let decodedData = try decoder.decode(FactData.self, from: data)
            self.facts = decodedData.delivered
            self.categories = decodedData.categories
            
            var map: [String: Category] = [:]
            for category in decodedData.categories {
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
            (a, r, g, b) = (1, 1, 1, 0)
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
