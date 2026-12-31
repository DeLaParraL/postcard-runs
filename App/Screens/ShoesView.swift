import RunnerKit
import SwiftUI

/// Every pair, how far each has gone, and when to look one over.
struct ShoesView: View {
    let app: AppModel
    @State private var model: ShoesViewModel
    @State private var isAdding: Bool
    @State private var showsLesson = false
    @State private var path: [UUID] = []

    init(app: AppModel) {
        self.app = app
        let model = ShoesViewModel(app: app)
        _model = State(initialValue: model)
        // The launch argument "-shoe add" or "-shoe first" goes one step further, for screenshots.
        let step = UserDefaults.standard.string(forKey: "shoe")
        _isAdding = State(initialValue: step == "add")
        _path = State(initialValue: step == "first" ? model.pairs.prefix(1).map(\.id) : [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Headline("Your shoes")
                    if model.pairs.isEmpty {
                        Panel(spacing: 12) {
                            Label("Know when to look them over", systemImage: "shoe.2.fill").font(.headline).foregroundStyle(Theme.gold)
                            Text("Add the pair you run in. Each run adds its distance by itself, on a treadmill too, and the app tells you when they're worth a look.")
                                .foregroundStyle(Theme.textSoft)
                        }
                    }
                    ForEach(model.pairs) { pair in
                        NavigationLink(value: pair.id) { ShoeCard(pair: pair, checkAt: model.firstCheckFraction, opens: true) }.buttonStyle(.plain)
                    }
                    if model.pairs.isEmpty {
                        Button("Add your running shoes") { isAdding = true }.buttonStyle(.main)
                    } else {
                        Button("Add another pair") { isAdding = true }.buttonStyle(.second)
                    }
                    if !model.retired.isEmpty {
                        Text("Retired").font(.headline).padding(.top, 8)
                        ForEach(model.retired) { pair in
                            NavigationLink(value: pair.id) { ShoeCard(pair: pair, checkAt: model.firstCheckFraction, opens: true) }.buttonStyle(.plain)
                        }
                    }
                    Panel(spacing: 12) {
                        Text("Why distance is only a guide").font(.headline)
                        Text(ShoesViewModel.honesty).foregroundStyle(Theme.textSoft)
                        Button("Learn about worn shoes") { showsLesson = true }.buttonStyle(.pill)
                    }
                    SourceList(sources: ShoesViewModel.sources)
                }
                .padding(20)
            }
            .background { Theme.background.ignoresSafeArea() }
            .navigationDestination(for: UUID.self) { ShoeDetailView(id: $0, model: model) }
            .pageBackground()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { app.sheet = nil } } }
            .sheet(isPresented: $isAdding) { AddShoeView(model: model).presentationBackground { Theme.background } }
            .sheet(isPresented: $showsLesson) { LessonView(id: "shoes", app: app).presentationBackground { Theme.background } }
        }
    }
}

/// One pair's distance on a bar that shows where the first look falls.
struct ShoeCard: View {
    let pair: ShoesViewModel.Pair
    let checkAt: Double
    var opens = false

    var body: some View {
        Panel(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(pair.name).font(.headline).multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if opens { Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(Theme.teal).accessibilityHidden(true) }
            }
            if pair.isMain {
                Label("New runs go to this pair", systemImage: "figure.run").font(.caption.bold()).foregroundStyle(Theme.teal)
            }
            Text(pair.distance).font(.headline(44)).foregroundStyle(Theme.text)
            if !pair.isRetired {
                Capsule().fill(Theme.text.opacity(0.14)).frame(height: 10)
                    .overlay {
                        GeometryReader { space in
                            Capsule().fill(pair.isDue ? AnyShapeStyle(Theme.gold) : AnyShapeStyle(Theme.action))
                                .frame(width: pair.fraction == 0 ? 0 : max(10, space.size.width * pair.fraction))
                            Rectangle().fill(Theme.text).frame(width: 2, height: 18).offset(x: space.size.width * checkAt, y: -4)
                        }
                    }
                    .accessibilityHidden(true)
            }
            Text(pair.status).font(.subheadline.bold()).foregroundStyle(pair.isDue ? Theme.gold : Theme.teal)
            Text(pair.detail).font(.subheadline).foregroundStyle(Theme.textSoft).multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ShoeDetailView: View {
    let id: UUID
    let model: ShoesViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var isEditing = false
    @State private var asksToDelete = false

    var body: some View {
        ScrollView {
            if let pair = model.pair(id) {
                VStack(alignment: .leading, spacing: 16) {
                    ShoeCard(pair: pair, checkAt: model.firstCheckFraction)
                    if !pair.isRetired { look(pair) }
                    if !pair.isRetired, !pair.isMain { Button("Use for new runs") { model.makeMain(id) }.buttonStyle(.second) }
                    runs
                    Button("Change name or distance") { isEditing = true }.buttonStyle(.pill)
                    if pair.isRetired {
                        Button("Run in them again") { model.bringBack(id) }.buttonStyle(.pill)
                    } else if !pair.isDue {
                        Button("Retire this pair") { model.retire(id) }.buttonStyle(.pill)
                    }
                    Button("Delete this pair", role: .destructive) { asksToDelete = true }.buttonStyle(.pill)
                }
                .padding(20)
                .sheet(isPresented: $isEditing) { EditShoeView(pair: pair, model: model).presentationBackground { Theme.background } }
                .confirmationDialog("Delete \(pair.name)?", isPresented: $asksToDelete, titleVisibility: .visible) {
                    Button("Delete", role: .destructive) {
                        dismiss()
                        model.delete(id)
                    }
                } message: {
                    Text("Its distance is lost. Your runs stay in Apple Health. If you've only stopped using them, retire them instead.")
                }
            }
        }
        .background { Theme.background.ignoresSafeArea() }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func look(_ pair: ShoesViewModel.Pair) -> some View {
        Panel(spacing: 12) {
            Text(pair.isDue ? "Time for a quick look" : "What to look for").font(.headline).foregroundStyle(pair.isDue ? Theme.gold : Theme.text)
            ForEach(ShoesViewModel.signs, id: \.self) { Label($0, systemImage: "circle.fill").labelStyle(BulletStyle()) }
            if pair.isDue {
                Text("If you notice any of these, it's a good time for a new pair.").foregroundStyle(Theme.textSoft)
                PillPair {
                    Button("They're still good") { model.stillGood(id) }
                    Button("Retire them") { model.retire(id) }
                }
            }
            Text(ShoesViewModel.painNote).font(.footnote).foregroundStyle(Theme.textSoft)
        }
    }

    @ViewBuilder private var runs: some View {
        let recent = model.recentRuns(in: id)
        if !recent.isEmpty {
            Panel(spacing: 12) {
                Text("Latest runs in them").font(.headline)
                ForEach(recent) { run in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(run.day.shortText).font(.subheadline.bold())
                            Text(run.distance).font(.subheadline).foregroundStyle(Theme.textSoft)
                        }
                        Spacer()
                        ShoeMenu(run: run, model: model, title: "Move")
                    }
                }
            }
        }
    }
}

/// Picks the pair for one run.
struct ShoeMenu: View {
    let run: ShoesViewModel.Run
    let model: ShoesViewModel
    let title: String

