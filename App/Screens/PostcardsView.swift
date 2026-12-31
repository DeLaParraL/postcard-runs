import RunnerKit
import SwiftUI

/// The collection: postcards that turn over, and a calendar of stamps.
struct PostcardsView: View {
    private enum Page: String { case postcards, stamps }

    @State private var model: PostcardsViewModel
    /// The launch argument "-collection stamps" opens the calendar, for screenshots.
    @State private var page = Page(rawValue: UserDefaults.standard.string(forKey: "collection") ?? "") ?? .postcards
    @State private var opened: Keepsake?
    @State private var showsYear = false
    @State private var routes: RoutePostcardsViewModel
    @State private var sent: PostcardShareModel?
    init(app: AppModel) {
        _model = State(initialValue: PostcardsViewModel(app: app))
        _routes = State(initialValue: RoutePostcardsViewModel(app: app))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Headline("Postcards")
                Picker("Show", selection: $page) {
                    Text("Postcards").tag(Page.postcards)
                    Text("Stamps").tag(Page.stamps)
                }
                .pickerStyle(.segmented)
                switch page {
                case .postcards: collection
                case .stamps: StampCalendarView(model: model)
                }
            }
            .padding(20)
        }
        #if DEBUG
        .defaultScrollAnchor(["middle": .center, "bottom": .bottom][UserDefaults.standard.string(forKey: "scroll") ?? ""] ?? .top)
        #endif
        .pageBackground()
        .sheet(item: $opened) { KeepsakeView(keepsake: $0) }
        .sheet(isPresented: $showsYear) { if let year = model.year { YearView(year: year) } }
        .onAppear {
            // The launch argument "-card front" or "-card back" opens a postcard, for screenshots.
            if UserDefaults.standard.string(forKey: "card") != nil { opened = model.earned.first { !$0.stamps.isEmpty } }
        }
        #if DEBUG
        // The launch argument "-share card" or "-share route" opens the sending page, for screenshots.
        .sheet(isPresented: Binding(get: { sent != nil }, set: { if !$0 { sent = nil } })) { if let sent { PostcardShareView(model: sent) } }
        .task(id: routes.runCount) {
            guard routes.runCount > 0, sent == nil else { return }
            // The launch argument "-year YES" opens the look back at the year.
            if UserDefaults.standard.bool(forKey: "year") { showsYear = true }
            switch UserDefaults.standard.string(forKey: "share") {
            case "card": sent = model.earned.first.map { PostcardShareModel(card: $0.card) }
            case "route":
                await routes.load()
                sent = routes.runs.first.map { PostcardShareModel(run: $0) }
                sent?.message = "Slow and happy. Your turn next!"
                sent?.addsNumbers = true
            default: break
            }
        }
        #endif
    }

    @ViewBuilder private var collection: some View {
        let earned = model.earned
        if let year = model.year {
            TapRow(symbol: "sparkles", tint: Theme.gold, text: "Your \(String(year.year)) in postcards is here", link: "Look back at your year") { showsYear = true }
        }
        Text(model.progressLine).font(.subheadline.bold()).foregroundStyle(Theme.gold)
        if let newest = earned.first {
            Button { opened = newest } label: {
                VStack(alignment: .leading, spacing: 6) {
                    PostcardImage(card: newest.card, height: 230)
                    Text(newest.card.name).font(.headline(32, relativeTo: .title)).foregroundStyle(.white)
                    Text("Earned \(newest.day.dateText)").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                .multilineTextAlignment(.leading)
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
            Text("Tap a postcard to see its story.").font(.subheadline).foregroundStyle(Theme.textSoft)
        } else {
            Text("Five stamps earn a postcard. So does each big first.").foregroundStyle(Theme.textSoft)
        }
        if earned.count > 1 {
            grid {
                ForEach(earned.dropFirst()) { keepsake in
                    Button { opened = keepsake } label: { cell(keepsake.card, note: keepsake.day.dateText, isEarned: true) }.buttonStyle(.plain)
                }
            }
        }
        RoutePostcards(model: routes)
        Text("Still to earn").font(.headline(30, relativeTo: .title2)).padding(.top, 8).accessibilityAddTraits(.isHeader)
        grid { ForEach(model.upcoming) { cell($0, note: $0.how, isEarned: false) } }
        if model.secretsLeft > 0 {
            Text("Secret postcards").font(.headline(30, relativeTo: .title2)).padding(.top, 8).accessibilityAddTraits(.isHeader)
            Text("You'll find out how to earn one when it happens.").font(.subheadline).foregroundStyle(Theme.textSoft)
            grid { ForEach(0..<model.secretsLeft, id: \.self) { mystery(number: $0) } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(model.secretsLeft) secret \(model.secretsLeft == 1 ? "postcard" : "postcards") left to find")
        }
    }

    private func grid(@ViewBuilder _ content: () -> some View) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14, alignment: .top)], alignment: .leading, spacing: 18, content: content)
    }

    private func mystery(number: Int) -> some View {
        Text("???").font(.headline(46, relativeTo: .largeTitle)).foregroundStyle(.white.opacity(0.85))
            .frame(maxWidth: .infinity).frame(height: 112)
            .background(LinearGradient(colors: [[Theme.plum, Theme.glow], [Theme.night, Theme.plum], [Theme.glow, Theme.plum]][number % 3], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.dash, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])) }
    }

    private func cell(_ card: Postcard, note: String, isEarned: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            PostcardImage(art: card.art, description: isEarned ? card.artDescription : "Not earned yet", height: 112, banner: card.banner)
                .saturation(isEarned ? 1 : 0.2).opacity(isEarned ? 1 : 0.3)
                .overlay { if !isEarned { Image(systemName: "lock.fill").font(.title2).accessibilityHidden(true) } }
            Text(card.name).font(.headline(22, relativeTo: .headline)).foregroundStyle(isEarned ? .white : Theme.gold)
            Text(note).font(.caption).foregroundStyle(Theme.textSoft)
        }
        .multilineTextAlignment(.leading)
        .accessibilityElement(children: .combine)
    }
}

