//
//  WidgetTutorial.swift
//  intermezzo
//
//  The widget is the product, but adding a widget is not obvious: it lives in
//  the Home Screen editor, not in the app. This file holds the step copy and the
//  rule for when to offer the tutorial; WidgetTutorialView draws it.
//

import Foundation
import WidgetKit

public nonisolated enum WidgetTutorial {
    public struct Step: Identifiable, Equatable, Sendable {
        public let id: Int
        public let symbol: String
        public let title: String
        public let detail: String
    }

    /// UserDefaults key: the card and the first-run guide are finished for good.
    /// Set when the person closes the card, or as soon as they are using the widget.
    public static let dismissedKey = "widgetTutorial.dismissed"
    /// UserDefaults key: the guide already opened by itself once.
    public static let autoShownKey = "widgetTutorial.autoShown"

    public static let homeScreenSteps: [Step] = [
        Step(id: 1, symbol: "hand.tap", title: "Touch and hold",
             detail: "Press an empty spot on your Home Screen until the icons start to wiggle."),
        Step(id: 2, symbol: "plus.circle", title: "Tap Edit, then Add Widget",
             detail: "Edit is in the top-left corner. The + button there does the same."),
        Step(id: 3, symbol: "magnifyingglass", title: "Search for Intermezzos",
             detail: "Type the name in the search field, then tap Intermezzos."),
        Step(id: 4, symbol: "rectangle.3.group", title: "Pick a size and tap Add Widget",
             detail: "Swipe to compare small, medium and large. Larger sizes show more of the fact. Tap Done."),
    ]

    public static let lockScreenSteps: [Step] = [
        Step(id: 1, symbol: "hand.tap", title: "Touch and hold the Lock Screen",
             detail: "Unlock with Face ID first, then press and hold on the Lock Screen."),
        Step(id: 2, symbol: "slider.horizontal.3", title: "Tap Customize, then Lock Screen",
             detail: "Choose the Lock Screen, not the Home Screen."),
        Step(id: 3, symbol: "plus.rectangle.on.rectangle", title: "Tap the area under the clock",
             detail: "Find Intermezzos in the list and pick the wide or the one-line widget."),
    ]

    public static let widgetTips: [Step] = [
        Step(id: 1, symbol: "arrow.down.circle", title: "Tap the arrow to keep reading",
             detail: "Long facts continue on the next page, so nothing is cut off."),
        Step(id: 2, symbol: "bookmark", title: "Tap the bookmark to save it",
             detail: "Saved facts also appear in the app's Saved tab."),
        Step(id: 3, symbol: "link", title: "Tap a source to check it",
             detail: "It opens in Safari, so you can see where the fact comes from."),
        Step(id: 4, symbol: "arrow.up.forward.app", title: "Tap anywhere else to open the fact",
             detail: "You land on the full fact, with its quote and sources."),
    ]

    /// Offer the Today card only once we know the widget is not installed and the
    /// person has not closed it. Unknown (the check failed) means do not nag.
    public static func shouldShowCard(installedWidgets: Int?, dismissed: Bool) -> Bool {
        guard let installedWidgets else { return false }
        return installedWidgets == 0 && !dismissed
    }

    /// A widget on any Home Screen, Lock Screen or StandBy means the tutorial did its job.
    public static func hasUsedWidget(installedWidgets: Int?) -> Bool {
        (installedWidgets ?? 0) > 0
    }

    /// Finishes the tutorial permanently: the card never comes back, even if the
    /// widget is removed later or WidgetKit cannot be reached.
    public static func markUsed(in defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: dismissedKey)
    }

    /// The guide opens by itself exactly once: on the first launch where the widget
    /// is not installed, the card has not been closed, and it has not opened before.
    public static func shouldAutoPresent(installedWidgets: Int?, dismissed: Bool, alreadyShown: Bool) -> Bool {
        shouldShowCard(installedWidgets: installedWidgets, dismissed: dismissed) && !alreadyShown
    }

    /// How many Intermezzo widgets are on the Home Screen, Lock Screen or StandBy.
    /// nil when WidgetKit cannot say.
    @MainActor
    public static func installedCount() async -> Int? {
        #if DEBUG
        // Testing: `defaults write it-is.intermezzo WidgetInstalledCountOverride -int 0`
        // pretends no widget is installed (the simulator may report stale widgets).
        if let forced = UserDefaults.standard.object(forKey: "WidgetInstalledCountOverride") as? Int {
            return forced
        }
        #endif
        do {
            let all = try await WidgetCenter.shared.currentConfigurations()
            return all.filter { $0.kind == WidgetState.widgetKind }.count
        } catch {
            return nil
        }
    }
}
