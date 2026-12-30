import RunnerKit
import SwiftUI

struct LessonView: View {
    @State private var model: LessonViewModel?
    @Environment(\.dismiss) private var dismiss

    init(id: String, app: AppModel) { _model = State(initialValue: LessonViewModel(id: id, app: app)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let model {
                    VStack(alignment: .leading, spacing: 18) {
                        switch model.step {
                        case .reading: reading(model)
                        case .question: question(model)
                        }
                    }
                    .padding(20)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if model?.step == .question { Button("Back") { model?.backToReading() } } else { Button("Close") { dismiss() } }
                }
            }
        }
    }

    @ViewBuilder private func reading(_ model: LessonViewModel) -> some View {
        Headline(model.lesson.title, size: 46)
        if let figure = model.lesson.figure {
            LessonFigure(figure: figure)
        } else {
            PostcardImage(art: model.lesson.art, description: "", height: 170).accessibilityHidden(true)
        }
        ForEach(model.lesson.paragraphs, id: \.self) { Text($0).lineSpacing(4) }
        Button("Next") { model.showQuestion() }.buttonStyle(.main)
    }

    @ViewBuilder private func question(_ model: LessonViewModel) -> some View {
        Text("One quick question").font(.headline(21, relativeTo: .title3)).foregroundStyle(Theme.gold)
        Headline(model.lesson.question.prompt, size: 42)
        ForEach(Array(model.lesson.question.answers.enumerated()), id: \.offset) { index, answer in
            ChoiceButton(title: answer, isSelected: model.chosen == index) { model.choose(index) }
        }
        if let feedback = model.feedback { Text(feedback) }
        if model.isCorrect { Button(model.finishTitle) { model.finish() }.buttonStyle(.main) }
    }
}

/// Sketches of an idea, not measurements, so they have no numbers on them.
struct LessonFigure: View {
    let figure: Lesson.Figure

    var body: some View {
        Panel {
            Canvas { context, size in
                func path(_ points: [(Double, Double)]) -> Path {
                    var path = Path()
                    let places = points.map { CGPoint(x: $0.0 * size.width, y: $0.1 * size.height) }
                    guard let first = places.first else { return path }
                    path.move(to: first)
                    for (from, to) in zip(places, places.dropFirst()) {
                        let middle = (from.x + to.x) / 2
                        path.addCurve(to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y))
                    }
                    return path
                }
                let line = StrokeStyle(lineWidth: 4, lineCap: .round)
                switch figure {
                case .walkBreaks:
                    context.stroke(path([(0.02, 0.9), (0.42, 0.12)]), with: .color(Theme.softPink), style: line)
                    context.stroke(path([(0.02, 0.92), (0.18, 0.6), (0.3, 0.8), (0.45, 0.56), (0.57, 0.76), (0.72, 0.53), (0.84, 0.72), (0.98, 0.5)]), with: .color(Theme.teal), style: line)
                case .recovery:
                    var base = Path()
                    base.move(to: CGPoint(x: 0, y: size.height * 0.5))
                    base.addLine(to: CGPoint(x: size.width, y: size.height * 0.5))
                    context.stroke(base, with: .color(Theme.dash), style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
                    context.stroke(path([(0.02, 0.5), (0.35, 0.5), (0.52, 0.88), (0.82, 0.18), (0.98, 0.22)]), with: .color(Theme.teal), style: line)
                }
            }
            .frame(height: 130)
            ForEach(captions, id: \.0) { text, color in
                Label(text, systemImage: "circle.fill").font(.subheadline).labelStyle(KeyStyle(color: color))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var captions: [(String, Color)] {
        switch figure {
        case .walkBreaks: [("No breaks: effort climbs until you stop", Theme.softPink), ("With walks: effort settles and you keep going", Theme.teal)]
        case .recovery: [("After a run you dip, then recover a little stronger", Theme.teal), ("Where you started", Theme.dash)]
        }
    }
}

private struct KeyStyle: LabelStyle {
    let color: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.icon.font(.system(size: 9)).foregroundStyle(color)
            configuration.title
        }
    }
}
