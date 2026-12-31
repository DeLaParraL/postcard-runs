import RunnerKit
import SwiftUI

/// The heat note on Today, or a one-time offer to turn it on.
struct HeatNote: View {
    /// Advice comes before the buttons. The offer to turn it on can wait until after them.
    enum Part { case advice, offer }
    let app: AppModel
    let part: Part
    @State private var model: HeatViewModel
    @State private var showsHeat = UserDefaults.standard.string(forKey: "page") == "heat"

    init(app: AppModel, part: Part) {
        self.app = app
        self.part = part
        _model = State(initialValue: HeatViewModel(app: app, now: Self.now))
    }

    /// The launch argument "-hour 14" picks the hour, for screenshots.
    static func now() -> Date {
        #if DEBUG
        let hour = UserDefaults.standard.integer(forKey: "hour")
        if hour > 0 { return Calendar.current.startOfDay(for: .now).addingTimeInterval(Double(hour) * 3600) }
        #endif
        return .now
    }

    var body: some View {
        if part == .advice, let line = model.line {
            TapRow(symbol: model.advice?.level.symbol, tint: model.advice?.level.color ?? Theme.gold, text: line, link: "Running in the heat") { showsHeat = true }
                .sheet(isPresented: $showsHeat) { HeatView(model: model).presentationBackground { Theme.background } }
            if let credit = model.credit { WeatherCreditView(credit: credit) }
        } else if part == .offer, model.line == nil, model.canOffer {
            Panel(spacing: 12) {
                Label("Want a heads-up on hot days?", systemImage: "sun.max.fill").font(.headline)
                Text("The app can tell you when to slow down or wait for a cooler hour. It uses your approximate location to get the forecast from Apple, and doesn't save it.")
                    .foregroundStyle(Theme.textSoft)
                PillPair {
                    Button("Turn on") { Task { await app.setUsesWeather(true) } }
                    Button("No thanks") { Task { await app.setUsesWeather(false) } }
                }
            }
        }
    }
}

struct HeatView: View {
    let model: HeatViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Headline(model.title, size: 46).padding(.top, 12)
                if let line = model.line { Text(line) }
                Panel {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "cross.case.fill").font(.title3).foregroundStyle(Theme.gold).accessibilityHidden(true)
                        Text(HeatViewModel.warning)
                    }
                }
                if !model.hours.isEmpty {
                    Panel(spacing: 10) {
                        Text("How it will feel today").font(.headline)
                        ForEach(model.hours, content: row)
                        if let credit = model.credit { WeatherCreditView(credit: credit) }
                    }
                }
                Panel(spacing: 10) {
                    Text("What helps").font(.headline)
                    ForEach(HeatViewModel.tips, id: \.self) { Label($0, systemImage: "checkmark").labelStyle(BulletStyle()) }
                }
                Text(HeatViewModel.honesty).font(.footnote).foregroundStyle(Theme.textSoft)
                SourceList(sources: HeatViewModel.sources)
                Button("Got it") { dismiss() }.buttonStyle(.main)
            }
            .padding(20)
        }
    }

    private func row(_ hour: HeatViewModel.HourRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(hour.time)
                Spacer()
                Text(hour.level.name).foregroundStyle(Theme.textSoft)
                Text(hour.feelsLike).bold()
            }
            .font(.subheadline)
            Capsule().fill(Theme.text.opacity(0.14)).frame(height: 6)
                .overlay(alignment: .leading) {
                    GeometryReader { space in Capsule().fill(hour.level.color).frame(width: space.size.width * hour.share) }
                }
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Apple's mark and the link to its weather sources, which its terms require.
struct WeatherCreditView: View {
    let credit: WeatherCredit

    var body: some View {
        Link(destination: credit.legalPage) {
            HStack(spacing: 8) {
                AsyncImage(url: credit.mark) { $0.resizable().scaledToFit() } placeholder: { Text(credit.name).bold() }
                    .frame(height: 14)
                Text("Adjusted by this app. Weather sources").underline()
            }
            .font(.caption).foregroundStyle(Theme.textSoft)
            .frame(minHeight: 32)
            .contentShape(.rect)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(credit.name), adjusted by this app. Weather sources")
        .accessibilityAddTraits(.isLink)
    }
}

/// "Why did that feel hard?" in the recap of a tough run.
struct HardRunPanel: View {
    let app: AppModel
    let detail: RunDetail?
    @State private var model: HardRunViewModel
    init(day: Day, app: AppModel, detail: RunDetail?) {
        self.app = app
        self.detail = detail
        _model = State(initialValue: HardRunViewModel(day: day, app: app))
    }

    var body: some View {
        if model.isShown {
            Panel(spacing: 14) {
                Text("Why did that feel hard?").font(.headline).foregroundStyle(Theme.gold)
                Text(HardRunViewModel.warning).font(.subheadline)
                if model.canReportProblem { Button("Something's wrong") { app.sheet = .checkIn }.buttonStyle(.pill) }
                if let summary = model.summary(detail) { Text(summary) }
                ForEach(model.rows(detail)) { row in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: row.symbol).foregroundStyle(Theme.teal).frame(width: 26).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(row.title).font(.headline)
                            Text(row.text).font(.subheadline).foregroundStyle(Theme.textSoft)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                if let credit = model.credit(detail) { WeatherCreditView(credit: credit) }
                if let missing = model.missing(detail) { Text(missing).font(.footnote).foregroundStyle(Theme.textSoft) }
            }
        }
    }
}

extension HeatLevel {
    var name: String {
        switch self { case .mild: "Good to run"; case .warm: "Warm"; case .hot: "Hot"; case .tooHot: "Too hot" }
    }
    var symbol: String {
        switch self { case .mild: "clock.fill"; case .warm: "sun.max.fill"; case .hot: "thermometer.sun.fill"; case .tooHot: "exclamationmark.triangle.fill" }
    }
    var color: Color {
        switch self { case .mild: Theme.teal; case .warm: Theme.gold; case .hot: Theme.orange; case .tooHot: Theme.pink }
    }
}
