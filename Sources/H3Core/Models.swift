import Foundation
import Darwin

public final class LibraryLease {
    private let descriptor: Int32
    public init(root: URL) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let fd = open(root.appendingPathComponent(".library.lock").path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { throw H3Error.invalid("Could not open the generation library lock.") }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { close(fd); throw H3Error.invalid("This library is already open in another H3 Local instance. Close that instance before generating here.") }
        descriptor = fd
    }
    deinit { flock(descriptor, LOCK_UN); close(descriptor) }
}

public enum H3Error: LocalizedError {
    case invalid(String)
    public var errorDescription: String? { if case .invalid(let message) = self { return message }; return nil }
}
public struct Generation: Codable, Identifiable, Equatable {
    public var id = UUID()
    public var created = Date()
    public var prompt: String
    public var width: Int
    public var height: Int
    public var frames: Int
    public var seed: UInt32
    public var mode: String
    public var state = "Queued"
    public var detail = "Waiting"
    public var elapsed: Double = 0
    public var output: String = ""
    public var preview: String = ""
    public var thumbnail: String = ""
    public init(prompt: String, width: Int = 384, height: Int = 256, frames: Int = 56, seed: UInt32 = 42, mode: String = "Fast · 4 steps") {
        self.prompt = prompt; self.width = width; self.height = height; self.frames = frames; self.seed = seed; self.mode = mode
    }
    public func validate() throws {
        guard !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw H3Error.invalid("Describe the video you want to create.") }
        guard prompt.utf8.count <= 8000 else { throw H3Error.invalid("Please keep the prompt under 8,000 bytes.") }
        guard width >= 128, height >= 128, width <= 1280, height <= 1280, width % 32 == 0, height % 32 == 0 else { throw H3Error.invalid("Dimensions must be multiples of 32 between 128 and 1280.") }
        guard [22, 56, 124].contains(frames) else { throw H3Error.invalid("Choose a supported clip length.") }
    }
    public func arguments(models: URL, output: URL, ram: Int, vram: Int) -> [String] {
        var args = ["-m", models.appendingPathComponent("h3").path, "-p", prompt, "-s", "\(width),\(height)", "-f", "\(frames)", "-r", "\(seed)", "-l", mode.hasPrefix("Fast") ? "5" : "50", "--ram-budget", "\(ram)", "--vram-budget", "\(vram)", "-o", output.path]
        if mode.hasPrefix("Fast") { args += ["--lora", models.appendingPathComponent("adapters/pi_h3_4step_adapter/diffusion_pytorch_model.safetensors").path] }
        return args
    }
}
public struct ModelFile: Codable {
    public var path: String
    public var size: Int64
    public var url: String
    public var sha256: String?
}
public struct LibraryStore {
    public let root: URL
    public init(root: URL) { self.root = root }
    public var index: URL { root.appendingPathComponent("generations.json") }
    public func load() throws -> [Generation] {
        guard FileManager.default.fileExists(atPath: index.path) else { return [] }
        return try JSONDecoder().decode([Generation].self, from: Data(contentsOf: index))
    }
    public func save(_ items: [Generation]) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(items).write(to: index, options: .atomic)
    }
}
public struct RuntimeProgress {
    public static func stage(_ line: String) -> String? {
        let lower = line.lowercased()
        if lower.contains("text encoder") || lower.contains("text_encoder") { return "Encoding prompt" }
        if lower.contains("dit load") || lower.contains("transformer load") || lower.contains("loading dit") { return "Loading video model" }
        if lower.contains("step ") || lower.contains("step=") { return line.trimmingCharacters(in: .whitespacesAndNewlines) }
        if lower.contains("vae") && (lower.contains("decode") || lower.contains("load")) { return "Decoding video & audio" }
        return nil
    }
}
