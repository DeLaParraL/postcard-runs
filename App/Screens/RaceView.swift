import RunnerKit
import SwiftUI

/// Everything for one race: the countdown, whether training fits, the bag and the pacing plan.
struct RaceView: View {
    let app: AppModel
    @State private var model: RaceViewModel
    @State private var isEditing = false
    @State private var asksToRemove = false
    @State private var showsPacking = true
    @Environment(\.dismiss) private var dismiss

    init(app: AppModel) {
        self.app = app
        _model = State(initialValue: RaceViewModel(app: app))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if model.race == nil {
                    RaceForm(app: app, race: nil) {}
                } else if model.asksHowItWent {
                    PastRaceReport(app: app, name: model.race?.name ?? "")
                } else {
                    page
                }
            }
            #if DEBUG
            .defaultScrollAnchor(["middle": .center, "bottom": .bottom][UserDefaults.standard.string(forKey: "scroll") ?? ""] ?? .top)
            #endif
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .sheet(isPresented: $isEditing) {
            ScrollView { RaceForm(app: app, race: model.race) { isEditing = false } }
                .scrollDismissesKeyboard(.interactively)
                .presentationBackground { Theme.background }
        }
        .confirmationDialog("Remove this race?", isPresented: $asksToRemove, titleVisibility: .visible) {
            Button("Remove race", role: .destructive) {
                app.removeRace()
                dismiss()
            }
        } message: { Text("Your training plan and postcards stay as they are.") }
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Headline(model.countdown, size: 58)
                Text(model.subtitle).font(.headline).foregroundStyle(Theme.gold)
            }
            Text(model.focus)
            if model.isToday {
                // Changing the sheet closes this one and opens the next.
                Button("I'm done, tell the app") { app.sheet = .runFeedback }
                .buttonStyle(.main)
            }
            readiness
            if model.isToday {
                pacing
                packing
            } else {
                packing
                pacing
            }
            Panel(spacing: 6) {
                Label("At the finish", systemImage: "flag.checkered").font(.headline).foregroundStyle(Theme.gold)
                Text("Finishing your first race at this distance earns a postcard with its name and date. Your time doesn't matter, and walking counts.").foregroundStyle(Theme.textSoft)
            }
            if let note = model.doctorNote { Panel { Label(note, systemImage: "stethoscope") } }
            Text("Stop and get help if you have chest pain, feel faint or are unusually short of breath.").font(.subheadline).foregroundStyle(Theme.textSoft)
            PillPair {
                Button("Change details") { isEditing = true }
                Button("Remove race") { asksToRemove = true }
            }
        }
        .padding(20)
    }

    @ViewBuilder private var readiness: some View {
        if let title = model.readinessTitle, let text = model.readinessText {
            Panel(spacing: 10) {
                Label(title, systemImage: model.isTooSoon ? "calendar.badge.exclamationmark" : "checkmark.seal.fill")
                    .font(.headline).foregroundStyle(model.isTooSoon ? Theme.orange : Theme.teal)
                Text(text).foregroundStyle(Theme.textSoft)
                if let goal = model.suggestedGoal {
                    Text("Your goal now is \"\(app.state.profile.goal?.name ?? "")\". Switching it gives you the plan for this race.").foregroundStyle(Theme.textSoft)
                    Button("Train for a \(goal.shortName)") { app.choose(goal) }.buttonStyle(.pill)
                }
            }
        }
    }

    private var packing: some View {
        Panel {
            DisclosureGroup(isExpanded: $showsPacking) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(PackingItem.Place.allCases, id: \.self) { place in
                        Text(place.rawValue).font(.subheadline.bold()).foregroundStyle(Theme.gold).padding(.top, 10).accessibilityAddTraits(.isHeader)
                        ForEach(model.packing.filter { $0.place == place }, content: row)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Packing list").font(.headline).foregroundStyle(Theme.text)
                    Text(model.packingLine).font(.subheadline).foregroundStyle(Theme.textSoft)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.packedCount)
    }

    private func row(_ item: PackingItem) -> some View {
        let isPacked = model.isPacked(item)
        return Button { app.togglePacked(item.id) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isPacked ? "checkmark.circle.fill" : "circle").font(.title3)
                    .foregroundStyle(isPacked ? Theme.teal : Theme.textSoft)
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.name).foregroundStyle(isPacked ? Theme.textSoft : Theme.text)
                    if let note = item.note { Text(note).font(.subheadline).foregroundStyle(Theme.textSoft) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isPacked ? .isSelected : [])
    }

    private var pacing: some View {
        Panel(spacing: 14) {
            Text("Pacing plan").font(.headline)
            ForEach(Array(model.paceRows.enumerated()), id: \.element.id) { index, row in
                HStack(alignment: .top, spacing: 12) {
                    Capsule().fill([Theme.teal, Theme.softPink, Theme.orange][index % 3]).frame(width: 5)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.name).font(.headline(24, relativeTo: .title3))
                        Text([row.distance, row.pace].compactMap { $0 }.joined(separator: ", ")).font(.subheadline.bold()).foregroundStyle(Theme.gold)
                        Text(row.advice).font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
            Text(model.paceNote).font(.subheadline).foregroundStyle(Theme.textSoft)
        }
    }
}

