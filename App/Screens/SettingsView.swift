import RunnerKit
import SwiftUI

struct SettingsView: View {
    let app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var showsHealth = false
    @State private var showsPath = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Your goal").font(.headline)
                    GoalList(current: app.state.profile.goal) { goal in
                        app.choose(goal)
                        showsPath = app.startsWithShorterPlan
                    }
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
                    Panel(spacing: 10) {
                        Text("Where you run").font(.headline)
                        RunPlacePicker(app: app)
                        Text("You can also change this on Today before each run.").font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                    Panel(spacing: 10) {
                        Text("Apple Health").font(.headline)
                        if app.usesHealth {
                            Text("To change what this app can read, open the Health app, tap your picture, then Apps.").font(.subheadline).foregroundStyle(Theme.textSoft)
                            if app.state.log.usesRoutes == true {
                                Button("Stop drawing my routes") { Task { await app.setUsesRoutes(false) } }.buttonStyle(.pill)
                            }
                            Button("Stop using Apple Health") { Task { await app.chooseHealth(false) } }.buttonStyle(.pill)
                        } else {
                            Text("Not connected. Your plan uses what you tell the app.").font(.subheadline).foregroundStyle(Theme.textSoft)
                            Button("See what connecting does") { showsHealth = true }.buttonStyle(.pill)
                        }
                    }
                    Panel(spacing: 10) {
                        Text("Hot day tips").font(.headline)
                        Text(HeatViewModel(app: app).statusText).font(.subheadline).foregroundStyle(Theme.textSoft)
                        Button(app.state.log.usesWeather == true ? "Turn off" : "Turn on") {
                            Task { await app.setUsesWeather(app.state.log.usesWeather != true) }
                        }
                        .buttonStyle(.pill)
                    }
                    row("Heart rate zones", value: app.state.log.goesByFeel == true ? "Off, going by feel" : "Your ranges and how they feel") { HeartZonesPage(app: app, run: nil) }
                    row("About you", value: "Age, sex or gender, and recovery") { AboutEditor(app: app) }
                    row("Talk to someone", value: "Helplines and everyday support") { TalkView() }
                    row("How this works") { HowItWorksView() }
                    row("Privacy policy") { PrivacyView() }
                }
                .padding(20)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .pageBackground()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(isPresented: $showsPath) { RacePathView(app: app) { showsPath = false }.presentationBackground { Theme.background } }
            .sheet(isPresented: $showsHealth) {
                HealthChoiceView(app: app).presentationBackground { Theme.background }
            }
            .onChange(of: app.usesHealth) { showsHealth = false }
        }
    }

    private func row(_ title: String, value: String? = nil, @ViewBuilder destination: () -> some View) -> some View {
        NavigationLink(destination: destination()) {
            Panel {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.headline)
                        if let value { Text(value).font(.subheadline).foregroundStyle(Theme.textSoft) }
                    }
                    Spacer()
                    Image(systemName: "chevron.right").accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct AboutEditor: View {
    let app: AppModel
    @Environment(\.dismiss) private var dismiss
    var body: some View { AboutView(app: app) { dismiss() } }
}

/// The policy itself lives in the app. The App Store also needs it at a web address.
struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HealthUses()
                TextSection(title: "Where it stays", text: "Health readings are read when you open the app and stay on your iPhone and Watch. Heart rate zones are worked out on your iPhone each time. Your ranges go to your own Watch with each planned run, and it keeps only the newest ones, left out of backups. The app keeps the longest stretch in each past run, and the distance of runs it adds to your shoes, in files on this iPhone that are left out of backups. The iPhone app never writes to Apple Health, and the Watch app saves only the runs you record in it.")
                TextSection(title: "Your routes", text: "Routes are read only if you turn on route postcards. The app draws the shape without its start and end, with no map or street names, and doesn't save where you ran.")
                TextSection(title: "Weather and location", text: "Location is used only if you turn on hot day tips. The app asks for your approximate location while it's open and sends it to Apple to get the forecast. Neither the location nor the forecast is saved.")
                TextSection(title: "Postcards you send", text: "You choose when to send one and who gets it. It holds only the picture and what you add. Heart rate is never on it. The app you share it with has its own privacy rules.")
                TextSection(title: "Your answers", text: "Your birth year, sex or gender, health questions, choice about heart rate zones, check-ins and run results are saved on this iPhone only. Sex or gender only changes which health tips come first.")
                TextSection(title: "Goals, races, stamps and postcards", text: "These include a race's name, distance, date and packing list. They are saved on this iPhone. If iCloud sync is on, they are also saved in your own iCloud, which the developer can't see. Health readings are never saved in iCloud.")
                TextSection(title: "Who sees it", text: "Nobody but you. If hot day tips are on, Apple gets your approximate location to send back the forecast. There are no ads, tracking, analytics or accounts, and nothing is sold or shared.")
                TextSection(title: "Changing your mind", text: "Stop using Apple Health in this app's settings, or choose what it can read in the Health app. Deleting the app deletes what it saved on this iPhone. You can delete its iCloud data in the Settings app, under your name, iCloud, Storage.")
            }
            .padding(20)
        }
        .background { Theme.background.ignoresSafeArea() }
        .navigationTitle("Privacy policy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TextSection: View {
    let title: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(text).foregroundStyle(Theme.textSoft)
        }
    }
}

