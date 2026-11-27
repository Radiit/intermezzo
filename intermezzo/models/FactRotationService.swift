import Foundation
import Observation

@Observable
public final class FactRotationService {
    public static let shared = FactRotationService()

    public private(set) var effectiveOffset: Int = 0

    private var dailyOffset: Int = 0
    private var sessionOffset: Int = 0
    private var timer: Timer?

    private init() {
        recalculateDailyOffset()
    }

    public func startRotating() {
        stopRotating()
        recalculateDailyOffset()
        let interval: TimeInterval = 30
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            // Scheduled on the main run loop, so the callback runs on the main actor.
            MainActor.assumeIsolated {
                guard let self else { return }
                let factCount = FactLoader.shared.facts.count
                guard factCount > 0 else { return }
                self.sessionOffset += 1
                self.effectiveOffset = (self.dailyOffset + self.sessionOffset) % factCount
            }
        }
        timer?.tolerance = interval * 0.1
    }

    public func stopRotating() {
        timer?.invalidate()
        timer = nil
    }

    public func resetSession() {
        sessionOffset = 0
        recalculateDailyOffset()
    }

    public func advanceRotation(by steps: Int = 3) {
        let factCount = FactLoader.shared.facts.count
        guard factCount > 0 else { return }
        sessionOffset += steps
        effectiveOffset = (dailyOffset + sessionOffset) % factCount
    }

    private func recalculateDailyOffset() {
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let factCount = FactLoader.shared.facts.count
        dailyOffset = factCount > 0 ? (dayOfYear - 1) % factCount : 0
        effectiveOffset = (dailyOffset + sessionOffset) % max(FactLoader.shared.facts.count, 1)
    }
}
