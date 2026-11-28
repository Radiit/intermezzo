import Foundation
import Testing
import UIKit
@testable import intermezzo

@MainActor
@Suite("Share card")
struct ShareCardTests {
    private func sample(text: String) -> Fact {
        Fact(id: "sample", categoryId: "space-physics", topic: "T", fact: text, deliveredAt: [], count: 1,
             sources: [FactSource(url: "https://www.example.com/a", domain: "www.example.com",
                                  faviconUrl: nil, publicationName: nil, publicationYear: nil)])
    }

    private func write(_ data: Data, as name: String) {
        // Set TEST_RUNNER_SHARECARD_OUT=/some/dir when running xcodebuild to inspect the PNGs.
        guard let dir = ProcessInfo.processInfo.environment["SHARECARD_OUT"] else { return }
        try? data.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name))
    }

    @Test func rendersA1080By1350PNG() throws {
        let fact = sample(text: "The first computer \"bug\" was literal. On September 9, 1947, engineers found a moth in a relay.")
        let image = try #require(ShareCard.image(for: fact))
        #expect(Int(image.size.width * image.scale) == 1080)
        #expect(Int(image.size.height * image.scale) == 1350)
        let data = try #require(image.pngData())
        write(data, as: "short.png")
    }

    @Test func theLongestFactInTheDataStillRenders() throws {
        let longest = (FactStore.loadBestLocal()?.delivered ?? []).max { $0.fact.count < $1.fact.count }
            ?? sample(text: String(repeating: "A long sentence about the world. ", count: 16))
        let data = try #require(ShareCard.pngData(for: longest))
        write(data, as: "longest.png")
        #expect(data.count > 10_000)
    }

    @Test func aFactWithoutAHookRenders() throws {
        let data = try #require(ShareCard.pngData(for: sample(text: String(repeating: "word ", count: 40))))
        write(data, as: "nohook.png")
    }
}
