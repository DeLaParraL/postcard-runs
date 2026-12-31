import CoreTransferable
import Photos
import RunnerKit
import SwiftUI
import UniformTypeIdentifiers

/// The finished picture. Only the pixels are shared, with no place or health data attached.
struct PostcardFile: Transferable, Equatable {
    let png: Data
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
            .suggestedFileName("postcard.png")
    }
}

/// Adds a message to a postcard, then hands it to the iPhone's share sheet.
struct PostcardShareView: View {
    @State private var model: PostcardShareModel
    @State private var file: PostcardFile?
    @State private var saved: SaveState = .notYet
    @FocusState private var isWriting: Bool
    @Environment(\.dismiss) private var dismiss
    private enum SaveState { case notYet, saved, refused }

    init(model: PostcardShareModel) { _model = State(initialValue: model) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Headline("Send a postcard", size: 46)
                    PostcardPrint(model: model)
                        .frame(width: PostcardPrint.size.width, height: PostcardPrint.size.height)
                        .scaleEffect(0.86).frame(width: PostcardPrint.size.width * 0.86, height: PostcardPrint.size.height * 0.86)
                        .compositingGroup()
                        .shadow(color: .black.opacity(0.35), radius: 12, y: 8)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore).accessibilityLabel("Your postcard. \(model.spoken)")
                    Panel(spacing: 12) {
                        Text("Your message").font(.headline)
                        TextField("Wish you were here", text: $model.message)
                            .focused($isWriting).submitLabel(.done).onSubmit { isWriting = false }
                            .padding(12).background(Theme.text.opacity(0.12), in: .rect(cornerRadius: 8))
                        if !model.numbers.isEmpty {
                            Toggle("Add distance and time", isOn: $model.addsNumbers).tint(Theme.pink)
                            Text("Off unless you choose it. Heart rate is never added.").font(.subheadline).foregroundStyle(Theme.textSoft)
                        }
                    }
                    if let file {
                        ShareLink(item: file, preview: SharePreview(model.title)) { Label("Send it", systemImage: "square.and.arrow.up") }.buttonStyle(.main)
                    } else {
                        ProgressView("Getting your postcard ready").frame(maxWidth: .infinity, minHeight: 56)
                    }
                    strava
                }
                .padding(20)
            }
            #if DEBUG
            .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
            #endif
            .scrollDismissesKeyboard(.interactively)
            .pageBackground(Theme.postcards)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        // Draws the picture again a moment after the last change.
        .task(id: [model.trimmedMessage, model.numbersLine ?? ""]) {
            (file, saved) = (nil, .notYet)
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled { file = PostcardPrint.file(of: model) }
        }
    }

    private var strava: some View {
        Panel(spacing: 12) {
            Text("Put it on Strava").font(.headline)
            Text("Strava doesn't let other apps add pictures to a run, so this part is yours:").font(.subheadline).foregroundStyle(Theme.textSoft)
            ForEach(Array(PostcardShareModel.stravaSteps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(index + 1)").font(.subheadline.bold()).foregroundStyle(Theme.gold)
                    Text(step)
                }
                .accessibilityElement(children: .combine)
            }
            PillPair {
                Button(saved == .saved ? "Saved" : "Save to photos", systemImage: saved == .saved ? "checkmark" : "photo") { Task { await save() } }
                    .disabled(file == nil || saved == .saved)
                Link("Open Strava", destination: URL(string: "https://www.strava.com")!)
            }
            if saved == .refused {
                Text("The postcard couldn't be saved. You can allow adding photos for this app in the Settings app, under Privacy & Security, Photos.").font(.subheadline)
            }
            Text(PostcardShareModel.stravaSync).font(.subheadline).foregroundStyle(Theme.textSoft)
        }
    }

    private func save() async {
        guard let png = file?.png else { return }
        saved = await PhotoSaver.save(png) ? .saved : .refused
    }
}

/// Adds one picture to the photo library. It can't see any other photo.
enum PhotoSaver {
    // Photos runs the change on its own queue, so this must stay off the main actor.
    nonisolated static func save(_ png: Data) async -> Bool {
        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: nil)
            }
            return true
        } catch { return false }
    }
}

/// The postcard as it is sent: 1080 by 1350 pixels, a shape that feeds show in full.
struct PostcardPrint: View {
    static let size = CGSize(width: 360, height: 450)
    let model: PostcardShareModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            picture.frame(width: 328, height: 300).clipShape(.rect(cornerRadius: 2))
            VStack(alignment: .leading, spacing: 4) {
                Text(model.title).font(.headline(30)).lineLimit(1).minimumScaleFactor(0.6)
                if !model.trimmedMessage.isEmpty { Text(model.trimmedMessage).font(.system(size: 17, weight: .medium, design: .serif)).italic().lineLimit(2).minimumScaleFactor(0.7) }
                if let numbers = model.numbersLine { Text(numbers).font(.system(size: 15, weight: .bold)) }
                Spacer(minLength: 0)
                Label("Postcard Runs", systemImage: "figure.run").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.glow)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Theme.plum)
        .padding(16)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
        .background { Paper() }
        // The picture must come out the same whatever text size the iPhone uses.
        .dynamicTypeSize(.large)
    }

    @ViewBuilder private var picture: some View {
        switch model.picture {
        case .art(let name, _):
            Image(name).resizable().scaledToFill().frame(width: 328, height: 300)
                .overlay(alignment: .bottomLeading) { if let banner = model.banner { PostcardBanner(text: banner).scaleEffect(1.2, anchor: .bottomLeading) } }
        case .run(let art, let day): RunPicture(art: art, day: day)
        }
    }

    @MainActor static func file(of model: PostcardShareModel) -> PostcardFile? {
        let renderer = ImageRenderer(content: PostcardPrint(model: model))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage?.pngData().map { PostcardFile(png: $0) }
    }
}

