//
//  ReviewPrompt.swift
//  intermezzo
//
//  Asks for an App Store rating with the system sheet, once per app version,
//  after the person has saved their third fact. The decision is a pure function
//  so it can be tested; BookmarkManager records the counts.
//

import Foundation

public nonisolated enum ReviewPrompt {
    public static let savesNeeded = 3

    public static func shouldPrompt(saveCount: Int, promptedVersion: String?, currentVersion: String) -> Bool {
        saveCount >= savesNeeded && promptedVersion != currentVersion
    }
}
