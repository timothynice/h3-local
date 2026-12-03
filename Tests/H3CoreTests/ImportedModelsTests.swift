import XCTest
@testable import H3Core

final class ImportedModelsTests: XCTestCase {
    func summary(version: String = "v1", modifier: String = "none") -> String {
        """
        Dry run: no files written.
        FIELD          VALUE
        -------------  ----------------
        MODEL          dreamshaper_8_f16.ckpt
        NAME           DreamShaper 8
        VERSION        Stable Diffusion v1 (\(version))
        MODIFIER       \(modifier)

        IMPORTED_FILE
        --------------------------------
        dreamshaper_8_f16.ckpt

        COMPANION_FILE
        --------------------------------
        clip_vit_l14_f16.ckpt
        vae_ft_mse_840000_f16.ckpt
        """
    }
    func testPinnedRepositoryAndArtifactValidation() throws {
        XCTAssertEqual(try HuggingFaceRepository.repositoryID("https://huggingface.co/Lykon/DreamShaper"), "Lykon/DreamShaper")
        for value in ["../repo", "owner/..", "owner/repo/extra", "https://evil.test/owner/repo", "owner/repo?token=secret"] {
            XCTAssertThrowsError(try HuggingFaceRepository.repositoryID(value))
        }
        let revision = String(repeating: "a", count: 40)
        XCTAssertEqual(try HuggingFaceRepository.downloadURL(repository: "owner/repo", revision: revision, artifact: "model name.safetensors").absoluteString, "https://huggingface.co/owner/repo/resolve/\(revision)/model%20name.safetensors")
        XCTAssertThrowsError(try HuggingFaceRepository.downloadURL(repository: "owner/repo", revision: "main", artifact: "model.safetensors"))
        XCTAssertThrowsError(try HuggingFaceRepository.downloadURL(repository: "owner/repo", revision: revision, artifact: "../model.safetensors"))
        let data = Data("""
        {"sha":"\(revision)","siblings":[{"rfilename":"model.safetensors","size":123,"lfs":{"sha256":"abc","size":123}},{"rfilename":"unet/diffusion_pytorch_model.safetensors"},{"rfilename":"model-00001-of-00002.safetensors"},{"rfilename":"README.md"}]}
        """.utf8)
        let repo = try JSONDecoder().decode(HuggingFaceRepository.self, from: data)
        XCTAssertEqual(repo.checkpoints.map(\.rfilename), ["model.safetensors"])
        XCTAssertEqual(repo.checkpoints.first?.bytes, 123)
    }
    func testInspectionRejectsUnknownArchitectureModesAndSpecializedRecipes() throws {
        let standard = try ImportedModelInspection(summary: summary(), sourceName: "DreamShaper_8.safetensors")
        XCTAssertEqual(standard.profileID, "sd1")
        XCTAssertEqual(standard.files, ["clip_vit_l14_f16.ckpt", "dreamshaper_8_f16.ckpt", "vae_ft_mse_840000_f16.ckpt"])
        XCTAssertEqual(try ImportedModelInspection(summary: summary(version: "sdxlBase"), sourceName: "standard.safetensors").profileID, "sdxl")
        XCTAssertThrowsError(try ImportedModelInspection(summary: summary(version: "flux1"), sourceName: "unknown.safetensors"))
        XCTAssertThrowsError(try ImportedModelInspection(summary: summary(modifier: "inpainting"), sourceName: "model.safetensors"))
        for name in ["turbo.safetensors", "repo/SDXL-Lightning", "lcm.safetensors", "refiner.safetensors", "controlnet.safetensors"] {
            XCTAssertThrowsError(try ImportedModelInspection(summary: summary(), sourceName: name))
        }
        XCTAssertThrowsError(try ImportedModelInspection(summary: summary().replacingOccurrences(of: "clip_vit_l14_f16.ckpt", with: "../../outside"), sourceName: "model.safetensors"))
    }
    func testRegistryRoundTripAndCustomControlDefaults() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ImportedModelTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: root) }
        let previous = ModelCatalog.customModels
        defer { ModelCatalog.customModels = previous }
        let inspected = try ImportedModelInspection(summary: summary(), sourceName: "model.safetensors")
        let model = inspected.model(name: "New HF model", repository: "owner/repo", revision: String(repeating: "a", count: 40), artifact: "model.safetensors", sha256: String(repeating: "b", count: 64), bytes: 123, folder: root, specification: Data("[]".utf8), id: "hf-test")
        let store = ImportedModelStore(root: root)
        try store.save([model])
        ModelCatalog.customModels = try store.load()
        XCTAssertEqual(ModelCatalog.model(id: "hf-test"), model)
        let request = ControlRequest(modelID: "hf-test", prompt: "A teapot")
        let job = try request.generation()
        XCTAssertEqual(job.width, 512); XCTAssertEqual(job.height, 512)
        XCTAssertEqual(job.steps, 25); XCTAssertEqual(job.guidance, 7)
        XCTAssertEqual(job.frames, 1); XCTAssertEqual(job.mediaKind, .image)
        XCTAssertTrue(model.supportsNegativePrompt)
        XCTAssertTrue(model.canvasPresets.contains("512 × 512"))
        XCTAssertTrue(model.strengths.contains("512"))
        XCTAssertEqual(model.huggingFaceURL.host, "huggingface.co")
        let updated = try model.updatingImportedSettings(steps: 30, guidance: 5, notes: "Soft illustration. Avoid tiny text.")
        try store.save([updated]); ModelCatalog.customModels = try store.load()
        let updatedJob = try request.generation()
        XCTAssertEqual(updatedJob.steps, 30); XCTAssertEqual(updatedJob.guidance, 5)
        XCTAssertTrue(ModelCatalog.model(id: "hf-test")!.guide.contains("Soft illustration"))
        XCTAssertEqual(updated.imported?.sha256, model.imported?.sha256)
        XCTAssertThrowsError(try model.updatingImportedSettings(steps: 2, guidance: 1, notes: "Unsupported schedule"))
        try store.save([ModelCatalog.h3])
        XCTAssertThrowsError(try store.load())
    }
}
