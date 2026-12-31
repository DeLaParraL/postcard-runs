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

    // Race plans. Distances for each week are in RacePlan.swift.
    public var regularRunsNeeded = 8               // guess: two a week for four weeks
    public var marathonBaseKilometers = 100.0      // guess: about 25 a week for four weeks
    public var defaultPace = 8.0                   // guess: minutes per km, walking included
    public var longestTrainingMinutes = 210.0      // guess
    public var daysAfterRace = 7                   // guess
    public var daysAfterMarathon = 10              // one to two weeks without running

    // Race day. The last weeks before a race come from the race plans themselves.
    public var readyForFiveK = 3.5                 // guess: km in one run, walking included
    public var weeksToFirstFiveK = 3               // guess
    public var weeksToBuildBase = 4                // guess
    public var easyDaysBeforeFiveK = 4             // guess
    public var easyRunBeforeFiveK = 3.0            // guess: km
    public var noStrengthBeforeRace = 3            // guess: days
    public var runsForPacePlan = 3                 // guess
    public var raceStartSlower = 0.05              // guess
    public var raceFinishFaster = 0.03             // guess
    public var marathonSlowdown = 0.15             // guess
    public var daysToReportRace = 7                // guess
    public var daysToReportRun = 3                 // guess: run days are two or three days apart

    // The VO2 max plan. Its weeks are in VO2MaxPlan.swift.
    public var daysBetweenHardRuns = 7             // one a week, because newer runners are injured more often
    public var planEasyMinutes = 30.0
    public var restartAfterDaysOff = 29            // guess
    public var easyDaysAfterBreak = 14             // guess

    // Age. No study gives a clear cutoff, so age only changes what is offered.
    public var suggestMoreRecoveryAge = 50         // guess
    public var balanceWorkAge = 65                 // World Health Organization
    public var strengthDaysFrom65 = 3

    // Moving from steady to build
    public var steadyDays = 42                     // guess
    public var steadyRunsNeeded = 12               // guess: two a week

    // Noticing when progress may feel slow. All guesses, chosen to keep the message rare.
    public var toughRunsInARow = 3
    public var gapDays = 10
    public var gapDaysAfterRace = 21
    public var plateauDays = 28
    public var plateauRuns = 6
    public var supportQuietDays = 21
    public var easierWeekMinutes = 25.0

    // Running shoes. Shops and clinics say 300 to 500 miles, which is a rule of thumb and not a research finding.
    public var shoeFirstCheck = 500.0              // km
    public var shoeUsualEnd = 800.0                // km
    public var shoeCheckEvery = 100.0              // guess

    // Heat, as the heat index in Fahrenheit. The National Weather Service says fatigue is possible from 80 and
    // heat stroke is possible from 90, both in the shade. Using them as limits for a runner in the sun is a guess.
    public var warmFeelsLike = 75.0                // guess
    public var hotFeelsLike = 80.0
    public var tooHotFeelsLike = 90.0
    public var runHours = 5...20                   // guess: hours of the day worth suggesting
    public var forecastMinutes = 30.0              // how long a forecast is used before asking again

    // Why a run felt hard. All guesses.
    public var activeDayMinutes = 45.0
    public var activeDayIncrease = 1.75
    public var bigWeekIncrease = 1.3

    // Fitness score
    public var trendWindowDays = 28
    public var trendMinimumReadings = 4
    public var trendMinimumGain = 2.0              // guess
    public var trendVariationMultiple = 1.5        // guess

    // Changing today's run, and stepping up
    public var easyRunsForStepUp = 3               // guess
    public var shortestHalf = 10.0                 // most studies of split sessions used 10 minutes or more

    // Numbers on the Today screen and new kinds of runs appear at this milestone
    public var numbersAppearAtMinutes = 30.0

    public func runsPerWeek(in stage: Stage) -> Int { stage == .build ? 4 : 3 }
}
