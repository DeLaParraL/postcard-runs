# How the code works, and how to talk about it

## The one-minute version

"The app turns health data into one suggestion a day for new runners. All the decisions live in a Swift package that doesn't import HealthKit or SwiftUI, so I can test every rule in seconds. The screens use MVVM: a view model turns state into words and numbers, and the SwiftUI view only draws them. HealthKit, WorkoutKit and saving sit behind protocols, so tests use fakes."

## Follow one morning through the code

1. The app opens and `PostcardRunsApp` calls `refresh()` on `AppModel`.
2. `HealthKitReader` runs six Health queries at the same time with `async let` and returns plain daily values.
3. `RunnerState.refresh` asks `GuidanceEngine` for today's guidance and writes down what it suggested.
4. `TodayViewModel` turns that into a title, a reason and one main action. `TodayView` draws it.
5. `SnapshotPublisher` gives a small summary to the widget and the Watch.
6. The runner taps Send to Watch. `AppModel` first asks how they feel, then `WatchPlanSender` hands the run to Apple's Workout app.
7. After the run, Health has a new workout. The app asks how it went, and `RunnerState.finishRun` adds the stamp.

Read the files in that order. Then read `GuidanceTests.swift`, which has the twelve example days from the rules document.

## Questions you may be asked

**Why MVVM?** View models are plain classes, so a test can check "a tired runner sees Rest today" without opening a screen. The cost is an extra file for most screens.

**Why is the engine a struct with one function?** The same input always gives the same answer, with no hidden state or clock. That makes it possible to test 55,296 combinations of runner, recovery and check-in and check that none suggests an unsafe run.

**How does the app know where someone starts?** `StartingPoint` looks at Watch runs from the past year. A 40-minute workout doesn't prove 40 minutes of running, so `RunAnalyzer` checks steps minute by minute and finds the longest stretch without walking. The best stretch in the past six weeks picks the place in the plan. VO2 max is shown but doesn't decide anything, because it is an estimate, while a finished run is a fact. The runner sees the reasons and can start easier or skip ahead. Past firsts earn postcards, so an experienced runner doesn't open an empty app.

**How do you get someone to a marathon safely?** `RacePlan` holds three beginner plans based on university ones, and `RaceCoach` fits them to the runner. A plan starts only when the base is there, so a marathon goal leads through the 10K and half marathon plans first. Every training run is capped at 10 percent over the longest in the past 30 days, and a missed long run is repeated, never doubled. A test lives through 800 days for slow and quick runners and checks each run.

**What happens when someone signs up for a race?** `Race` holds a name, a distance and a date. `GuidanceEngine.easing` takes work away in the last weeks and never adds any, using the easing-off weeks already in `RacePlan`. If the plan ends before the race date, `holdingKilometers` keeps one steady long run a week. If there isn't enough time to train safely, the app says so and doesn't speed the plan up. On the day, illness, pain and a lack of base still come before the race. `PacePlan` gives a range from the runner's own recent runs, because a single target time would push new runners to start too fast.

**Does the plan change with age or sex?** No, and that was a research finding, not a shortcut. Studies show similar overall injury rates for female and male runners but different kinds of injury. So the answer changes which warning signs come first, and everyone sees all of them. The question includes non-binary, and the screen says the tips are about biological sex, not gender identity.

**How do you ask for health data?** One screen says what is read and why, before Apple's own permission sheet. Declining there means the app never opens Apple Health. It still works: the runner reports finished runs and sleep by hand.

**What if Health can't be read at that moment?** The app says so and offers to try again. Treating a failed read as "no runs" would tell an experienced runner they are new.

**How does the game avoid rewarding overtraining?** Resting earns the same stamp as running. `RunnerState.rest` works on any day, asks for no reason and leaves the plan where it was. A lesson adds a gold edge but is never needed. After three chosen rest days in a row the app asks if something is wrong, and it takes nothing away. If the runner then reports an emergency, that replaces the rest message on every screen.

**Why doesn't the app track food?** Most beginners' runs need only water and a normal meal, and counting can harm people with a history of disordered eating. So `FuelGuide` and `RefuelTip` use one input, the length of the run, and the app never asks what anyone ate.

**How does the app handle mental health responsibly?** `supportReason` looks only at running: three tough runs, a long gap or a plateau. It never claims to know how someone feels, and it stays quiet for three weeks after an answer. The support page offers one practical step, an easier week, and always links to real people. Nothing picked there is saved, and the app doesn't diagnose or treat.

**How does shoe tracking work?** `ShoeRack` keeps a list of pairs and, beside it, a list of runs that each point to a pair. Every refresh hands it the runs Health knows, and it adds only ids it hasn't seen, so refreshing twice never counts a run twice. Changing the main pair affects new runs only. A run without a distance is estimated from its time, and a run reported by hand steps aside when the Watch's record arrives.

**When does the app say shoes are worn out?** It doesn't. The usual 500 to 800 km is a rule of thumb, and a 2020 review found no reliable link between shoe wear and injury. So `ShoeWear` only decides when to suggest a look, and the runner decides by checking the sole, the foam and how their legs feel.

