//
//  ReportMistake.swift
//  intermezzo
//
//  "Report a mistake" is a mailto link: no backend, no account, nothing sent
//  until the person presses Send in their own mail app.
//

import Foundation

public nonisolated enum ReportMistake {
    /// Where reports go. Also named on the support and privacy pages.
    public static let address = "radityaaydin@gmail.com"
    /// Fixed subject so reports are easy to filter.
    public static let subject = "false intermezzo"

    /// A prefilled email about `fact`: the subject is fixed, the body carries the
    /// fact id and text so the report is useful without any follow-up.
    public static func url(for fact: Fact) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = address
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: "Fact: \(fact.id)\n\n\(fact.fact)\n\nWhat's wrong:\n"),
        ]
        return components.url
    }
}
