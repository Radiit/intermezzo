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