/// One postcard, picture first. Turning it over shows when and how it was earned.
struct KeepsakeView: View {
    let keepsake: Keepsake
    @State private var isTurned = UserDefaults.standard.string(forKey: "card") == "back"
    @State private var isSending = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Headline(keepsake.card.name, size: 46)
                Button(action: turn) {
                    ZStack {
                        front.opacity(isTurned ? 0 : 1).accessibilityHidden(isTurned)
                        back.opacity(isTurned ? 1 : 0).accessibilityHidden(!isTurned)
                            // Without this the back would read as a mirror image.
                            .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                    }
                    .rotation3DEffect(.degrees(isTurned && !reduceMotion ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
                    .shadow(color: .black.opacity(0.45), radius: 22, y: 16)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Turns the postcard over")
                Button(isTurned ? "See the picture" : "Turn it over", action: turn).buttonStyle(.main)
                Button("Send this postcard", systemImage: "paperplane.fill") { isSending = true }.buttonStyle(.second)
                Button("Done") { dismiss() }.buttonStyle(.second)
            }
            .multilineTextAlignment(.center)
            .padding(24).padding(.top, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .pageBackground()
        .sensoryFeedback(.impact(weight: .light), trigger: isTurned)
        .sheet(isPresented: $isSending) { PostcardShareView(model: PostcardShareModel(card: keepsake.card)) }
    }

    private func turn() { withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.7)) { isTurned.toggle() } }

    private var front: some View {
        PostcardImage(card: keepsake.card, height: 238)
            .padding(10).background(Theme.paper, in: .rect(cornerRadius: 20))
    }

