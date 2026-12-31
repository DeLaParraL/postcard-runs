import RunnerKit
import SwiftUI

/// The runner's plan, what it is based on, and when to stop and get help.
struct PlanView: View {
    @State private var model: PlanViewModel
    @State private var showsWeeks = false
    @Environment(\.dismiss) private var dismiss
    init(app: AppModel) { _model = State(initialValue: PlanViewModel(app: app)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Headline(model.title, size: 46)
                    Text(model.overview)
                    Panel { GoalBar(goal: model.progress) }
                    if let note = model.doctorNote { Panel { Label(note, systemImage: "stethoscope") } }
                    if !model.steps.isEmpty { PathSteps(steps: model.steps) }
                    if !model.needs.isEmpty { needs }
                    if !model.weeks.isEmpty { weeks }
                    Panel(spacing: 12) {
                        Text("How it fits you").font(.headline)
                        ForEach(model.personal, id: \.self) { Label($0, systemImage: "circle.fill").labelStyle(BulletStyle()) }
                    }
                    Panel(spacing: 14) {
                        Text("Stop and get advice if you notice").font(.headline)
                        ForEach(model.warnings) { tip in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tip.title).font(.subheadline.bold()).foregroundStyle(Theme.gold)
                                Text(tip.text).font(.subheadline).foregroundStyle(Theme.textSoft)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    SourceList(sources: model.sources)
                    Text("This is wellness guidance, not medical advice. Check with a doctor before making health decisions.")
                        .font(.footnote).foregroundStyle(Theme.textSoft)
                }
                .padding(20)
            }
            #if DEBUG
            .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
            #endif
            .pageBackground()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var needs: some View {
        Panel(spacing: 10) {
            Text(model.needsTitle).font(.headline)
            ForEach(model.needs) { need in
                Label(need.text, systemImage: need.isMet ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(need.isMet ? Theme.teal : Theme.text)
                    .accessibilityValue(need.isMet ? "Done" : "Not yet")
            }
        }
    }

    private var weeks: some View {
        Panel {
            DisclosureGroup(isExpanded: $showsWeeks) {
                WeekList(weeks: model.weeks)
            } label: {
                Text(model.weeksTitle).font(.headline).foregroundStyle(Theme.text)
            }
        }
    }
}

struct WeekList: View {
    let weeks: [PlanViewModel.WeekRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(weeks) { week in
                VStack(alignment: .leading, spacing: 1) {
                    Text("Week \(week.id): \(week.title)" + (week.isNow ? ", you are here" : ""))
                        .font(.subheadline.bold()).foregroundStyle(week.isNow ? Theme.gold : week.isDone ? Theme.teal : Theme.text)
                    Text(week.detail + (week.note.map { ". \($0)" } ?? "")).font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
    }
}

/// Links to the research, each with an arrow so it looks like something to tap.
struct SourceList: View {
    let sources: [Source]

    var body: some View {
        Panel(spacing: 12) {
            Text("Where this comes from").font(.headline)
            ForEach(sources) { source in
                if let url = URL(string: source.url) {
                    Link(destination: url) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(source.claim).font(.subheadline).foregroundStyle(Theme.text)
                                Text(source.name).font(.subheadline.bold()).foregroundStyle(Theme.teal)
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.up.right").font(.subheadline.bold()).foregroundStyle(Theme.teal).accessibilityHidden(true)
                        }
                        .frame(minHeight: 44).contentShape(.rect)
                    }
                }
            }
        }
    }
}

/// The plans on the way to a race, with the current one marked.
struct PathSteps: View {
    let steps: [PlanViewModel.Step]

    var body: some View {
        Panel(spacing: 14) {
            Text("Your path").font(.headline)
            ForEach(steps) { step in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: step.status == .done ? "checkmark.circle.fill" : step.status == .now ? "figure.run.circle.fill" : "circle")
                        .font(.title3).foregroundStyle(step.status == .ahead ? Theme.textSoft : step.status == .now ? Theme.gold : Theme.teal)
                        .accessibilityLabel(step.status == .done ? "Done" : step.status == .now ? "You are here" : "Ahead")
                    VStack(alignment: .leading, spacing: 1) {
                        Text(step.name).font(.subheadline.bold())
                        Text(step.summary).font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// Shown right after picking a race that starts with a shorter plan.
struct RacePathView: View {
    @State private var model: PlanViewModel
    private let close: () -> Void
    init(app: AppModel, close: @escaping () -> Void) {
        _model = State(initialValue: PlanViewModel(app: app))
        self.close = close
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline(model.pathTitle, size: 46).padding(.top, 12)
                ForEach(model.pathExplanation, id: \.self) { Text($0).lineSpacing(3) }
                PathSteps(steps: model.steps)
                Text(model.pathEnding).foregroundStyle(Theme.textSoft)
                Button("Got it") { close() }.buttonStyle(.main)
            }
            .padding(20)
        }
    }
}
