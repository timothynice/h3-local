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
}
