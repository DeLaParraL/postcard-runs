import Charts
import RunnerKit
import SwiftUI

struct TodayView: View {
    let app: AppModel
    @State private var model: TodayViewModel
    @State private var vo2Max: VO2MaxViewModel
    @State private var shoes: ShoesViewModel
    @State private var race: RaceViewModel
    @State private var showsWhy = false
    @State private var showsSettings = false
    @State private var dimming = 0.0
    @State private var time = TodayView.currentTime
    @Environment(\.scenePhase) private var scenePhase
    /// The launch argument "-time day" picks the time of day, for screenshots.
    private static var currentTime: TimeOfDay { TimeOfDay(rawValue: UserDefaults.standard.string(forKey: "time") ?? "") ?? TimeOfDay(.now) }
    /// The launch argument "-page plan" opens the plan, for screenshots.
    @State private var showsPlan = UserDefaults.standard.string(forKey: "page") == "plan"
    /// The launch argument "-page vo2" opens the VO2 max page, for screenshots.
    @State private var showsVO2Max = UserDefaults.standard.string(forKey: "page") == "vo2"
    @State private var showsFuel = UserDefaults.standard.string(forKey: "page") == "fuel"
    @State private var showsFeel = UserDefaults.standard.string(forKey: "page") == "feel"

    init(app: AppModel) {
        self.app = app
        _model = State(initialValue: TodayViewModel(app: app))
        _vo2Max = State(initialValue: VO2MaxViewModel(app: app))
        _shoes = State(initialValue: ShoesViewModel(app: app))
        _race = State(initialValue: RaceViewModel(app: app))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Color.clear.containerRelativeFrame(.vertical) { height, _ in height * 0.34 }
                if model.isLoading {
                    ProgressView("Getting today ready").frame(maxWidth: .infinity)
                } else {
                    guidance
                    questions
                    TapRow(symbol: "lungs.fill", tint: Theme.teal, text: vo2Max.todayLine, link: "See how to build it") { showsVO2Max = true }
                    if let reminder = shoes.reminder {
                        TapRow(symbol: "shoe.2.fill", text: reminder.text, link: "Give them a quick look") { app.sheet = .shoes }
                    }
                    if model.showsNumbers { numbers }
                    stamps
                    if !race.isClose { raceRow }
                    goal
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        #if DEBUG
        // The launch argument "-scroll bottom" shows the end of the page, for screenshots.
        .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : UserDefaults.standard.string(forKey: "scroll") == "middle" ? .center : .top)
        #endif
        .background { SceneBackground(name: time.scene, dimming: dimming).animation(.easeInOut(duration: 1), value: time) }
        // Darkens the scene as text scrolls up over it.
        .onScrollGeometryChange(for: Double.self) { min(max(($0.contentOffset.y + $0.contentInsets.top) / 260, 0), 0.9) } action: { dimming = $1 }
        .overlay(alignment: .topTrailing) {
            Button("Settings", systemImage: "gearshape.fill") { showsSettings = true }
                .labelStyle(.iconOnly).font(.title3).foregroundStyle(.white)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .frame(width: 44, height: 44).background(.ultraThinMaterial, in: .circle)
                .padding(.trailing, 16)
        }
        .refreshable { await app.refresh() }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in time = Self.currentTime }
        .onChange(of: scenePhase) { if scenePhase == .active { time = Self.currentTime } }
        .sheet(isPresented: $showsWhy) { WhyView(model: model).presentationBackground { Theme.background } }
        .sheet(isPresented: $showsPlan) { PlanView(app: app).presentationBackground { Theme.background } }
        .sheet(isPresented: $showsVO2Max) { VO2MaxView(app: app).presentationBackground { Theme.background } }
        .sheet(isPresented: $showsFeel) { Group { if !model.isLoading { HeartZonesView(app: app, run: model.run) } }.presentationBackground { Theme.background } }
        .sheet(isPresented: $showsFuel) { if let fuel = model.fuel { FuelView(guide: fuel).presentationBackground { Theme.background } } }
        .sheet(isPresented: $showsSettings) { SettingsView(app: app).presentationBackground { Theme.background } }
    }

    @ViewBuilder private var guidance: some View {
        if let greeting = model.greeting(time) {
            Text(greeting).font(.headline(34, relativeTo: .title)).foregroundStyle(.white)
                .shadow(color: Theme.night.opacity(0.9), radius: 8, y: 1)
                .accessibilityAddTraits(.isHeader)
        }
        Text(HeatViewModel(app: app, now: HeatNote.now).kicker ?? model.kicker)
            .font(.headline(21, relativeTo: .title3)).foregroundStyle(Theme.gold)
            .padding(.horizontal, 13).padding(.vertical, 4)
            .background(Theme.night.opacity(0.78), in: .capsule)
        Headline(model.title, size: 60)
        TapRow(text: model.reason, link: "See why") { showsWhy = true }
        if race.isClose { raceRow }
        if let note = model.doctorNote { Panel { Text(note) } }
        HeatNote(app: app)
        if !model.plan.isEmpty { PlanStrip(segments: model.plan, steps: model.planSteps) }
        if let row = model.changeRow {
            TapRow(symbol: "slider.horizontal.3", tint: Theme.softPink, text: row.text, link: row.link) { app.sheet = .changeRun }
        }
        if let step = model.stepUp {
            Panel(spacing: 12) {
                Label("Ready for a bit more?", systemImage: "arrow.up.right").font(.subheadline.bold()).foregroundStyle(Theme.gold)
                Text(step.text)
                Text("It's your choice, and staying where you are is good training too.").font(.subheadline).foregroundStyle(Theme.textSoft)
                PillPair {
                    Button("Yes, step up") { app.answerStepUp(true) }
                    Button("Stay where I am") { app.answerStepUp(false) }
                }
            }
        }
        if let run = model.run, let line = HeartZonesViewModel(app: app, run: run).todayLine {
            TapRow(symbol: "heart.fill", tint: Theme.pink, text: line, link: "How it should feel") { showsFeel = true }
        }
        if model.run != nil, !model.isBetweenHalves {
            TapRow(symbol: model.hasStretched ? "checkmark.circle.fill" : "figure.flexibility", tint: Theme.teal, text: model.hasStretched ? "You've stretched for today's run" : "Stretch before you run",
                   link: model.hasStretched ? "See the moves again" : "\(MoveSession.stretches.minutes) minutes, optional") { app.sheet = .stretch }
        }
        if let fuel = model.fuel {
            TapRow(symbol: "fork.knife", text: fuel.line, link: "Fuel guide") { showsFuel = true }
        }
        if model.showsDone {
            Panel {
                Label("Done for today", systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(Theme.teal)
                Text(model.doneText).foregroundStyle(Theme.textSoft)
            }
        }
        if model.hasRecap {
            TapRow(symbol: "chart.xyaxis.line", tint: Theme.teal, text: "Look back at today's run", link: "See your recap") { app.sheet = .recap(app.today) }
        }
        if let tip = model.refuelTip {
            Panel(spacing: 8) {
                Label("Refuel", systemImage: "fork.knife").font(.subheadline.bold()).foregroundStyle(Theme.gold)
                Text(tip.title).font(.headline)
                Text(tip.text).foregroundStyle(Theme.textSoft)
                Button("Learn more about refueling") { app.sheet = .lesson(id: "refuel") }.buttonStyle(.pill)
            }
        }
        if let note = model.longRunNote {
            Panel(spacing: 8) {
                Label("Long run ahead", systemImage: "fork.knife").font(.subheadline.bold()).foregroundStyle(Theme.gold)
                Text(note).foregroundStyle(Theme.textSoft)
            }
        }
        switch model.mainAction {
        case .sendToWatch:
            if model.run?.race?.isRace != true {
                RunPlacePicker(app: app)
                if app.usesTreadmill {
                    Text("Treadmill runs build your engine too, but Apple only updates your VO2 max after outdoor walks, runs and hikes.")
                        .font(.subheadline).foregroundStyle(Theme.textSoft)
                }
            }
            Button { Task { await app.sendToWatch() } } label: { Label("Send to Watch", systemImage: "applewatch") }.buttonStyle(.main)
        case .rest:
            Button("I'm resting today") { app.restToday() }.buttonStyle(.main)
        case .startLesson:
            Button("Start today's lesson") { app.sheet = .lesson(id: app.todaysLesson.id) }.buttonStyle(.main)
        case .startStrength:
            Button { app.sheet = .strength } label: { Label("Start strength", systemImage: "figure.strengthtraining.functional") }.buttonStyle(.main)
            Button("Do a lesson instead") { app.sheet = .lesson(id: app.todaysLesson.id) }.buttonStyle(.second)
        case .confirmDoctor:
            Button("A doctor says I can exercise") { app.confirmDoctorCleared() }.buttonStyle(.main)
        case .none:
            EmptyView()
        }
        if model.offersGoldLesson {
            Button("Learn something for a gold edge") { app.sheet = .lesson(id: app.todaysLesson.id) }.buttonStyle(.second)
        }
        if model.canAskForRest { Button("I need a rest day") { app.restToday() }.buttonStyle(.second) }
        if model.asksAboutRest {
            Panel(spacing: 12) {
                Text("That's three rest days or more in a row").font(.headline)
                Text("That's okay. If you're in pain or feel unwell, tell the app and your plan will adjust.").foregroundStyle(Theme.textSoft)
                Button("Something's wrong") { app.sheet = .checkIn }.buttonStyle(.pill)
                Button("I'm feeling discouraged") { app.openSupport() }.buttonStyle(.pill)
            }
        }
        if let message = model.supportMessage {
            Panel(spacing: 12) {
                Text(message)
                PillPair {
                    Button("Tell me more") { app.openSupport() }
                    Button("Not now") { app.dismissSupport() }
                }
            }
        }
        if model.canReportRun { Button(model.isBetweenHalves ? "That's enough for today" : "I finished a run") { app.sheet = .runFeedback }.buttonStyle(.second) }
        if let hint = model.stampHint { Text(hint).font(.subheadline).foregroundStyle(Theme.textSoft) }
        if model.canRunAnyway {
            Button("Run anyway") { Task { await app.runAnyway() } }.buttonStyle(.pill)
        }
    }

    @ViewBuilder private var questions: some View {
        if model.asksHowYouFeel {
            Panel(spacing: 12) {
                Text("How do you feel today?").font(.headline)
                HStack(spacing: 8) {
                    ForEach([CheckIn.great, .okay], id: \.self) { answer in small(answer.name) { await app.answer(answer) } }
                    small("Not great") { app.sheet = .checkIn }
                }
            }
        }
        if model.asksAboutSleep {
            Panel(spacing: 12) {
                Text("Did you sleep more than 6 hours?").font(.headline)
                HStack(spacing: 8) {
                    small("Yes") { app.answerSleptEnough(true) }
                    small("No") { app.answerSleptEnough(false) }
                }
            }
        }
    }

    private func small(_ title: String, action: @escaping @MainActor () async -> Void) -> some View {
        Button { Task { await action() } } label: { Text(title).font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 32) }
            .buttonStyle(.pill)
    }

    private var numbers: some View {
        VStack(spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 8) { tiles }
                VStack(spacing: 8) { tiles }
            }
            if model.showsNumbersNote {
                Panel {
                    Text("New here: your numbers").font(.headline)
                    Text("You can now run 30 minutes, so today shows what is behind the plan.").foregroundStyle(Theme.textSoft)
                    PillPair {
                        Button("Got it") { app.dismissNumbersNote() }
                        Button("Keep it simple instead") { app.setDetail(.simple) }
                    }
                }
            }
        }
    }

    private var tiles: some View {
        ForEach(model.numbers) { number in
            VStack(alignment: .leading, spacing: 4) {
                Text(number.name).font(.caption).foregroundStyle(Theme.textSoft)
                Text(number.value).font(.headline(27, relativeTo: .title2)).fixedSize()
                Chart(Array(number.trend.enumerated()), id: \.offset) { item in
                    LineMark(x: .value("Day", item.offset), y: .value(number.name, item.element)).interpolationMethod(.catmullRom)
                        .foregroundStyle(color(number)).lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                }
                .chartXAxis(.hidden).chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                // A small ideal width lets the three tiles sit side by side.
                .frame(minWidth: 0, idealWidth: 40, maxWidth: .infinity)
                .frame(height: 28)
                .accessibilityHidden(true)
                Text(number.note).font(.caption).foregroundStyle(Theme.textSoft)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 0.227, green: 0.11, blue: 0.384).opacity(0.78), in: .rect(cornerRadius: 18))
            .accessibilityElement(children: .combine)
        }
    }

    private func color(_ number: TodayViewModel.Number) -> Color {
        switch number.name { case "Sleep": Theme.lilac; case "Resting heart": Theme.softPink; default: Theme.teal }
    }

    /// Near the top in the last two weeks, and further down before that.
    @ViewBuilder private var raceRow: some View {
        if let line = race.todayLine {
            TapRow(symbol: "flag.checkered", text: line, link: race.todayLink) { app.sheet = .race }
        } else {
            TapRow(symbol: "flag.checkered", text: "Running a race?", link: "Add it for a countdown and a plan") { app.sheet = .race }
        }
    }

    private var stamps: some View {
        Panel(spacing: 14) {
            ViewThatFits {
                HStack { Text(model.postcardName).font(.headline); Spacer(); Text(model.stampLabel).font(.subheadline).foregroundStyle(Theme.textSoft) }
                VStack(alignment: .leading) { Text(model.postcardName).font(.headline); Text(model.stampLabel).font(.subheadline) }
            }
            StampRow(stamps: model.stamps)
        }
    }

    private var goal: some View {
        Panel {
            HStack {
                Text(model.goalName).font(.headline)
                Spacer()
                Button("Change") { showsSettings = true }.buttonStyle(.pill)
            }
            GoalBar(goal: model.goal)
            Button("See my plan") { showsPlan = true }.buttonStyle(.pill)
        }
    }
}

