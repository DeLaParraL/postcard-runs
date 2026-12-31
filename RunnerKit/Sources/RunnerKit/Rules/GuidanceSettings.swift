import Foundation

/// Every number the rules use, in one place, so changing one never means searching the code.
/// "Guess" marks a starting point with no direct study behind it.
/// Sources are linked in the rules document listed in the README.
public struct GuidanceSettings: Sendable {
    public init() {}

    // Learning what is usual for this runner
    public var usualWindowDays = 28
    public var minimumDaysForUsual = 14            // guess
    public var minimumRecentHRVDays = 4            // guess

    // Warning signs
    public var restingHeartRateRise = 5.0          // guess
    public var hrvRangeWidth = 0.5                 // standard deviations
    public var shortSleepHours = 6.0
    public var veryShortSleepHours = 4.0           // guess

    // How cautious to be
    public var signsForWalk = 2
    public var signsForRest = 3
    public var signsForRestAfterRun = 2

    // The week
    public var weekLookbackDays = 6
    public var strengthDaysPerWeek = 2
    public var repeatAfterDaysOff = 8
    public var stepBackAfterDaysOff = 15           // guess
    public var stepBackSessions = 3
    public var longestRunIncrease = 1.10
    public var lowSpellDays = 5                    // guess
    public var longestEasyRun = 60.0               // guess

    // Moving from steady to build
    public var steadyDays = 42                     // guess
    public var steadyRunsNeeded = 12               // guess: two a week

    // Fitness score
    public var trendWindowDays = 28
    public var trendMinimumReadings = 4
    public var trendMinimumGain = 2.0              // guess
    public var trendVariationMultiple = 1.5        // guess

    // Numbers on the Today screen appear at this milestone
    public var numbersAppearAtMinutes = 30.0

    public func runsPerWeek(in stage: Stage) -> Int { stage == .build ? 4 : 3 }
}
