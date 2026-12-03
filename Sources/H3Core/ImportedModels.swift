import Foundation

public struct ImportedModelInfo: Codable, Equatable {
    public let repository: String
    public let revision: String
    public let artifact: String
    public let sha256: String
    public let profileID: String
    public let storageRoot: String
    public let sourceBytes: Int64
    public let engineSpecification: Data
    public var notes: String? = nil
    public var modelCard: String? = nil
}

public struct HuggingFaceRepository: Decodable, Sendable {
    public struct Artifact: Decodable, Identifiable, Equatable, Sendable {
        public struct LFS: Decodable, Equatable, Sendable { public let sha256: String; public let size: Int64 }
        public let rfilename: String
        public let size: Int64?
        public let lfs: LFS?
        public var id: String { rfilename }
        public var bytes: Int64 { lfs?.size ?? size ?? 0 }
        public var isCheckpoint: Bool {
            rfilename.lowercased().hasSuffix(".safetensors") && !rfilename.contains("/") && rfilename.range(of: "-[0-9]{5}-of-[0-9]{5}", options: .regularExpression) == nil
        }
    }
    public let sha: String
    public let siblings: [Artifact]
    public var checkpoints: [Artifact] { siblings.filter(\.isCheckpoint).sorted { $0.rfilename < $1.rfilename } }
    public static func repositoryID(_ text: String) throws -> String {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("https://huggingface.co/") { value = String(value.dropFirst("https://huggingface.co/".count)) }
        let parts = value.split(separator: "/", omittingEmptySubsequences: false)
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.")
        guard parts.count == 2, parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." && $0.unicodeScalars.allSatisfy(allowed.contains) }) else {
            throw H3Error.invalid("Enter a public Hugging Face repository as owner/model or its repository URL.")
        }
        return value
    }
    public static func downloadURL(repository: String, revision: String, artifact: String) throws -> URL {
        _ = try repositoryID(repository)
        guard revision.count == 40, revision.allSatisfy(\.isHexDigit), safeFilename(artifact), artifact.hasSuffix(".safetensors") else { throw H3Error.invalid("Invalid checkpoint or repository revision.") }
        return URL(string: "https://huggingface.co")!.appendingPathComponent(repository).appendingPathComponent("resolve").appendingPathComponent(revision).appendingPathComponent(artifact)
    }
}

public func safeFilename(_ name: String) -> Bool {
    !name.isEmpty && name != "." && name != ".." && !name.contains("/") && !name.contains("\\") && !name.contains("\n") && !name.contains("\r")
}

/// Parses the installed engine's import summary. Unknown architectures fail closed.
public struct ImportedModelInspection {
    public let filename: String
    public let profileID: String
    public let files: [String]
    public static func validateSourceName(_ sourceName: String) throws {
        let lower = sourceName.lowercased()
        guard !["turbo", "lightning", "lcm", "hyper", "inpaint", "refiner", "instruct", "controlnet", "lora"].contains(where: lower.contains) else {
            throw H3Error.invalid("This checkpoint needs a specialized schedule or input mode. Import standard SDXL or SD 1.x checkpoints here.")
        }
    }
    public init(summary: String, sourceName: String) throws {
        try Self.validateSourceName(sourceName)
        let lines = summary.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        guard let version = lines.first(where: { $0.hasPrefix("VERSION ") }), let modifier = lines.first(where: { $0.hasPrefix("MODIFIER ") }), modifier.split(whereSeparator: \.isWhitespace).last == "none" else {
            throw H3Error.invalid("The engine did not report a supported standard model. No recipe was added.")
        }
        if version.hasSuffix("(sdxlBase)") { profileID = "sdxl" }
        else if version.hasSuffix("(v1)") { profileID = "sd1" }
        else { throw H3Error.invalid("Detected \(version). Supported imports are standard SDXL Base and SD 1.x checkpoints.") }
        guard let model = lines.first(where: { $0.hasPrefix("MODEL ") })?.split(whereSeparator: \.isWhitespace).last.map(String.init), safeFilename(model), model.hasSuffix(".ckpt") else {
            throw H3Error.invalid("The engine import summary is missing its checkpoint filename.")
        }
        filename = model
        var section = false
        var found: [String] = [model]
        for line in lines {
            if line == "IMPORTED_FILE" || line == "COMPANION_FILE" { section = true; continue }
            if line.isEmpty { section = false; continue }
            if section, !line.allSatisfy({ $0 == "-" || $0 == " " }) {
                guard safeFilename(line), !line.contains(" ") else { throw H3Error.invalid("Invalid dependency in engine summary.") }
                found.append(line)
            }
        }
        files = Array(Set(found)).sorted()
        guard files.count > 1 else { throw H3Error.invalid("The engine did not report companion files. Update the local engine before importing.") }
    }
    public func model(name: String, repository: String, revision: String, artifact: String, sha256: String, bytes: Int64, folder: URL, specification: Data, id: String) -> GenerationModel {
        var model = GenerationModel(id: id, name: name, backend: .drawThings, mediaKind: .image, filename: filename, requiredFiles: files, defaultWidth: profileID == "sd1" ? 512 : 1024, defaultHeight: profileID == "sd1" ? 512 : 1024, defaultFrames: 1, defaultSteps: 25, defaultGuidance: 7, fps: 24, supportsInputImage: true)
        model.imported = ImportedModelInfo(repository: repository, revision: revision, artifact: artifact, sha256: sha256, profileID: profileID, storageRoot: folder.path, sourceBytes: bytes, engineSpecification: specification)
        return model
    }
}

/// Per-library persistent recipes, shared by the native app, CLI and MCP adapter.
public struct ImportedModelStore {
    public let root: URL
    public init(root: URL) { self.root = root }
    public var url: URL { root.appendingPathComponent("imported-models.json") }
    public func load() throws -> [GenerationModel] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let models = try JSONDecoder().decode([GenerationModel].self, from: Data(contentsOf: url))
        guard Set(models.map(\.id)).count == models.count, models.allSatisfy({ model in
            guard let source = model.imported else { return false }
            return (try? HuggingFaceRepository.downloadURL(repository: source.repository, revision: source.revision, artifact: source.artifact)) != nil && source.sha256.count == 64 && source.sha256.allSatisfy(\.isHexDigit) && model.id.hasPrefix("hf-") && ["sdxl", "sd1"].contains(source.profileID) && model.backend == .drawThings && model.mediaKind == .image && safeFilename(model.filename) && model.requiredFiles.allSatisfy(safeFilename) && source.storageRoot.hasPrefix("/") && !ModelCatalog.builtIn.contains(where: { $0.id == model.id })
        }) else { throw H3Error.invalid("Imported model recipes are invalid. Original files were preserved.") }
        return models
    }
    public func save(_ models: [GenerationModel]) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try JSONEncoder().encode(models).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

public extension GenerationModel {
    func updatingImportedSettings(steps: Int, guidance: Double, notes: String) throws -> GenerationModel {
        guard imported != nil, stepPresets.contains(steps), guidancePresets.contains(guidance) else { throw H3Error.invalid("Choose supported defaults for this imported model.") }
        var updated = GenerationModel(id: id, name: name, backend: backend, mediaKind: mediaKind, filename: filename, requiredFiles: requiredFiles, defaultWidth: defaultWidth, defaultHeight: defaultHeight, defaultFrames: defaultFrames, defaultSteps: steps, defaultGuidance: guidance, fps: fps, supportsInputImage: supportsInputImage)
        updated.imported = imported
        updated.imported?.notes = String(notes.prefix(4000))
        return updated
    }
}
