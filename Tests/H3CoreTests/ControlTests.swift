import XCTest
@testable import H3Core

final class ControlTests: XCTestCase {
    func testMinimalRequestUsesCatalogDefaultsAndPreservesJobID() throws {
        let request = try ControlStore.decoder.decode(ControlRequest.self, from: Data("{\"modelID\":\"ltx23-distilled-i8\",\"prompt\":\"Moving light\"}".utf8))
        let job = try request.generation()
        XCTAssertEqual(job.id, request.id)
        XCTAssertEqual(job.frames, 49)
        XCTAssertEqual(job.steps, 8)
        XCTAssertEqual(job.fps, 25)
        XCTAssertEqual(job.width, 512)
        XCTAssertEqual(job.guidance, 1)
    }
    func testInvalidRequestsAreRejectedBeforeQueueing() throws {
        XCTAssertThrowsError(try ControlStore.decoder.decode(ControlRequest.self, from: Data("{\"modelID\":\"sdxl\",\"prompt\":\"Sky\",\"stepps\":8}".utf8)))
        XCTAssertThrowsError(try ControlRequest(modelID: "not-real", prompt: "Sky").validate())
        XCTAssertThrowsError(try ControlRequest(modelID: "sdxl", prompt: " ").validate())
        XCTAssertThrowsError(try ControlRequest(modelID: "wan22-ti2v", prompt: "Sky", frames: 50).validate())
        XCTAssertThrowsError(try ControlRequest(action: .cancel).validate())
        XCTAssertNoThrow(try ControlRequest(action: .cancel, targetID: UUID()).validate())
        XCTAssertThrowsError(try ControlRequest(modelID: "sdxl", prompt: "Sky", inputImage: "/no/reference/image.png").validate())
        XCTAssertThrowsError(try ControlRequest(modelID: "sdxl", prompt: "Sky", inputImage: "relative.png").validate())
        XCTAssertThrowsError(try ControlRequest(modelID: "h3", prompt: "Sky", steps: 8).validate())
        XCTAssertThrowsError(try ControlRequest(modelID: "h3", prompt: "Sky", mode: "fast").validate())
        XCTAssertEqual(try ControlRequest(modelID: "h3", prompt: "Sky", steps: 49).generation().mode, "Base · 49 steps")
    }
    func testH3ModeAndStepsResolveToOneConsistentSchedule() throws {
        let baseByMode = try ControlRequest(modelID: "h3", prompt: "Sky", mode: "Base · 49 steps").generation()
        XCTAssertEqual(baseByMode.mode, "Base · 49 steps")
        XCTAssertEqual(baseByMode.steps, 49)
        let baseBySteps = try ControlRequest(modelID: "h3", prompt: "Sky", steps: 49).generation()
        XCTAssertEqual(baseBySteps.mode, "Base · 49 steps")
        XCTAssertEqual(baseBySteps.steps, 49)
        let fast = try ControlRequest(modelID: "h3", prompt: "Sky", steps: 4, mode: "Fast · 4 steps").generation()
        XCTAssertEqual(fast.steps, 4)
        XCTAssertThrowsError(try ControlRequest(modelID: "h3", prompt: "Sky", steps: 49, mode: "Fast · 4 steps").generation())
        XCTAssertThrowsError(try ControlRequest(modelID: "h3", prompt: "Sky", steps: 4, mode: "Base · 49 steps").generation())
    }
    func testQueuePrivateFilesAndLiveStatusSupersedeStaleHistory() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("Stud0GenControlTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ControlStore(root: root)
        let request = ControlRequest(modelID: "sdxl", prompt: "A ceramic teapot", seed: UInt32.max)
        try store.writeRequest(request)
        XCTAssertEqual(try store.readRequest(at: store.requestURL(id: request.id)), request)
        XCTAssertEqual(try store.pendingRequestFiles().count, 1)
        XCTAssertEqual(try store.status(id: request.id)?.state, "Queued")
        let permissions = try FileManager.default.attributesOfItem(atPath: store.requestURL(id: request.id).path)[.posixPermissions] as? NSNumber
        XCTAssertEqual(permissions?.intValue, 0o600)
        let directoryPermissions = try FileManager.default.attributesOfItem(atPath: store.requests.path)[.posixPermissions] as? NSNumber
        XCTAssertEqual(directoryPermissions?.intValue, 0o700)
        var job = try request.generation(); job.state = "Generating"; job.detail = "Starting"
        try LibraryStore(root: root).save([job])
        let live = ControlStatus(id: request.id, state: "Generating", detail: "Denoising 3/8", elapsed: 12)
        try store.writeStatus(live)
        XCTAssertEqual(try store.status(id: request.id)?.detail, "Denoising 3/8")
        XCTAssertEqual(try store.status(id: request.id)?.elapsed, 12)
        job.state = "Completed"; job.output = "/saved/image.png"
        try LibraryStore(root: root).save([job])
        XCTAssertEqual(try store.status(id: request.id)?.state, "Completed")
        XCTAssertEqual(try store.status(id: request.id)?.output, "/saved/image.png")
        try store.removeRequest(id: request.id)
        XCTAssertEqual(try store.pendingRequestFiles().count, 0)
        XCTAssertNil(try store.status(id: UUID()))
    }
    func testDoctorChecksExistingLeaseWithoutCreatingLibrary() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("Stud0GenLeaseTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ControlStore(root: root)
        XCTAssertFalse(store.appRunning)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.path))
        var lease: LibraryLease? = try LibraryLease(root: root)
        XCTAssertNotNil(lease)
        XCTAssertTrue(store.appRunning)
        XCTAssertFalse(store.controlReady)
        try store.writeHeartbeat(engineAvailable: true)
        XCTAssertTrue(store.controlReady)
        XCTAssertEqual(store.health?.engineAvailable, true)
        let stale = ControlHealth(updated: Date().addingTimeInterval(-10), engineAvailable: true)
        try ControlStore.encoder.encode(stale).write(to: store.heartbeatURL)
        XCTAssertFalse(store.controlReady)
        XCTAssertFalse(ControlHealth(engineAvailable: true, protocolVersion: 99).isFresh)
        lease = nil
        XCTAssertFalse(store.appRunning)
    }
    func testTerminalStatusAndISODateRoundTrip() throws {
        for state in ["Completed", "Rejected", "Failed", "Cancelled", "Interrupted", "Preview failed"] {
            let status = ControlStatus(id: UUID(), state: state, updated: Date(timeIntervalSince1970: 1234567890))
            XCTAssertTrue(status.isTerminal)
            XCTAssertEqual(try ControlStore.decoder.decode(ControlStatus.self, from: ControlStore.encoder.encode(status)), status)
        }
        XCTAssertFalse(ControlStatus(id: UUID(), state: "Generating").isTerminal)
        XCTAssertFalse(ControlStatus(id: UUID(), state: "Queued").isTerminal)
    }
}
