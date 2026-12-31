/// What to eat and drink before and during a run, by its length. RefuelTip covers afterward.
/// A dietitian should review the wording before the app is released.
public struct FuelGuide: Equatable, Sendable {
    /// The one line on Today.
    public var line: String
    public var before: [String]
    public var during: [String]
    public var after: String

    public init(minutes: Double, isRace: Bool = false) {
        if minutes <= 60 {
            line = "Water and your usual meals are enough today."
            before = ["You don't need special food for a run this short. If you're hungry, have a small snack, such as a banana.",
                      "After a big meal, wait three to four hours before you run."]
            during = ["You don't need to eat on the way. Bring water if it's hot or you like to sip."]
        } else {
            let isLong = minutes > 120
            line = isLong ? "Eat a carb-rich meal first, and bring food and drink." : "Eat beforehand, and bring a drink with carbs."
            before = ["Have a meal with plenty of carbs, such as oatmeal or toast, three to four hours before. If you have less time, have a snack one to three hours before.",
                      "Drink some water in the hours before you start."]
            during = [isLong ? "Aim for about 30 to 60 grams of carbs an hour. The packet of a sports drink, gel or bar tells you how much it has."
                             : "Aim for about 30 grams of carbs an hour. The packet of a sports drink, gel or bar tells you how much it has.",
                      "Start early, in small amounts, and begin with less if your stomach isn't used to it.",
                      "Sip when you're thirsty. Drinking far more than that can be dangerous on long runs."]
            if isRace { before.insert("Eat only what you've already tried on training runs. Race day isn't the day for something new.", at: 0) }
            else { during.append("Use long runs to find out which foods sit well with you.") }
        }
        after = minutes > 60 ? "Have a meal with carbs and protein within about two hours." : "Your next normal meal is enough."
    }
}

extension RunnerState {
    /// The length of the next run, when it is over an hour and worth preparing for today.
    func longRunAhead(today: Day) -> Int? {
        guard !isEasierWeek(today: today.adding(1)) else { return nil }
        let run = engine.planner.next(profile, log: log, history: history, today: today.adding(1))
        return run.totalMinutes > 60 ? run.totalMinutes : nil
    }
}