    var body: some View {
        Menu {
            ForEach(model.pairs + model.retired) { pair in
                Button { model.move(run: run.id, to: pair.id) } label: {
                    if pair.id == run.shoe { Label(pair.name, systemImage: "checkmark") } else { Text(pair.name) }
                }
            }
            Button { model.move(run: run.id, to: nil) } label: {
                if run.shoe == nil { Label("Another pair", systemImage: "checkmark") } else { Text("Another pair") }
            }
        } label: {
            Text(title).font(.subheadline.bold()).foregroundStyle(Theme.text)
                .padding(.horizontal, 18).frame(minHeight: 44)
                .background(Theme.text.opacity(0.16), in: .capsule)
                .overlay { Capsule().strokeBorder(Theme.text.opacity(0.28)) }
        }
        .accessibilityLabel("\(title), \(run.day.shortText), \(run.shoeName)")
    }
}

private struct AddShoeView: View {
    let model: ShoesViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var started = Date.now
    @State private var extra: Double?
    @State private var isMain = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Headline("Add a pair", size: 46)
                    Panel(spacing: 10) {
                        Text("What do you call them?").font(.headline)
                        ShoeField { TextField("Blue everyday pair", text: $name).submitLabel(.done) }
                    }
                    Panel(spacing: 10) {
                        DatePicker("First run in them", selection: $started, in: ...Date.now, displayedComponents: .date).font(.headline)
                        Text(model.preview(since: Day(started)) ?? "New today? Leave the date as it is. Choose an earlier day to count the runs since then.")
                            .font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                    Panel(spacing: 10) {
                        Text("Any other distance on them?").font(.headline)
                        Text("Add walks, or runs the app doesn't know about. A guess is fine, and you can change it later.").font(.subheadline).foregroundStyle(Theme.textSoft)
                        KilometerField(value: $extra)
                    }
                    if !model.pairs.isEmpty {
                        Panel { Toggle("Use for new runs", isOn: $isMain).font(.headline) }
                    }
                    Button("Add this pair") {
                        model.add(name: name, started: Day(started), extraKilometers: extra ?? 0, isMain: isMain)
                        dismiss()
                    }
                    .buttonStyle(.main)
                    .disabled(ShoesViewModel.cleaned(name) == nil)
                    .opacity(ShoesViewModel.cleaned(name) == nil ? 0.5 : 1)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

private struct EditShoeView: View {
    let pair: ShoesViewModel.Pair
    let model: ShoesViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var total: Double?
    private let shown: Double

    init(pair: ShoesViewModel.Pair, model: ShoesViewModel) {
        (self.pair, self.model) = (pair, model)
        shown = (pair.kilometers * 10).rounded() / 10
        _name = State(initialValue: pair.name)
        _total = State(initialValue: shown)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Headline("Change this pair", size: 46)
                    Panel(spacing: 10) {
                        Text("Name").font(.headline)
                        ShoeField { TextField("Name", text: $name).submitLabel(.done) }
                    }
                    Panel(spacing: 10) {
                        Text("Total distance").font(.headline)
                        Text("New runs keep adding to this.").font(.subheadline).foregroundStyle(Theme.textSoft)
                        KilometerField(value: $total)
                    }
                    Button("Save") {
                        model.rename(pair.id, to: name)
                        if let total, total != shown { model.setKilometers(total, on: pair.id) }
                        dismiss()
                    }
                    .buttonStyle(.main)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

private struct KilometerField: View {
    @Binding var value: Double?
    var body: some View {
        ShoeField {
            HStack {
                TextField("0", value: $value, format: .number.precision(.fractionLength(0...1))).keyboardType(.decimalPad).accessibilityLabel("Kilometers")
                Text("km").foregroundStyle(Theme.textSoft).accessibilityHidden(true)
            }
        }
    }
}

private struct ShoeField<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(.horizontal, 14).frame(minHeight: 48)
            .background(Theme.text.opacity(0.08), in: .rect(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.text.opacity(0.28)) }
    }
}
