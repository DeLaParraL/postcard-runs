import Foundation

public struct Lesson: Identifiable, Hashable, Sendable {
    public enum Moment: Hashable, Sendable { case afterRun, rest, walk, strength, numbers, welcomeBack }
    public enum Figure: Hashable, Sendable { case walkBreaks, recovery, biggerEngine, easyAndHard, zones }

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
    /// Shown under the lesson as links, for topics where the runner may want to check the research.
    public var sources: [Source] = []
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
        Lesson(id: "heart-zones", title: "What are heart rate zones?", summary: "Your own ranges, and how each one feels",
               paragraphs: ["Your heart beats faster as you work harder. Zones split that climb into five steps, from very easy to all out.",
                            "The numbers differ for everyone. Two people the same age can have very different resting heart rates, so 150 can be easy for one and hard for the other.",
                            "Zone 2 is easy: you can talk in sentences. Most of your running belongs there or in zone 1, because it's gentle enough to do again soon. Zone 3 is steady: only short sentences. It's fine now and then, but tiring if every run ends up there.",
                            "Zone 4 is for hard repeats, when you can only say a few words. Zone 5 is all out, and your plan never asks for it.",
                            "The ranges are an estimate, so how you feel always comes first. New runners often go above zone 2 at a slow jog. If you can still chat, that's fine. If not, take a short walk."],
               question: .init(prompt: "Your Watch says zone 3 on an easy run, but you're chatting comfortably. What do you do?", answers: ["Keep going, it feels easy", "Stop, I've failed the run"], correct: 0,
                               ifWrong: "You haven't failed anything. The zone is an estimate, and chatting means it's easy. Try the other one.",
                               ifRight: "That's it. The feeling wins, and the number is only a guide."),
               moments: [.afterRun, .numbers], figure: .zones, art: "card-morning"),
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
        Lesson(id: "vo2-max", title: "Meet your engine", summary: "What VO2 max is and why it matters",
               paragraphs: ["VO2 max is the most oxygen your body can use when it works its hardest. Think of it as the size of your engine.",
                            "Each breath brings in oxygen, your heart pumps it around, and your muscles use it. In healthy people, the heart's pumping is usually what sets the limit.",
                            "With a bigger engine, the same pace uses a smaller share of it. That is why a run that once felt hard starts to feel easy.",
                            "Fitness also goes along with a healthier heart. That is a pattern across many people, so it can't promise a result for any one person."],
               question: .init(prompt: "Your VO2 max goes up. How does your usual pace feel?", answers: ["Easier", "Harder"], correct: 0,
                               ifWrong: "A bigger engine works less hard at the same speed. Try the other one.",
                               ifRight: "That's it. The same run takes a smaller share of what you have."),
               moments: [.afterRun, .numbers], figure: .biggerEngine, art: "card-pier"),
        Lesson(id: "build-vo2-max", title: "How to grow your engine", summary: "Mostly easy, a little hard",
               paragraphs: ["Easy running does most of the work. Across 28 studies, steady training raised VO2 max by about 5 points compared with no training.",
                            "Hard repeats add a little more. You run strongly for a few minutes, walk to recover, and go again. The best-known session is four repeats of four minutes.",
                            "Strong means a 7 or 8 out of 10. You can say a few words, but not a sentence, and you finish feeling you could do one more.",
                            "One hard day a week is plenty at first, and only once you have a base of easy running. Give it 8 to 12 weeks before you expect a change. Some people respond sooner than others."],
               question: .init(prompt: "What should most of your running feel like?", answers: ["Easy enough to talk", "As hard as I can go"], correct: 0,
                               ifWrong: "Going hard every time leaves no room to recover. Try the other one.",
                               ifRight: "That's it. Easy miles build the engine, and one hard day gives it a push."),
               moments: [.afterRun, .rest], figure: .easyAndHard, art: "card-beach-gold"),
        Lesson(id: "fitness-score", title: "Reading your VO2 max", summary: "Why the number wobbles",
               paragraphs: ["The number in this app is an estimate. Your true VO2 max can only be measured in a lab, with a mask and a hard test.",
                            "Your Watch estimates it from outdoor walks and runs. It is typically off by about 5 points either way, so one reading means little and comparing with a friend means even less.",
                            "Real change usually takes a couple of months to show. Until then, how long you can run is the better sign."],
               question: .init(prompt: "Your VO2 max drops by one after a run. What does it mean?", answers: ["Probably just wobble", "I am getting less fit"], correct: 0,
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
        Lesson(id: "shoes", title: "When are running shoes worn out?", summary: "What to look for, and why distance is a guess",
               paragraphs: ["The foam in a running shoe gets squashed on every step. Over many runs it springs back less, and the rubber underneath wears smooth.",
                            "Many shops and clinics say a pair lasts 500 to 800 km. That is a rule of thumb. Your weight, your stride and the ground all change it, and researchers haven't found a distance where shoes start to cause injuries.",
                            "So look and feel. Check for smooth patches underneath, foam that feels hard when you press it, and shoes that feel flat even on a short run. New aches after your usual runs are worth noticing too.",
                            "Some runners swap between two pairs. One study linked that with fewer injuries, but it can't prove the shoes were the reason. One pair that feels good is enough to start."],
               question: .init(prompt: "Your shoes pass 500 km but look and feel fine. What do you do?", answers: ["Throw them away today", "Keep running and check again later"], correct: 1,
                               ifWrong: "Distance alone can't tell you they're worn out. Try the other one.",
                               ifRight: "That's it. The distance says when to look, and your eyes and feet decide."),
               moments: [.afterRun, .strength], art: "card-boulevard"),
        Lesson(id: "breath-work", title: "Does breath work help?", summary: "What the studies found about VO2 max",
               paragraphs: ["Breathing drills are popular, and some people say they raise VO2 max. So far, studies don't clearly show that. In healthy people, the heart's pumping usually sets the limit, not the lungs.",
                            "Some runners train with a small device that makes it harder to breathe in. When one review combined five studies, VO2 max didn't clearly rise. Other reviews did find better time trials, so it may help performance in another way.",
                            "In one study, 16 runners followed the same running plan for four weeks, and half added breathing drills. VO2 max rose about 3 percent overall, with no clear difference between the groups. The study was small, so a small benefit is still possible.",
                            "Comparison groups matter. In another study, VO2 max rose in 48 runners, but all of them did breathing training. Without a group that skipped it, nobody can say what caused the rise.",
                            "Holding your breath as training didn't clearly raise VO2 max either. It can make you pass out, so never practice it in water. This app doesn't use it."],
               question: .init(prompt: "What has the better evidence for raising VO2 max?", answers: ["Breathing drills", "Regular running"], correct: 1,
                               ifWrong: "Studies haven't clearly shown that yet. Try the other one.",
                               ifRight: "That's it. Breathing drills are optional, and running does the work."),
               moments: [.numbers, .rest], art: "card-balloons", sources: Source.breathWork),
        Lesson(id: "cool-down", title: "Why walk after a run?", summary: "What a cool-down does, and what it doesn't",
               paragraphs: ["While you run, the blood vessels in your legs open wide, and your moving muscles help push blood back up to your heart. If you stop suddenly, blood can collect in your legs and leave you dizzy.",
                            "Walking keeps those muscles working while your heart rate and breathing settle. Start with a brisk walk, then slow down bit by bit.",
                            "Hospitals suggest about 5 to 10 minutes, and more after hard exercise. So your plan gives short easy runs 5 minutes, and longer or faster ones more. The exact steps are our best guess.",
                            "You may hear that a cool-down prevents soreness or injury. A review of the research found that it mostly doesn't. It's there for a gentle finish.",
                            "If you still feel faint after slowing down, sit or lie down and get help. Fainting or chest pain is an emergency."],
               question: .init(prompt: "What is the walk after a run for?", answers: ["Letting my heart rate come down gradually", "Making sure I'm not sore tomorrow"], correct: 0,
                               ifWrong: "Many people think so, but studies mostly don't find that. Try the other one.",
                               ifRight: "That's it. A few easy minutes let your body settle."),
               moments: [.afterRun], art: "card-boulevard", sources: Source.coolDown),
        Lesson(id: "heat", title: "Why heat makes running hard", summary: "And why slowing down is the smart move",
               paragraphs: ["When you run, your muscles make heat. Your body gets rid of it by sweating and by sending more blood to your skin.",
                            "On a hot day your heart has two jobs: feeding your muscles and cooling you down. So it beats faster at the same pace. Humid air makes it harder still, because sweat can't dry.",
                            "Your body gets better at this over one to two weeks of gentle runs in warm weather. Until then, slow down, walk often, or pick a cooler hour.",
                            "Feeling dizzy, sick or crampy means stop and cool down. Confusion or fainting is an emergency."],
               question: .init(prompt: "It's hot and your heart rate is higher than usual at your easy pace. What do you do?", answers: ["Slow down or walk", "Push through it"], correct: 0,
                               ifWrong: "Your heart is already working to cool you. Pushing adds more heat. Try the other one.",
                               ifRight: "That's it. The effort is what counts, and in the heat the same effort is a slower pace."),
               moments: [.afterRun], art: "card-beach"),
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
