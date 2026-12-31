import Foundation

public struct Lesson: Identifiable, Hashable, Sendable {
    public enum Moment: Hashable, Sendable { case afterRun, rest, walk, strength, numbers, welcomeBack }
    public enum Figure: Hashable, Sendable { case walkBreaks, recovery }

    public struct Question: Hashable, Sendable {
        public var prompt: String
        public var answers: [String]
        public var correct: Int
        public var ifWrong: String
        public var ifRight: String
    }

    public var id: String
    public var title: String
    public var summary: String
    public var paragraphs: [String]
    public var question: Question
    public var moments: Set<Moment>
    public var figure: Figure?
    public var art: String
}

/// Drafts written for a general audience. A running coach or sports clinician
/// should review every lesson before the app is released.
public enum LessonLibrary {
    public static let all: [Lesson] = [
        Lesson(id: "walk-breaks", title: "Why walking breaks help", summary: "How short walks let you go longer",
               paragraphs: ["Running asks a lot of your heart, lungs and legs at once. A short walk lets your breathing settle before you go again.",
                            "That means you can stay out longer than if you ran until you had to stop.",
                            "As you get fitter, the runs grow and the walks shrink. The breaks are part of the plan, not a failure."],
               question: .init(prompt: "What do walking breaks let you do?", answers: ["Stay out longer", "Skip the next run"], correct: 0,
                               ifWrong: "Not quite. The breaks let you settle, so you can keep going. Try the other one.",
                               ifRight: "That's it. More time on your feet is what builds the base."),
               moments: [.afterRun, .walk], figure: .walkBreaks, art: "card-city"),
        Lesson(id: "rest-day", title: "What happens on a rest day", summary: "Where the strength really comes from",
               paragraphs: ["A run puts more stress on your muscles than they are used to. That is the signal to adapt.",
                            "The adapting happens afterward. While you rest, eat and sleep, your body repairs itself and comes back a little stronger.",
                            "Skip the rest, and the next run starts before that work is finished."],
               question: .init(prompt: "When does your body get stronger from a run?", answers: ["While I am running", "While I recover afterward"], correct: 1,
                               ifWrong: "Not quite. The run is the trigger, and the change happens afterward. Try the other one.",
                               ifRight: "That's it. The run is the trigger, and your body adapts while you recover."),
               moments: [.rest, .walk], figure: .recovery, art: "card-beach"),
        Lesson(id: "easy-pace", title: "How slow is easy?", summary: "The talk test, and why slow works",
               paragraphs: ["An easy run is one where you can talk in full sentences but couldn't sing.",
                            "Most new runners start too fast. Slowing down isn't giving up. It lets you run for longer, and time is what builds your base.",
                            "If you can't talk, slow down or walk until you can."],
               question: .init(prompt: "How should an easy run feel?", answers: ["I can talk in sentences", "I can only manage a word or two"], correct: 0,
                               ifWrong: "That's a hard run. On an easy one you can hold a conversation. Try the other one.",
                               ifRight: "That's it. If you can chat, the pace is right."),
               moments: [.afterRun, .walk], art: "card-morning"),
        Lesson(id: "sleep", title: "Why sleep changes your plan", summary: "What a short night does to a run",
               paragraphs: ["Sleep is when a lot of your body's repair work happens.",
                            "After a short night, the same run usually feels harder, even if your legs are fine.",
                            "One bad night doesn't undo your progress. The app just asks a little less of you the next day."],
               question: .init(prompt: "What does one short night do?", answers: ["Erases my progress", "Makes a run feel harder"], correct: 1,
                               ifWrong: "One night can't erase it. It mostly makes the same run feel harder. Try the other one.",
                               ifRight: "That's it. An easier day and an early night are enough."),
               moments: [.rest, .numbers], art: "card-beach-night"),
        Lesson(id: "resting-heart-rate", title: "What your resting heart rate says", summary: "Your number, compared with your usual",
               paragraphs: ["Your resting heart rate is how often your heart beats when you are doing nothing.",
                            "What matters is your own usual number, not anyone else's. A day well above it can mean you are tired, stressed, short on fluids or coming down with something.",
                            "Over months of running, many people see it drift down, because a fitter heart moves more blood with each beat."],
               question: .init(prompt: "What should you compare it with?", answers: ["A friend's number", "My own usual"], correct: 1,
                               ifWrong: "People differ a lot, so a friend's number can't tell you much. Try the other one.",
                               ifRight: "That's it. Your own usual is the only fair comparison."),
               moments: [.rest, .numbers], art: "card-city-teal"),
        Lesson(id: "fitness-score", title: "What the fitness score means", summary: "VO2 max in plain words",
               paragraphs: ["Your fitness score is an estimate of VO2 max: how much oxygen your body can use when it works its hardest.",
                            "Your Watch estimates it from outdoor walks and runs. It wobbles from one run to the next, so one reading means little.",
                            "Real change usually takes a couple of months to show. Until then, how long you can run is the better sign."],
               question: .init(prompt: "Your score drops by one after a run. What does it mean?", answers: ["Probably just wobble", "I am getting less fit"], correct: 0,
                               ifWrong: "One reading can't tell you that. Small jumps up and down are normal. Try the other one.",
                               ifRight: "That's it. Look at the direction over months, not days."),
               moments: [.afterRun, .numbers], art: "card-pier"),
        Lesson(id: "strength", title: "Why runners need strength", summary: "Two short sessions a week",
               paragraphs: ["Each running step lands with more than your body weight. Your calves, thighs, hips and trunk share that load.",
                            "Stronger muscles handle it more comfortably. Squats, calf raises, bridges and planks are a good start, and none need equipment.",
                            "Fifteen minutes, twice a week, is plenty for now."],
               question: .init(prompt: "How much strength work is enough to start?", answers: ["15 minutes, twice a week", "An hour every day"], correct: 0,
                               ifWrong: "That would leave little room to recover. Try the other one.",
                               ifRight: "That's it. Short and regular beats long and rare."),
               moments: [.strength, .walk], art: "card-beach-gold"),
        Lesson(id: "ten-percent", title: "Why the app holds you back", summary: "Small steps and sore legs",
               paragraphs: ["Your heart and lungs often improve sooner than your tendons and bones do. You can feel ready before your legs are.",
                            "Big jumps in the length of one run are linked with more injuries.",
                            "So once you can run 30 minutes, the app never adds more than 10 percent to your longest recent run."],
               question: .init(prompt: "What often adapts more slowly?", answers: ["My lungs", "My tendons and bones"], correct: 1,
                               ifWrong: "Your breathing usually improves first. Your legs need more time. Try the other one.",
                               ifRight: "That's it. Patience protects your legs."),
               moments: [.afterRun, .rest, .walk], art: "card-pier-dawn"),
        Lesson(id: "soreness", title: "Sore or hurt?", summary: "How to tell the difference",
               paragraphs: ["A dull ache in both legs a day or two after a run is common when you start. It should fade within a few days.",
                            "Sharp pain, pain in one spot, swelling, or anything that changes how you walk is different. Stop running and rest it.",
                            "If it doesn't settle, see a doctor or physical therapist. Asking early often means less time off."],
               question: .init(prompt: "Which one means stop and rest it?", answers: ["A dull ache in both legs", "Pain that changes how I walk"], correct: 1,
                               ifWrong: "That's common and usually fades in a few days. Try the other one.",
                               ifRight: "That's it. Pain that changes how you move always comes before the plan."),
               moments: [.rest, .walk], art: "card-pier-night"),
        Lesson(id: "refuel", title: "What to eat after a run", summary: "Simple food, matched to the run",
               paragraphs: ["Running uses up stored energy, which mostly comes from carbs. Protein helps your muscles repair. A meal with both, within about two hours, covers most runs.",
                            "For a run of an hour or less, water and ordinary food are enough. On longer runs, a sports drink or a snack along the way can help.",
                            "Let thirst guide how much you drink. On very long runs, drinking far too much is dangerous too.",
                            "If you have a condition that affects what you eat or drink, such as diabetes, follow your doctor's advice first."],
               question: .init(prompt: "What do you need after an easy 30 minute run?", answers: ["A sports drink and an energy bar", "Water and my next meal"], correct: 1,
                               ifWrong: "Those are made for longer efforts. Try the other one.",
                               ifRight: "That's it. Everyday food does the job."),
               moments: [.afterRun, .rest], art: "card-beach-gold"),
        Lesson(id: "eating-enough", title: "Eating enough to run", summary: "Food is part of the training",
               paragraphs: ["Running more means your body needs more food, on rest days too. Skipping meals makes it harder to recover.",
                            "Signs of eating too little include always feeling tired or cold, getting hurt or sick often, slower recovery, and missed periods. It can happen to any runner, often by accident.",
                            "If you notice these, talk to a doctor or dietitian. If thinking about food or exercise feels stressful, tell someone you trust. You don't have to sort it out alone."],
               question: .init(prompt: "Do you need to eat well on rest days?", answers: ["Yes, that's when my body repairs", "No, I didn't run"], correct: 0,
                               ifWrong: "Your body is still repairing itself on a rest day, and that takes food. Try the other one.",
                               ifRight: "That's it. Rest days need fuel too."),
               moments: [.rest, .afterRun, .strength], art: "card-morning"),
        Lesson(id: "slow-progress", title: "When progress feels slow", summary: "Why the numbers stand still sometimes",
               paragraphs: ["Fitness doesn't rise in a straight line. Sleep, heat, stress and hard weeks can all hide it for a while.",
                            "Comparing yourself with other runners rarely helps. They have different bodies, histories and lives.",
                            "Look at what you've done, not only at what's left. If running keeps making you feel worse, ease off and talk to someone you trust."],
               question: .init(prompt: "What can hide your progress for a while?", answers: ["Heat, stress or poor sleep", "Nothing, so I must be failing"], correct: 0,
                               ifWrong: "You're not failing. Plenty of everyday things can hide progress. Try the other one.",
                               ifRight: "That's it. A flat week isn't a lost week."),
               moments: [.afterRun, .rest, .numbers], art: "card-pier"),
        Lesson(id: "coming-back", title: "Coming back after a break", summary: "You keep more than you think",
               paragraphs: ["Everyone misses a week or two. Some fitness fades, but you don't go back to the beginning.",
                            "The first run back can feel harder than you expect. That passes.",
                            "Starting a little easier than where you stopped lets your legs catch up."],
               question: .init(prompt: "What is the best first run back?", answers: ["A little easier than before", "A long one to catch up"], correct: 0,
                               ifWrong: "Catching up all at once is where people get hurt. Try the other one.",
                               ifRight: "That's it. One easy run and you're back in it."),
               moments: [.welcomeBack], art: "card-morning-violet"),
    ]

    public static func lesson(id: String) -> Lesson? { all.first { $0.id == id } }

    /// An unread lesson for this moment, then any unread one, then the one read longest ago.
    public static func pick(for moment: Lesson.Moment, read: [String]) -> Lesson {
        let unread = all.filter { !read.contains($0.id) }
        return unread.first { $0.moments.contains(moment) }
            ?? unread.first { !$0.moments.contains(.welcomeBack) }
            ?? read.lazy.compactMap(lesson(id:)).first
            ?? all[0]
    }
}
