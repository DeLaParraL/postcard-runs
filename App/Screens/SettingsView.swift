import RunnerKit
import SwiftUI

struct SettingsView: View {
    let app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Your goal").font(.headline)
                    GoalList(current: app.state.profile.goal) { app.choose($0) }
                    Panel(spacing: 12) {
                        Text("Numbers on Today").font(.headline)
                        Picker("Numbers on Today", selection: Binding(get: { app.state.profile.detail }, set: { app.setDetail($0) })) {
                            Text("Automatic").tag(RunnerProfile.Detail.automatic)
                            Text("Simple").tag(RunnerProfile.Detail.simple)
                            Text("Full").tag(RunnerProfile.Detail.full)
                        }
                        .pickerStyle(.segmented)
                        Text("Automatic adds them once you can run 30 minutes.").font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                    NavigationLink { HowItWorksView() } label: {
                        Panel { HStack { Text("How this works").font(.headline); Spacer(); Image(systemName: "chevron.right") } }
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

/// Apple asks health apps to explain how they reach their numbers.
struct HowItWorksView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                section("Choosing today's plan", "The app compares last night's sleep, yesterday's resting heart rate and this week's heart rate variability with what is usual for you. One sign that you need rest makes the run easier. Two turn it into a walk. A missing number never counts against you.")
                section("Your starting point", "The app looks at runs from the past year and finds the longest stretch without walking in each. Your best stretch in the past six weeks sets where you begin, and a break of two weeks or more starts you easier. Your sleep, heart rate and fitness score never decide it. Past firsts earn their postcards, but not daily stamps.")
                section("Building up", "New runners start with short runs and walks, based on the NHS Couch to 5K plan, with a day between runs. Once you can run 30 minutes, no run is more than 10 percent longer than your longest in the past 30 days.")
                section("Longest run", "This is the longest part without walking, from a plan you told us you finished or from your Watch. For Watch runs, a minute with at least 140 steps counts as running. That is an estimate, so a very short stop may be missed or a slow jog may count as walking.")
                section("Fitness score", "This is Apple's estimate of VO2 max from your Watch. It is an estimate, not a lab test. The app compares your last 28 days with your first 28 and says it is improving only when the change is bigger than your normal wobble.")
                section("Your data", "Health readings are read when you open the app. The only thing it keeps from them is the longest stretch in each past run, on this iPhone. Your answers and run results stay on this iPhone. Goals, stamps, postcards and lessons can sync through your own iCloud.")
                section("Not medical advice", "This app doesn't diagnose or treat anything, and it can't tell whether exercise is safe for you. Check with a doctor before making health decisions, and stop if something hurts or feels wrong.")
            }
            .padding(20)
        }
        .background { Theme.background.ignoresSafeArea() }
        .navigationTitle("How this works")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(text).foregroundStyle(Theme.textSoft)
        }
    }
}
