import RunnerKit
import SwiftUI

/// "Your year in postcards", shown in December and January.
struct YearView: View {
    @State private var model: YearShareModel
    @State private var file: PostcardFile?
    @State private var saved: Bool?
    @Environment(\.dismiss) private var dismiss
    init(year: YearInPostcards) { _model = State(initialValue: YearShareModel(year: year)) }
    private var year: YearInPostcards { model.year }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Headline("Your \(String(year.year)) in postcards", size: 50)
                    if !year.collage.isEmpty {
                        YearCollage(tiles: year.collage).clipShape(.rect(cornerRadius: 22))
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .top)], spacing: 12) {
                        ForEach(year.facts) { fact in
                            VStack(alignment: .leading, spacing: 4) {
                                Image(systemName: fact.symbol).font(.headline).foregroundStyle(Theme.teal).accessibilityHidden(true)
                                Text(fact.value).font(.headline(44, relativeTo: .largeTitle)).foregroundStyle(.white)
                                Text(fact.name).font(.subheadline).foregroundStyle(Theme.textSoft)
                            }
                            .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
                            .padding(16)
                            .background(Theme.plum.opacity(0.85), in: .rect(cornerRadius: 22))
                            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.14)) }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    if year.brightestMonth != nil || !year.numbers.isEmpty {
                        Panel(spacing: 8) {
                            if let month = year.brightestMonth { Label("\(month) was your brightest month.", systemImage: "sun.max.fill").labelStyle(BulletStyle()) }
                            if !year.numbers.isEmpty { Label("Your Watch recorded \(year.numbers.joined(separator: " and ")).", systemImage: "applewatch").labelStyle(BulletStyle()) }
                        }
                    }
                    Text("Share your year").font(.headline(30, relativeTo: .title2)).padding(.top, 8).accessibilityAddTraits(.isHeader)
                    YearPrint(model: model)
                        .frame(width: YearPrint.size.width, height: YearPrint.size.height)
                        .scaleEffect(0.8).frame(width: YearPrint.size.width * 0.8, height: YearPrint.size.height * 0.8)
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 12)
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore).accessibilityLabel("The picture to share. \(model.spoken)")
                    Panel(spacing: 10) {
                        if !year.numbers.isEmpty { Toggle("Add distance and time", isOn: $model.addsNumbers).tint(Theme.pink) }
                        Text("Nothing about your health is added.\(model.hasSecrets ? " Secret postcards show as ???, so your friends can still be surprised." : "")")
                            .font(.subheadline).foregroundStyle(Theme.textSoft)
                    }
                    if let file {
                        ShareLink(item: file, preview: SharePreview(year.title)) { Label("Share my year", systemImage: "square.and.arrow.up") }.buttonStyle(.main)
                        Button(saved == true ? "Saved" : "Save to photos", systemImage: saved == true ? "checkmark" : "photo") { Task { saved = await PhotoSaver.save(file.png) } }
                            .buttonStyle(.second).disabled(saved == true)
                        if saved == false { Text("The picture couldn't be saved. You can allow adding photos for this app in the Settings app, under Privacy & Security, Photos.").font(.subheadline) }
                    } else {
                        ProgressView("Getting your picture ready").frame(maxWidth: .infinity, minHeight: 56)
                    }
                }
                .padding(20)
            }
            #if DEBUG
            .defaultScrollAnchor(UserDefaults.standard.string(forKey: "scroll") == "bottom" ? .bottom : .top)
            #endif
            .background { Theme.background.ignoresSafeArea() }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .task(id: model.addsNumbers) {
            (file, saved) = (nil, nil)
            try? await Task.sleep(for: .milliseconds(200))
            if !Task.isCancelled { file = YearPrint.file(of: model) }
        }
    }
}

/// Postcards side by side, three to a row. An empty place is a secret.
struct YearCollage: View {
    let tiles: [Postcard?]
    init(tiles: [Postcard?]) { self.tiles = tiles }

    var body: some View {
        let columns = tiles.count < 3 ? max(tiles.count, 1) : tiles.count == 4 ? 2 : 3
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(Array(stride(from: 0, to: tiles.count, by: columns)), id: \.self) { start in
                // A short last row stretches to fill the width.
                HStack(spacing: 4) {
                    ForEach(start..<min(start + columns, tiles.count), id: \.self) { index in
                        Color.clear.frame(height: tiles.count == 1 ? 220 : 104).overlay {
                            if let card = tiles[index] {
                                Image(card.art).resizable().scaledToFill()
                            } else {
                                LinearGradient(colors: [Theme.plum, Theme.glow], startPoint: .topLeading, endPoint: .bottomTrailing)
                                Text("???").font(.headline(34)).foregroundStyle(.white)
                            }
                        }
                        .clipped()
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Postcards from the year: \(tiles.map { $0?.name ?? "a secret" }.joined(separator: ", "))")
    }
}

/// The picture that is shared, 1080 by 1350 pixels.
struct YearPrint: View {
    static let size = CGSize(width: 360, height: 450)
    let model: YearShareModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            YearCollage(tiles: model.tiles).frame(width: 328).clipShape(.rect(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 2) {
                Text(model.year.title).font(.headline(32)).lineLimit(1).minimumScaleFactor(0.6)
                Text(model.lines.joined(separator: " · ")).font(.system(size: 13, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Label("Postcard Runs", systemImage: "figure.run").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.glow)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Theme.plum)
        .padding(16)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
        .background(Theme.paper)
        .dynamicTypeSize(.large)
    }

    @MainActor static func file(of model: YearShareModel) -> PostcardFile? {
        let renderer = ImageRenderer(content: YearPrint(model: model))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage?.pngData().map { PostcardFile(png: $0) }
    }
}