/// The run drawn to scale: pink for running, teal for walking.
struct PlanStrip: View {
    let segments: [Segment]
    let steps: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { space in
                let gap: CGFloat = segments.count > 8 ? 2 : 5
                let total = segments.reduce(0) { $0 + $1.minutes }
                let width = max(0, space.size.width - gap * CGFloat(segments.count - 1))
                HStack(spacing: gap) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                        Capsule().fill(color(segment.kind)).frame(width: width * segment.minutes / total)
                    }
                }
            }
            .frame(height: 8)
            ForEach(steps, id: \.self) { Text($0).font(.subheadline.weight(.semibold)) }
        }
        .accessibilityElement(children: .combine)
    }

    private func color(_ kind: Segment.Kind) -> Color {
        switch kind { case .run: Theme.softPink; case .quick: Theme.orange; case .walk: Theme.teal }
    }
}

struct FuelView: View {
    let guide: FuelGuide
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Headline("Fuel for today", size: 46).padding(.top, 12)
                part("Before", symbol: "sunrise.fill", guide.before)
                part("During", symbol: "figure.run", guide.during)
                part("After", symbol: "fork.knife", [guide.after])
                Text("This is general advice. If you have diabetes, an allergy or another condition that affects what you eat or drink, follow your doctor's advice first.")
                    .font(.footnote).foregroundStyle(Theme.textSoft)
                Button("Got it") { dismiss() }.buttonStyle(.main)
            }
            .padding(20)
        }
    }

    private func part(_ title: String, symbol: String, _ lines: [String]) -> some View {
        Panel(spacing: 10) {
            Label(title, systemImage: symbol).font(.headline).foregroundStyle(Theme.gold)
            ForEach(lines, id: \.self) { Text($0) }
        }
    }
}

struct WhyView: View {
    let model: TodayViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Headline(model.whyTitle, size: 46)
                    Panel(spacing: 16) {
                        ForEach(model.factors) { factor in
                            VStack(alignment: .leading, spacing: 4) {
                                ViewThatFits {
                                    HStack(alignment: .firstTextBaseline) { name(factor); Spacer(minLength: 12); value(factor) }
                                    VStack(alignment: .leading) { name(factor); value(factor) }
                                }
                                Text(factor.explanation).font(.subheadline).foregroundStyle(Theme.textSoft)
                            }
                            .accessibilityElement(children: .combine)
                            if factor.id != model.factors.last?.id { Divider() }
                        }
                    }
                    Text("This is wellness guidance, not medical advice. If something hurts or feels wrong, stop and talk to a doctor.")
                        .font(.footnote).foregroundStyle(Theme.textSoft)
                }
                .padding(20)
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func name(_ factor: TodayViewModel.Factor) -> some View { Text(factor.name).font(.headline) }
    private func value(_ factor: TodayViewModel.Factor) -> some View {
        Text(factor.value).font(.headline(25, relativeTo: .title3)).foregroundStyle(factor.isWarning ? Theme.orange : Theme.teal)
    }
}
