import Charts
import RunnerKit
import SwiftUI

/// A look back at one run, from what the Watch saved in Apple Health.
struct RecapView: View {
    let app: AppModel
    @State private var model: RecapViewModel
    @State private var routes: RoutePostcardsViewModel
    @State private var shoes: ShoesViewModel
    @State private var sending: RouteRun?
    init(day: Day, app: AppModel) {
        self.app = app
        _model = State(initialValue: RecapViewModel(day: day, app: app))
        _routes = State(initialValue: RoutePostcardsViewModel(app: app))
        _shoes = State(initialValue: ShoesViewModel(app: app))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Headline(model.title, size: 52)
                        Text(model.subtitle).foregroundStyle(Theme.textSoft)
                    }
                    if let note = model.note { Panel { Text(note) } }
                    stats
                    if !model.isLoading { HardRunPanel(day: model.day, app: app, detail: model.detail) }
                    if !model.highlights.isEmpty {
                        Panel(spacing: 12) {
                            Text("Worth celebrating").font(.headline).foregroundStyle(Theme.gold)
                            ForEach(model.highlights, id: \.self) { Label($0, systemImage: "star.fill").labelStyle(BulletStyle()) }
                        }
                    }
                    if let run = routes.run(on: model.day) {
                        Button { sending = run } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                RunPicture(art: run.art, day: run.day).frame(height: 200).clipShape(.rect(cornerRadius: 22))
                                Label("Send this run as a postcard", systemImage: "paperplane.fill").font(.subheadline.bold()).foregroundStyle(Theme.teal)
                            }
                        }
                        .buttonStyle(.plain)
                    } else if routes.canOffer, !routes.isOn {
                        RouteOffer(model: routes)
                    }
                    heartRate
                    if let run = shoes.run(on: model.day) {
                        Panel {
                            HStack {
                                Label(run.shoeName, systemImage: "shoe.2.fill").font(.headline)
                                Spacer(minLength: 8)
                                ShoeMenu(run: run, model: shoes, title: "Change")
                            }
                        }
                    }
                    Panel(spacing: 6) {
                        Text("For next time").font(.headline)
                        Text(model.nextTime).foregroundStyle(Theme.textSoft)
                    }
                    Button("Done") { app.sheet = nil }.buttonStyle(.main)
                }
                .padding(20)
            }
            #if DEBUG
            .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : UserDefaults.standard.string(forKey: "scroll") == "middle" ? .center : .top)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { app.sheet = nil } } }
        }
        .task { await model.load() }
        .task { await routes.load(only: model.day) }
        .sheet(item: $sending) { PostcardShareView(model: PostcardShareModel(run: $0)) }
    }

    private var stats: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .top)], spacing: 12) {
            ForEach(model.stats) { stat in
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: stat.symbol).font(.headline).foregroundStyle(Theme.teal).accessibilityHidden(true)
                    Text(stat.value).font(.headline(34, relativeTo: .title)).foregroundStyle(.white).minimumScaleFactor(0.7).lineLimit(1)
                    Text(stat.name).font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
                .padding(16)
                .background(Theme.plum.opacity(0.85), in: .rect(cornerRadius: 22))
                .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.14)) }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private var heartRate: some View {
        if model.isLoading {
            Panel { ProgressView("Getting your heart rate").frame(maxWidth: .infinity) }
        } else if model.showsChart {
            Panel(spacing: 12) {
                Text("Your heart rate").font(.headline)
                Chart(model.heartRate) { beat in
                    AreaMark(x: .value("Minute", beat.minute), yStart: .value("Low", model.chartRange.lowerBound), yEnd: .value("Heart rate", beat.rate))
                        .foregroundStyle(LinearGradient(colors: [Theme.pink.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Minute", beat.minute), y: .value("Heart rate", beat.rate))
                        .foregroundStyle(Theme.pink).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                }
                .chartYScale(domain: model.chartRange)
                .chartXAxisLabel("Minutes").chartYAxisLabel("Beats a minute")
                .frame(height: 190)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.chartDescription)
                Text("It rises as you warm up and settles as you cool down. Heat, stress, coffee and poor sleep can all push it up.")
                    .font(.subheadline).foregroundStyle(Theme.textSoft)
            }
            if !model.zoneTimes.isEmpty { zoneTimes }
        } else if let missing = model.missingChart {
            Panel { Label(missing, systemImage: "heart.slash").foregroundStyle(Theme.textSoft) }
        }
    }

    private var zoneTimes: some View {
        Panel(spacing: 12) {
            Text("Time in each zone").font(.headline)
            ForEach(model.zoneTimes) { time in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("\(time.zone.number). \(time.zone.name)").font(.subheadline.bold())
                        Spacer()
                        Text("\(time.minutes) min").font(.subheadline.bold())
                    }
                    Capsule().fill(.white.opacity(0.14)).frame(height: 8)
                        .overlay(alignment: .leading) {
                            GeometryReader { space in
                                Capsule().fill(Theme.zone(time.zone.number)).frame(width: space.size.width * time.share)
                            }
                        }
                        .accessibilityHidden(true)
                    Text(time.range.prefix(1).uppercased() + time.range.dropFirst()).font(.caption).foregroundStyle(Theme.textSoft)
                }
                .accessibilityElement(children: .combine)
            }
            if let note = model.zoneNote { Text(note).font(.subheadline).foregroundStyle(Theme.textSoft) }
        }
    }
}
