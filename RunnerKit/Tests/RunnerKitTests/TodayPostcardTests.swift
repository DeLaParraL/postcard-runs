import Foundation
import Testing
@testable import RunnerKit

@MainActor @Suite struct TodaysPostcard {
    private func today(_ sample: SampleData) async -> (AppModel, TodayViewModel) {
        let app = SampleServices(sample).makeApp()
        await app.refresh()
        return (app, TodayViewModel(app: app))
    }

    @Test func thePictureMatchesTheDay() async {
        #expect(await today(.freshMorning).1.scene == .run)
        #expect(await today(.tiredMorning).1.scene == .rest)
        #expect(await today(.strengthDay).1.scene == .strength)
        let (app, model) = await today(.freshMorning)
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(model.scene == .run && model.todaysStamp?.source == .run, "a finished run keeps its picture")
    }
    @Test func everyPictureIsInTheApp() {
        let assets = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../Assets/App.xcassets")
        for time in ["sunrise", "day", "sunset", "night"] {
            for scene in TodayViewModel.Scene.allCases {
                #expect(FileManager.default.fileExists(atPath: assets.appending(path: "today-\(time)-\(scene.rawValue).imageset").path), "\(time) \(scene)")
            }
        }
    }
    @Test func otherChoicesFollowTheDay() async {
        let (app, model) = await today(.freshMorning)
        #expect(model.choices.contains(.changeRun) && model.choices.contains(.rest))
        app.finishRun(finishedEveryPart: true, feeling: .good)
        #expect(!model.choices.contains(.changeRun) && !model.choices.contains(.rest), "nothing left to change")
        #expect(await today(.strengthDay).1.choices.contains(.lesson), "a lesson also counts on a strength day")
    }
    @Test func onlySomeMovesAreDrawnFacingUs() {
        let poses = (Exercise.stretches + [Exercise.squat]).flatMap { $0.usual.poses + ($0.easier?.poses ?? []) }
        #expect(poses.contains { $0.facesUs } && poses.contains { !$0.facesUs })
    }
}
