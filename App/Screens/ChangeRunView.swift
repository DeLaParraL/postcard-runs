import RunnerKit
import SwiftUI

struct ChangeRunView: View {
    let app: AppModel

    var body: some View {
        let model = ChangeRunViewModel(app: app)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Headline("Change today's run", size: 46).padding(.top, 12)
                if let line = model.plannedLine { Text(line).foregroundStyle(Theme.textSoft) }
                if model.current != nil { Button("Go back to the planned run") { app.changeRun(nil) }.buttonStyle(.second) }
                if !model.shorter.isEmpty { section("Short on time", model.shorter, Theme.gold, model.current) }
                section("Heavy legs, or not feeling it", model.gentler, Theme.teal, model.current)
                Text("You still earn a full stamp, and the planned run comes back next time.").font(.subheadline).foregroundStyle(Theme.textSoft)
                if let note = model.newNote {
                    Text("Something new").font(.headline).padding(.top, 12)
                    Text(note).foregroundStyle(Theme.textSoft)
                } else {
                    section("Something new", model.new, Theme.softPink, model.current)
                    Text("These take the place of today's easy run, once a week at most.").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                Text("Already sent the run to your Watch? Send it again after you change it.").font(.subheadline).foregroundStyle(Theme.textSoft).padding(.top, 8)
                PillPair {
                    Button("Does a short run count?") { app.sheet = .lesson(id: "short-runs") }
                    Button("About the new runs") { app.sheet = .lesson(id: "kinds-of-runs") }
                }
            }
            .padding(20)
        }
        #if DEBUG
        .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
        #endif
    }

    @ViewBuilder private func section(_ title: String, _ options: [ChangeRunViewModel.Option], _ tint: Color, _ current: RunChange?) -> some View {
        Text(title).font(.headline).padding(.top, 12)
        ForEach(options) { option in
            ChoiceButton(title: option.title, detail: option.detail, symbol: option.symbol, tint: tint, isSelected: option.change == current) { app.changeRun(option.change) }
        }
    }
}
