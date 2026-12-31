/// What to eat and drink after a run, matched to how long it was.
/// It never mentions calories or weight, and never asks what anyone ate.
/// A dietitian should review the wording before the app is released.
public struct RefuelTip: Equatable, Sendable {
    public var title: String
    public var text: String

    /// Up to an hour, water and an ordinary meal cover it, so these mostly reassure. They rotate to stay fresh.
    static let short = [
        RefuelTip(title: "Water and your next meal", text: "After a run like this, water and a normal meal are enough. You don't need a sports drink."),
        RefuelTip(title: "Pair two things", text: "Have some carbs for energy and some protein for your muscles. Yogurt with fruit or a peanut butter sandwich both work."),
        RefuelTip(title: "Meal a while away?", text: "If you won't eat within about two hours, have a snack now. Your body has repair work to do."),
        RefuelTip(title: "Let thirst guide you", text: "Drink when you're thirsty, and a bit more on hot days. There's no need to force it."),
    ]
    static let longer = RefuelTip(title: "Eat within about two hours", text: "That was over an hour, so have a meal with carbs and protein, such as eggs on toast or rice and beans. Drink as you feel thirsty. On your next run this long, a sports drink can help.")
    static let long = RefuelTip(title: "Refuel soon, then eat well today", text: "That was over two hours. Have a snack with carbs and protein soon, such as chocolate milk and a banana, then a full meal. Sip when you're thirsty, because drinking far more than that can be dangerous. Plan food and drink for during your next long run.")

    static func after(minutes: Double, runsSoFar: Int) -> RefuelTip {
        if minutes > 120 { return long }
        if minutes > 60 { return longer }
        return short[max(0, runsSoFar - 1) % short.count]
    }
}

extension RunnerState {
    /// Today's tip, once the runner has said how the run went.
    public func refuelTip(today: Day) -> RefuelTip? {
        guard let result = log.results.last(where: { $0.day == today }) else { return nil }
        // Trust the Watch for the length. Without it, use the plan, since advising a little more food is the safer mistake.
        let measured = history.workouts(.run, from: today, through: today).map(\.minutes).max()
        return .after(minutes: measured ?? Double(result.run.totalMinutes), runsSoFar: log.results.count)
    }
}
