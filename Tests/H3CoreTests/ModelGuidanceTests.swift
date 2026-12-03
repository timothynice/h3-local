import XCTest
@testable import H3Core

final class ModelGuidanceTests: XCTestCase {
    func testEveryPresetIsValidForItsModel() throws {
        for model in ModelCatalog.all {
            for canvas in model.canvasPresets {
                let size = canvas.components(separatedBy: " × ").compactMap(Int.init)
                XCTAssertEqual(size.count, 2)
                for frames in model.framePresets {
                    for steps in model.stepPresets {
                        for guidance in model.guidancePresets {
                            let job = Generation(prompt: "Preset validation", width: size[0], height: size[1], frames: frames, modelID: model.id, steps: steps, guidance: guidance)
                            XCTAssertNoThrow(try job.validate(), "Invalid preset for \(model.id)")
                        }
                    }
                }
            }
            XCTAssertTrue(model.canvasPresets.contains("\(model.defaultWidth) × \(model.defaultHeight)"))
            XCTAssertTrue(model.framePresets.contains(model.defaultFrames))
            if model.backend != .h3 {
                XCTAssertTrue(model.stepPresets.contains(model.defaultSteps))
                XCTAssertTrue(model.guidancePresets.contains(model.defaultGuidance))
            }
        }
    }
}