/// Name, distance and date. Used for a new race and to change one.
struct RaceForm: View {
    let app: AppModel
    let isNew: Bool
    let close: () -> Void
    @State private var name: String
    @State private var distance: Goal
    @State private var date: Date

    init(app: AppModel, race: Race?, close: @escaping () -> Void) {
        self.app = app
        self.close = close
        isNew = race == nil
        _name = State(initialValue: race?.name ?? "")
        let goal = app.state.profile.goal
        _distance = State(initialValue: race?.distance ?? goal.flatMap { Race.distances.contains($0) ? $0 : nil } ?? .firstFiveK)
        // The picker works with real dates, so move the saved day by the same number of days from now.
        let daysAhead = race.map { $0.day - app.today } ?? 56
        _date = State(initialValue: Calendar.current.date(byAdding: .day, value: daysAhead, to: .now) ?? .now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Headline(isNew ? "Add a race" : "Change your race", size: 46).padding(.top, 12)
            if isNew { Text("You'll get a countdown, a packing list and a pacing plan, and lighter runs just before the day.") }
            Panel(spacing: 12) {
                Text("What's it called?").font(.headline)
                TextField("My \(distance.shortName)", text: $name)
                    .submitLabel(.done).textInputAutocapitalization(.words)
                    .padding(12).background(Theme.text.opacity(0.12), in: .rect(cornerRadius: 8))
                    .onChange(of: name) { if name.count > Race.longestName { name = String(name.prefix(Race.longestName)) } }
            }
            Text("How far?").font(.headline)
            ForEach(Race.distances) { choice in
                ChoiceButton(title: choice.shortName.prefix(1).uppercased() + choice.shortName.dropFirst(), isSelected: distance == choice) { distance = choice }
            }
            Panel(spacing: 4) {
                DatePicker("Race date", selection: $date, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                    .font(.headline).frame(minHeight: 44)
            }
            Button(isNew ? "Add my race" : "Save") {
                app.saveRace(name: name, distance: distance, day: Day(date))
                close()
            }
            .buttonStyle(.main)
        }
        .padding(20)
    }
}

/// Asked when race day has passed without an answer.
private struct PastRaceReport: View {
    let app: AppModel
    let name: String
    @State private var feeling = RunFeeling.good

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Headline("How did it go?", size: 52).padding(.top, 12)
            Text(name).font(.headline).foregroundStyle(Theme.gold)
            Panel(spacing: 14) {
                Text("How did it feel?").font(.headline)
                Picker("How did it feel?", selection: $feeling) {
                    ForEach(RunFeeling.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Button("I finished it") { app.reportPastRace(finished: true, feeling: feeling) }.buttonStyle(.main)
            Button("I started but stopped early") { app.reportPastRace(finished: false, feeling: feeling) }.buttonStyle(.second)
            Button("I didn't run it") { app.removeRace(); app.sheet = nil }.buttonStyle(.second)
            Text("Stopping or skipping can be the right call. There will be other races.").font(.subheadline).foregroundStyle(Theme.textSoft)
        }
        .padding(20)
    }
}
