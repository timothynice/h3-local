import XCTest
@testable import H3Core

final class CoreTests: XCTestCase {
    func testLibraryLeasePreventsConcurrentWriters() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        var first: LibraryLease? = try LibraryLease(root: root)
        XCTAssertNotNil(first)
        XCTAssertThrowsError(try LibraryLease(root: root))
        first = nil
        XCTAssertNoThrow(try LibraryLease(root: root))
    }
    func testArgumentsPreservePromptAsOneArgument() throws {
        let prompt = "A teapot; $(touch /tmp/never-run) 'quoted'\nwith sound"
        let job = Generation(prompt: prompt)
        try job.validate()
        let args = job.arguments(models: URL(fileURLWithPath: "/Volumes/Model Drive"), output: URL(fileURLWithPath: "/tmp/my output.webm"), ram: 16384, vram: 24576)
        XCTAssertEqual(args[args.firstIndex(of: "-p")! + 1], prompt)
        XCTAssertEqual(args[args.firstIndex(of: "-l")! + 1], "5")
        XCTAssertTrue(args.contains("/Volumes/Model Drive/adapters/pi_h3_4step_adapter/diffusion_pytorch_model.safetensors"))
    }
    func testBaseScheduleDoesNotUseAdapter() {
        let job = Generation(prompt: "Clouds", mode: "Base · 49 steps")
        let args = job.arguments(models: URL(fileURLWithPath: "/tmp"), output: URL(fileURLWithPath: "/tmp/x.webm"), ram: 16384, vram: 24576)
        XCTAssertFalse(args.contains("--lora")); XCTAssertEqual(args[args.firstIndex(of: "-l")! + 1], "50")
    }
    func testRejectsInvalidSettings() {
        XCTAssertThrowsError(try Generation(prompt: "  ").validate())
        XCTAssertThrowsError(try Generation(prompt: "Sky", width: 383).validate())
        XCTAssertThrowsError(try Generation(prompt: "Sky", frames: 2000).validate())
    }
    func testHistoryRoundTripAndCorruptionPreservesFile() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = LibraryStore(root: root)
        XCTAssertEqual(try store.load(), [])
        let job = Generation(prompt: "A red teapot", seed: 4294967295)
        try store.save([job]); XCTAssertEqual(try store.load(), [job])
        try Data("invalid json".utf8).write(to: store.index)
        XCTAssertThrowsError(try store.load()); XCTAssertEqual(try String(contentsOf: store.index, encoding: .utf8), "invalid json")
    }
    func testLegacyHistoryDecodesAsH3() throws {
        let original = Generation(prompt: "Original H3", mode: "Base · 49 steps")
        let encoded = try JSONEncoder().encode(original)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        for key in ["modelID", "negativePrompt", "steps", "guidance", "fps", "inputImage"] { legacy.removeValue(forKey: key) }
        let restored = try JSONDecoder().decode(Generation.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertEqual(restored.modelID, "h3")
        XCTAssertEqual(restored.steps, 49)
        XCTAssertEqual(restored.mediaKind, .video)
        XCTAssertEqual(restored.output, original.output)
    }
    func testModelCatalogHasSixDownloadedRecipesAndH3() {
        XCTAssertEqual(ModelCatalog.all.count, 7)
        XCTAssertEqual(Set(ModelCatalog.all.map(\.id)).count, 7)
        XCTAssertEqual(ModelCatalog.all.filter { $0.mediaKind == .image }.count, 3)
        for model in ModelCatalog.all {
            let job = Generation(prompt: "A test scene", width: model.defaultWidth, height: model.defaultHeight, frames: model.defaultFrames, modelID: model.id, steps: model.defaultSteps, guidance: model.defaultGuidance, fps: model.fps)
            XCTAssertNoThrow(try job.validate(), model.name)
        }
    }
    func testFrameConstraintsFollowSelectedVideoModel() {
        XCTAssertThrowsError(try Generation(prompt: "Sky", frames: 50, modelID: "ltx23-distilled").validate())
        XCTAssertNoThrow(try Generation(prompt: "Sky", frames: 49, modelID: "ltx23-distilled").validate())
        XCTAssertThrowsError(try Generation(prompt: "Sky", frames: 50, modelID: "wan22-ti2v").validate())
        XCTAssertNoThrow(try Generation(prompt: "Sky", frames: 53, modelID: "wan22-ti2v").validate())
        XCTAssertThrowsError(try Generation(prompt: "Sky", modelID: "unavailable").validate())
    }
    func testImageHistoryPreservesModelAndSettings() throws {
        let image = Generation(prompt: "A print", width: 1024, height: 1024, frames: 1, modelID: "ernie-turbo", negativePrompt: "blurry", steps: 8, guidance: 1)
        XCTAssertNoThrow(try image.validate())
        XCTAssertEqual(image.mediaKind, .image)
        XCTAssertEqual(try JSONDecoder().decode(Generation.self, from: JSONEncoder().encode(image)), image)
    }

}