/// Apple asks health apps to explain how they reach their numbers.
struct HowItWorksView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TextSection(title: "Choosing today's plan", text: "The app compares last night's sleep, yesterday's resting heart rate and this week's heart rate variability with what is usual for you. One sign that you need rest makes the run easier. Two turn it into a walk. A missing number never counts against you.")
                TextSection(title: "Rest days", text: "You can choose to rest on any day before you run, and you don't have to say why. Resting earns the day's stamp and your plan keeps its place. A short lesson gives that stamp a gold edge.")
                TextSection(title: "Food and drink", text: "Tips before, during and after a run depend on how long it is. It doesn't count calories, use your weight or ask what you ate. The tips are general, so follow your doctor's advice if a condition affects what you eat or drink.")
                TextSection(title: "When progress feels slow", text: "The app may offer support after three tough runs in a row, ten days without a run, or four weeks at the same longest run. It only looks at your running and can't tell how you feel. It stays quiet for three weeks after you answer. What you pick on the support page isn't saved.")
                TextSection(title: "Race plans", text: "The 10K, half marathon and marathon plans follow beginner plans from universities and a Harvard teaching hospital system, adjusted so no training run grows more than 10 percent. Each starts only when you have the base for it. Some numbers, such as the base distances, are our best guess. Your plan page lists the sources.")
                TextSection(title: "Race day", text: "Adding a race keeps the last days before it lighter. The app suggests the race itself only if you've run far enough in the past 45 days and feel well enough that morning. The pacing plan uses your own recent runs, starts a little slower and gives a range, not a target. How much slower, and how far is far enough for a 5K, are our best guess.")
                TextSection(title: "Your starting point", text: "The app looks at runs from the past year and finds the longest stretch without walking in each. Your best stretch in the past six weeks sets where you begin, and a break of two weeks or more starts you easier. Your sleep, heart rate and fitness score never decide it. Past firsts earn their postcards, but not daily stamps.")
                TextSection(title: "Building up", text: "New runners start with short runs and walks, based on the NHS Couch to 5K plan, with a day between runs. Once you can run 30 minutes, no run is more than 10 percent longer than your longest in the past 30 days.")
                TextSection(title: "Longest run", text: "This is the longest part without walking, from a plan you told us you finished or from your Watch. For Watch runs, a minute with at least 140 steps counts as running. That is an estimate, so a very short stop may be missed or a slow jog may count as walking.")
                TextSection(title: "Hot days", text: "The app turns Apple's temperature and humidity into a heat index, using the formula of the US National Weather Service. It adds advice to a run and never changes your plan. The limits are lower than the official ones, because running makes you hotter, and they are our best guess. Without a forecast it says nothing, so also trust what you feel outside.")
                TextSection(title: "Why a run felt hard", text: "After a run you call very hard, the app checks the weather your Watch saved, your sleep, the days before and your resting heart rate. It shows up to three likely reasons. It can't see hills, stress or food, so it can miss the real one, and it can't tell whether a symptom is serious.")
                TextSection(title: "Then and now", text: "The app compares runs from your first four weeks with runs from the past four weeks, once those are far enough apart. It only pairs runs at about the same pace and length, leaves out hard sessions and races, and looks at what is typical across them. Weather and hills can still make a difference.")
                TextSection(title: "Heart rate zones", text: "Your highest heart rate is estimated as 208 minus 0.7 times your age. The five zones split the beats between your usual resting heart rate and that number, at 60, 70, 80 and 90 percent. Those edges are our best guess, so Apple's Workout app may differ. In our own run screen, your Watch taps you after 15 seconds above the range for that run, at most every two minutes. Both numbers are guesses. Zones never change your plan, and nobody is told to speed up to reach one.")
                TextSection(title: "Shoe distance", text: "Every run since the day you started in a pair adds its distance. If a run has none, as on some treadmills, the app uses its time at 8 minutes a kilometer and says \"about\". It suggests a look at 500 km, then every 100 km after you say they're fine. The usual range of 500 to 800 km is a rule of thumb from shops and clinics, not a research finding. Shoes never change your plan.")
                TextSection(title: "VO2 max", text: "This is Apple's estimate of VO2 max from your Watch. It is an estimate, not a lab test. The app compares your last 28 days with your first 28 and says it is improving only when the change is bigger than your normal wobble.")
                TextSection(title: "Stamps", text: "Every day of the year has its own picture, and the small badge shows how you earned it. Holidays that follow the moon can fall a day apart in different places. Missing a day never takes a stamp or postcard away.")
                TextSection(title: "Your data", text: "Health readings are read when you open the app, and heart rate during a run is read when you open its recap. The only things it keeps from them are the longest stretch in each past run and the distance of runs in your shoes, on this iPhone. Your answers and run results stay on this iPhone. Goals, stamps, postcards and lessons can sync through your own iCloud.")
                TextSection(title: "Picture credits", text: PictureCredits.text)
                TextSection(title: "Not medical advice", text: "This app doesn't diagnose or treat anything, and it can't tell whether exercise is safe for you. Check with a doctor before making health decisions, and stop if something hurts or feels wrong.")
            }
            .padding(20)
        }
        .background { Theme.background.ignoresSafeArea() }
        .navigationTitle("How this works")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The license of the pictures on the stamps, which has to come with the app.
enum PictureCredits {
    static let text = """
        The brush lettering is Yellowtail by Astigmatic, used under the Apache License 2.0.

        The pictures on the stamps, and some objects on the postcards, are from Fluent Emoji by Microsoft, used under the MIT License. Microsoft has no part in this app.

        Copyright (c) Microsoft Corporation.

        Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

        The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

        THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
        """
}