/// Postcards drawn from the runner's own routes, or the offer to start.
struct RoutePostcards: View {
    let model: RoutePostcardsViewModel
    @State private var sending: RouteRun?

    var body: some View {
        if model.canOffer {
            VStack(alignment: .leading, spacing: 14) {
                Text("From your own runs").font(.headline(30, relativeTo: .title2)).accessibilityAddTraits(.isHeader)
                if !model.isOn {
                    RouteOffer(model: model)
                }
                if !model.isOn && model.runs.isEmpty {
                    EmptyView()
                } else if model.isLoading && model.runs.isEmpty {
                    ProgressView("Drawing your routes").frame(maxWidth: .infinity)
                } else if model.runs.isEmpty {
                    if let note = model.note { RouteNote(text: note, model: model) }
                } else {
                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(model.runs) { run in
                                Button { sending = run } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        RunPicture(art: run.art, day: run.day).frame(width: 164, height: 164).postcardEdge(6)
                                        Text(run.title).font(.headline(22, relativeTo: .headline)).foregroundStyle(Theme.text)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .scrollIndicators(.hidden).scrollClipDisabled()
                    Text("Tap one to send it.").font(.subheadline).foregroundStyle(Theme.textSoft)
                }
            }
            .task(id: model.runCount) { await model.load() }
            .sheet(item: $sending) { PostcardShareView(model: PostcardShareModel(run: $0)) }
        }
    }
}

struct RouteOffer: View {
    let model: RoutePostcardsViewModel
    var body: some View {
        Panel(spacing: 12) {
            Label("Turn your route into a postcard", systemImage: "point.topleft.down.to.point.bottomright.curvepath").font(.headline)
            Text(RoutePostcardsViewModel.promise).font(.subheadline).foregroundStyle(Theme.textSoft)
            if let note = model.note { Label(note, systemImage: "exclamationmark.circle").font(.subheadline.bold()) }
            Button { Task { await model.turnOn() } } label: {
                if model.isTurningOn { ProgressView().tint(Theme.ink) } else { Text("Draw my routes") }
            }
            .buttonStyle(.main).disabled(model.isTurningOn)
            Text("Apple will ask for your permission next. You can say no, or stop later in settings.").font(.subheadline).foregroundStyle(Theme.textSoft)
        }
    }
}

/// Why there is no picture yet, with a way to look again.
struct RouteNote: View {
    let text: String
    let model: RoutePostcardsViewModel
    var body: some View {
        Panel(spacing: 12) {
            Label("No route to draw yet", systemImage: "point.topleft.down.to.point.bottomright.curvepath").font(.headline)
            Text(text).font(.subheadline).foregroundStyle(Theme.textSoft)
            Button("Look again") { Task { await model.load() } }.buttonStyle(.pill)
        }
    }
}

/// Early runs beside recent ones.
struct ThenAndNowCard: View {
    let comparison: ThenAndNow?

    var body: some View {
        Panel(spacing: 14) {
            Label("Then and now", systemImage: "clock.arrow.circlepath").font(.headline).foregroundStyle(Theme.gold)
            if let comparison {
                Text(comparison.title).font(.headline(34, relativeTo: .title))
                HStack(alignment: .top, spacing: 12) {
                    column(comparison.thenLabel, rows: comparison.rows.map { ($0.name, $0.then, $0.symbol) }, tint: Theme.textSoft)
                    column(comparison.nowLabel, rows: comparison.rows.map { ($0.name, $0.now, $0.symbol) }, tint: comparison.isBetter ? Theme.teal : Theme.text)
                }
                Text(comparison.explanation).font(.subheadline).foregroundStyle(Theme.textSoft)
            } else {
                Text("Once you've been running for about two months, your early runs show up here beside your recent ones.").foregroundStyle(Theme.textSoft)
            }
        }
    }

    private func column(_ label: String, rows: [(name: String, value: String, symbol: String)], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(label).font(.subheadline.bold()).foregroundStyle(tint)
            ForEach(rows, id: \.name) { row in
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.value).font(.headline(28, relativeTo: .title2)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.6)
                    Text(row.name).font(.caption).foregroundStyle(Theme.textSoft)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Theme.text.opacity(0.07), in: .rect(cornerRadius: 4))
    }
}