    private var back: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(keepsake.backLine).font(.headline)
                    Text("Earned \(keepsake.day.dateText)").font(.subheadline)
                }
                Spacer(minLength: 8)
                postmark
            }
            if keepsake.stamps.isEmpty {
                Text(keepsake.card.isRace ? "You trained for it, and you crossed the line." : keepsake.card.isSecret ? "You found a secret postcard." : "Your first time. It only happens once.").font(.headline(24, relativeTo: .title3)).padding(.top, 6)
            } else {
                HStack(alignment: .top, spacing: 6) {
                    ForEach(keepsake.stamps) { stamp in
                        VStack(spacing: 2) {
                            StampFace(stamp: stamp.stamp).shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                            Text(stamp.source.name).font(.caption.bold())
                            Text(stamp.day.shortText).font(.caption2)
                        }
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(stamp.source.name) stamp\(stamp.isGold ? ", gold edge" : ""), \(stamp.day.shortText)")
                    }
                }
            }
        }
        .foregroundStyle(Theme.plum)
        .multilineTextAlignment(.leading)
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 258, alignment: .topLeading)
        .background(Theme.paper, in: .rect(cornerRadius: 20))
    }

    private var postmark: some View {
        Image(systemName: "figure.run").font(.title3)
            .frame(width: 50, height: 50)
            .overlay { Circle().strokeBorder(lineWidth: 2) }
            .overlay { Circle().inset(by: 4).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 2])) }
            .foregroundStyle(Theme.glow.opacity(0.75))
            .rotationEffect(.degrees(-14))
            .accessibilityHidden(true)
    }
}

/// A month of stamps. Days without one are plain numbers, never marked as missed.
struct StampCalendarView: View {
    let model: PostcardsViewModel
    @State private var picked: DatedStamp?
    @Environment(\.calendar) private var calendar

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5, alignment: .top), count: 7)

    var body: some View {
        let month = model.month
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                arrow("chevron.left", label: "Earlier month", isOn: model.canGoBack) { model.goBack() }
                VStack(spacing: 2) {
                    Text(month.first.monthText).font(.headline(28, relativeTo: .title2)).foregroundStyle(.white)
                    Text(model.monthSummary).font(.subheadline).foregroundStyle(Theme.textSoft)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                arrow("chevron.right", label: "Later month", isOn: model.canGoForward) { model.goForward() }
            }
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(0..<7, id: \.self) { index in
                    Text(calendar.veryShortWeekdaySymbols[(index + calendar.firstWeekday - 1) % 7])
                        .font(.caption.bold()).foregroundStyle(Theme.textSoft).accessibilityHidden(true)
                }
                ForEach(0..<month.leadingBlanks(firstWeekday: calendar.firstWeekday), id: \.self) { index in
                    Color.clear.frame(height: 1).id("blank-\(index)").accessibilityHidden(true)
                }
                ForEach(month.days, id: \.number) { day in
                    if let stamp = month.stamps[day.number] { stampButton(stamp, number: month.number(of: day)) } else {
                        Text("\(month.number(of: day))").font(.callout).foregroundStyle(Theme.dash)
                            .frame(maxWidth: .infinity, minHeight: 56).minimumScaleFactor(0.5)
                            .accessibilityHidden(true)
                    }
                }
            }
            if let stamp = picked ?? latest(in: month) { story(stamp) }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onChange(of: month.first) { picked = nil }
        .sensoryFeedback(.selection, trigger: picked)
    }

    private func latest(in month: StampMonth) -> DatedStamp? { month.stamps.max { $0.key < $1.key }?.value }

    private func stampButton(_ stamp: DatedStamp, number: Int) -> some View {
        Button { picked = stamp } label: {
            VStack(spacing: 2) {
                StampFace(stamp: stamp.stamp)
                    .scaleEffect(picked == stamp ? 1.12 : 1)
                    .shadow(color: picked == stamp ? Theme.gold.opacity(0.9) : .clear, radius: 6)
                Text("\(number)").font(.caption2).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(stamp.day.longText), \(stamp.picture.name), \(stamp.source.name) stamp\(stamp.isGold ? ", gold edge" : "")")
    }

    private func story(_ stamp: DatedStamp) -> some View {
        Panel {
            HStack(spacing: 14) {
                StampFace(stamp: stamp.stamp).frame(width: 74).rotationEffect(.degrees(-4)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(stamp.picture.name).font(.headline(24, relativeTo: .headline)).foregroundStyle(Theme.gold)
                    Text(stamp.day.longText).font(.subheadline.bold()).foregroundStyle(.white)
                    Text(model.story(of: stamp)).font(.subheadline).foregroundStyle(Theme.textSoft)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func arrow(_ icon: String, label: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).font(.headline).frame(width: 44, height: 44).contentShape(.rect) }
            .foregroundStyle(.white).opacity(isOn ? 1 : 0.25).disabled(!isOn).accessibilityLabel(label)
    }
}
