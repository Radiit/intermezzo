import Foundation
import Testing
@testable import intermezzo

@Suite("Fact model")
struct FactModelTests {
    private func decode(_ extra: String) throws -> Fact {
        let json = """
        {"id":"a","categoryId":"c","topic":"t","fact":"Text.","deliveredAt":[],"count":1\(extra)}
        """
        return try JSONDecoder().decode(Fact.self, from: Data(json.utf8))
    }

    @Test func oldFactsWithoutEvidenceStillDecode() throws {
        let fact = try decode("")
        #expect(fact.sourceQuote == nil)
        #expect(fact.checkedAt == nil)
        #expect(fact.checkedDay == nil)
    }

    @Test func evidenceFieldsDecode() throws {
        let fact = try decode(#","sourceVerified":true,"sourceQuote":"a line","checkedAt":"2026-11-28""#)
        #expect(fact.sourceVerified == true)
        #expect(fact.sourceQuote == "a line")
        #expect(fact.checkedDay == Day(year: 2026, month: 11, day: 28))
    }

    @Test func newerSchemaIsRejectedNotThrown() throws {
        let json = #"{"schemaVersion":2,"version":9,"categories":[],"delivered":[]}"#
        #expect(try FactStore.decodeSupported(Data(json.utf8)) == nil)
    }

    @Test func currentSchemaDecodes() throws {
        let json = #"{"schemaVersion":1,"version":9,"categories":[],"delivered":[]}"#
        #expect(try FactStore.decodeSupported(Data(json.utf8))?.version == 9)
    }

    @Test func pagerNeverDropsWords() {
        let text = (1...120).map { "word\($0)" }.joined(separator: " ") + "."
        let pages = FactPager.pages(for: text, budget: 140)
        #expect(pages.count > 1)
        #expect(pages.joined(separator: " ") == text)
        #expect(pages.allSatisfy { $0.count <= 140 })
    }

    @Test func shortTextIsOnePage() {
        #expect(FactPager.pages(for: "Short.", budget: 140) == ["Short."])
    }
}

@Suite("Report a mistake")
struct ReportMistakeTests {
    private let sample = Fact(
        id: "octopus-hearts", categoryId: "life-sciences", topic: "Biology",
        fact: "Octopuses have three hearts & blue blood.", deliveredAt: [], count: 1, sources: []
    )

    @Test func usesTheAgreedAddressAndSubject() throws {
        let url = try #require(ReportMistake.url(for: sample))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.scheme == "mailto")
        #expect(components.path == "radityaaydin@gmail.com")
        #expect(components.queryItems?.first { $0.name == "subject" }?.value == "false intermezzo")
    }

    @Test func bodyCarriesTheFactIDAndTextIntact() throws {
        let url = try #require(ReportMistake.url(for: sample))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let body = try #require(components.queryItems?.first { $0.name == "body" }?.value)
        #expect(body.contains("octopus-hearts"))
        #expect(body.contains("three hearts & blue blood."))
    }
}

@Suite("Photo of the day")
struct FactImageTests {
    private func image(_ url: String) -> FactImage {
        FactImage(url: url, credit: "NASA, ESA", license: "CC BY 4.0", licenseUrl: nil,
                  page: "https://commons.wikimedia.org/wiki/File:Crab.jpg")
    }

    @Test func onlyHttpsWikimediaFilesLoad() {
        #expect(image("https://thumb.wikimedia.org/a/800px-Crab.jpg").imageURL != nil)
        #expect(image("https://upload.wikimedia.org/a/Crab.jpg").imageURL != nil)
        #expect(image("http://upload.wikimedia.org/a/Crab.jpg").imageURL == nil)
        #expect(image("https://example.com/Crab.jpg").imageURL == nil)
        #expect(image("https://wikimedia.org.evil.com/Crab.jpg").imageURL == nil)
    }

    @Test func creditSaysItIsDithered() {
        #expect(image("https://upload.wikimedia.org/a.jpg").creditLine == "Photo: NASA, ESA · CC BY 4.0 · dithered")
    }

    @Test func decodesWithAndWithoutImage() throws {
        let base = #"{"id":"a","categoryId":"c","topic":"t","fact":"Text.","deliveredAt":[],"count":1"#
        #expect(try JSONDecoder().decode(Fact.self, from: Data((base + "}").utf8)).image == nil)
        let json = base + #","image":{"url":"https://upload.wikimedia.org/a.jpg","credit":"Jane","license":"CC0","page":"https://commons.wikimedia.org/wiki/File:a.jpg"},"imageChecked":"2026-12-03"}"#
        let fact = try JSONDecoder().decode(Fact.self, from: Data(json.utf8))
        #expect(fact.image?.license == "CC0")
        #expect(fact.image?.licenseUrl == nil)
    }
}
