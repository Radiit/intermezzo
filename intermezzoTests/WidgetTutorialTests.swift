import Foundation
import Testing
@testable import intermezzo

@Suite("Widget tutorial")
struct WidgetTutorialTests {
    @Test func cardShowsWhenNoWidgetIsInstalledAndNotDismissed() {
        #expect(WidgetTutorial.shouldShowCard(installedWidgets: 0, dismissed: false))
    }

    @Test func cardHidesOnceAWidgetIsInstalled() {
        #expect(!WidgetTutorial.shouldShowCard(installedWidgets: 1, dismissed: false))
        #expect(!WidgetTutorial.shouldShowCard(installedWidgets: 3, dismissed: false))
    }

    @Test func cardStaysHiddenAfterTheCardIsDismissed() {
        #expect(!WidgetTutorial.shouldShowCard(installedWidgets: 0, dismissed: true))
    }

    @Test func cardDoesNotNagWhenWidgetKitCannotAnswer() {
        #expect(!WidgetTutorial.shouldShowCard(installedWidgets: nil, dismissed: false))
    }

    @Test func stepsAreNumberedFromOneWithoutGaps() {
        for steps in [WidgetTutorial.homeScreenSteps, WidgetTutorial.lockScreenSteps, WidgetTutorial.widgetTips] {
            #expect(steps.map(\.id) == Array(1...steps.count))
        }
    }

    @Test func everyStepHasCopyAndAnIcon() {
        let all = WidgetTutorial.homeScreenSteps + WidgetTutorial.lockScreenSteps + WidgetTutorial.widgetTips
        for step in all {
            #expect(!step.title.isEmpty)
            #expect(!step.detail.isEmpty)
            #expect(!step.symbol.isEmpty)
        }
    }

    @Test func theHomeScreenGuideNamesTheAppToSearchFor() {
        #expect(WidgetTutorial.homeScreenSteps.contains { $0.title.contains("Intermezzo") })
        #expect(WidgetTutorial.lockScreenSteps.contains { $0.detail.contains("Intermezzo") })
    }

    @Test func theCardPromisesFourStepsAndTheGuideHasFour() {
        // The Today card says "Takes four steps".
        #expect(WidgetTutorial.homeScreenSteps.count == 4)
    }
}

@Suite("Widget tutorial first run")
struct WidgetTutorialFirstRunTests {
    @Test func opensOnTheFirstLaunchWithoutAWidget() {
        #expect(WidgetTutorial.shouldAutoPresent(installedWidgets: 0, dismissed: false, alreadyShown: false))
    }

    @Test func neverOpensTwice() {
        #expect(!WidgetTutorial.shouldAutoPresent(installedWidgets: 0, dismissed: false, alreadyShown: true))
    }

    @Test func staysClosedWhenTheWidgetIsAlreadyInstalled() {
        #expect(!WidgetTutorial.shouldAutoPresent(installedWidgets: 1, dismissed: false, alreadyShown: false))
    }

    @Test func respectsAnEarlierDismissal() {
        #expect(!WidgetTutorial.shouldAutoPresent(installedWidgets: 0, dismissed: true, alreadyShown: false))
    }

    @Test func waitsWhileWidgetKitHasNotAnswered() {
        #expect(!WidgetTutorial.shouldAutoPresent(installedWidgets: nil, dismissed: false, alreadyShown: false))
    }
}

@Suite("Widget tutorial disappears once the widget is used")
struct WidgetTutorialUsedTests {
    @Test func anInstalledWidgetCountsAsUsed() {
        #expect(WidgetTutorial.hasUsedWidget(installedWidgets: 1))
        #expect(WidgetTutorial.hasUsedWidget(installedWidgets: 4))
    }

    @Test func noWidgetOrAnUnknownAnswerDoesNot() {
        #expect(!WidgetTutorial.hasUsedWidget(installedWidgets: 0))
        #expect(!WidgetTutorial.hasUsedWidget(installedWidgets: nil))
    }

    @Test func markingUsedHidesTheCardAndTheFirstRunGuideForever() throws {
        let defaults = try #require(UserDefaults(suiteName: "WidgetTutorialTests.\(UUID().uuidString)"))
        #expect(!defaults.bool(forKey: WidgetTutorial.dismissedKey))
        WidgetTutorial.markUsed(in: defaults)
        let dismissed = defaults.bool(forKey: WidgetTutorial.dismissedKey)
        #expect(dismissed)
        // Even if the widget is removed later (count 0) or WidgetKit is unreachable (nil):
        #expect(!WidgetTutorial.shouldShowCard(installedWidgets: 0, dismissed: dismissed))
        #expect(!WidgetTutorial.shouldShowCard(installedWidgets: nil, dismissed: dismissed))
        #expect(!WidgetTutorial.shouldAutoPresent(installedWidgets: 0, dismissed: dismissed, alreadyShown: false))
    }
}