**How does the weather feature work, and why doesn't it change the plan?** `WeatherReader` gets an hourly forecast from Apple's WeatherKit, `Conditions` turns temperature and humidity into a heat index, and `HeatAdvisor` compares the hours the run would cover. The result is a note next to a run the rules already chose. Keeping it out of `GuidanceEngine` means a failed forecast can never block guidance, and the rules stay testable without weather. The app asks for approximate location only, because a forecast doesn't need a street.

**How can the app say why a run felt hard?** `hardRunReasons` checks a short list: the weather the Watch saved with the workout, sleep, the days before and resting heart rate. It gives at most three likely reasons, says what data was missing, and puts the medical warning first. It explains nothing while a health warning is active. A correlation isn't a cause, so the wording is "may have".

**What is the hardest bug you designed around?** Health data changes during the day. If the app only looked at the latest guidance, a run could change the advice and cost the runner their stamp. So it saves the morning's suggestion and judges the stamp against that.

**How do you handle missing data?** Every reading is a dictionary keyed by day, so a missing day is simply absent. It never counts as good or bad. Apple also doesn't tell apps when Health access is refused, so the app says "No data" instead of claiming that permission was denied.

**Why your own `Day` type?** The rules are about calendar days. Subtracting raw dates breaks around midnight and when the clocks change, and there is a test for that.

**How does iCloud sync work?** SwiftData can mirror its records to the runner's private CloudKit database. CloudKit can't enforce unique records, so two devices may each save a stamp for the same day. `ProfileStore` removes duplicates when it loads. App Store guideline 5.1.3 bars personal health information from iCloud, so check-ins and run results are saved in a separate local file.

**How does the widget update?** A widget isn't a running app. It gives iOS a timeline of entries. Ours has one for now and one for midnight, so yesterday's plan never shows as today's.

**Why build your own run screen when Apple has one?** Apple's zone page is something you have to read, and I run too fast because I don't look long enough. Ours fills the whole screen with the zone's color. `RunRecorder` runs an `HKWorkoutSession`, which keeps the app alive with the wrist down and records at a high heart rate frequency. Once a second it hands the time and heart rate to `RunCoach`, a struct with no clock or sensor of its own, so a test can run a 30-minute workout in an instant. Apple's Workout app stays one tap away.

**How do you stop the alerts from being annoying or confusing?** There are only two, and they differ in rhythm: one tap pattern for "run or walk now", three in a row for "ease off". Rhythm works on silent, and a sound doesn't. "Ease off" waits for 15 seconds above the limit, comes at most every two minutes, and never plays during a walk or right after a change. Apple pauses heart rate readings while the Watch taps, which is another reason to keep taps rare. The color also needs heart rate to fall two beats below an edge before it changes back, so it doesn't flicker.

**What happens when the runner listens to music?** With Bluetooth headphones connected, watchOS plays only the sound of an alert, not the vibration, for a workout app that isn't in front. So `ChimePlayer` also plays our own chime in the headphones and turns the music down for a moment. It has the same rhythm as the taps: one for run or walk, three for "ease off". The runner keeps their own music app, and there is no voice. The sound is made with sine waves in `Chime`, so a test can check its length and its rhythm.

**How do the guided warm-up and stretches fit in?** Four moves of 30 seconds take the last two minutes of the warm-up walk, so the run never gets longer and muscles are warm first. The stretches come after the runner taps Finish. The session is paused then, not ended, because a Watch app can only tap with the wrist down while a workout session is open, and a pause keeps the stretching out of the run's time.

**Why is the opening animation not the launch screen?** Apple's launch screen is a still picture that iOS shows before any of our code runs, and Apple asks for it to be plain. Ours is one solid color. The runner is the first thing the app itself draws, and it starts from that same color, so there is no flash between them. It lasts 1.7 seconds, plays only when the app starts fresh, and a tap skips it. The app loads behind it and never waits for it, so the animation doesn't add to the loading. If loading makes a frame late, `OpeningClock` moves the picture on by a small step instead of skipping ahead, and three seconds is the most the opening can ever last. With Reduce Motion on, the picture stays still and is shorter. With VoiceOver on, it is skipped.

**How is the runner drawn?** `RunnerPose` works like a puppet. It holds seven key poses of a stride, blends smoothly between them, and gives back the joints. `OpeningScene` draws rounded limbs between those joints in a SwiftUI `Canvas`. The math is in the shared core, so tests check that the stride has no jumps and that both feet leave the ground.

**What would you do next?** Support runners without a Watch, and check the guessed limits against real runners' data.

## Things to be honest about

- The 15 seconds, two minutes and two beats in `RunCoach.swift` are guesses. Tune them on real runs.
- The limits marked "guess" in `GuidanceSettings.swift` have no direct study behind them.
- "Longest run without stopping" trusts the runner's answer that they finished the plan.
- Lessons and rules need a professional review before release.
- Say that you designed the app and made the product decisions, and that you used an AI assistant to write code. Be ready to explain any file you show.
