import SwiftUI
import AVFoundation
import CryptoKit
import H3Core

@MainActor final class Studio: ObservableObject {
    @Published var items: [Generation] = []
    @Published var selected: UUID?
    @Published var prompt = "A red ceramic teapot slowly rotates on a pale oak table in daylight."
    @Published var resolution = "384 × 256"
    @Published var frames = 56
    @Published var mode = "Fast · 4 steps"
    @Published var seed = "42"
    @Published var modelRoot: String { didSet { preferences.set(modelRoot, forKey: "modelRoot") } }
    @Published var logs = ""
    @Published var error: String?
    @Published var busy = false
    @Published var downloading = false
    @Published var downloadStatus = ""
    @Published var downloadFraction = 0.0
    @Published var checking = false
    @Published var setup = false
    @Published var credits = false
    @Published var search = ""
    var process: Process?
    var power: NSObjectProtocol?
    var wasCancelled = false
    var verificationCancelled = false
    var downloadProcess: Process?
    var hashTask: Task<String, Error>?
    var startTime = Date()
    var timer: Timer?
    let library: LibraryStore
    let resources: URL
    let manifest: [ModelFile]
    let preferences: UserDefaults
    var logFile: FileHandle?
    var pendingLog = ""
    var activeID: UUID?
    var libraryHealthy = true
    var lease: LibraryLease?
    var active: Generation? { items.first { $0.id == activeID } }
    var current: Generation? { items.first { $0.id == selected } }
    var filtered: [Generation] { items.filter { search.isEmpty || $0.prompt.localizedCaseInsensitiveContains(search) } }
    var root: URL { URL(fileURLWithPath: modelRoot, isDirectory: true) }
    var ready: Bool { !modelRoot.isEmpty && manifest.allSatisfy { file in
        let url = root.appendingPathComponent(file.path)
        return (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) == Int(file.size)
    } }
    init(resources suppliedResources: URL? = nil, libraryRoot: URL? = nil, preferences: UserDefaults = .standard) {
        self.preferences = preferences
        resources = suppliedResources ?? Bundle.main.resourceURL ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources")
        manifest = (try? JSONDecoder().decode([ModelFile].self, from: Data(contentsOf: resources.appendingPathComponent("models.json")))) ?? []
        let override = ProcessInfo.processInfo.environment["H3LOCAL_LIBRARY"]
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("H3 Local")
        library = LibraryStore(root: libraryRoot ?? override.map { URL(fileURLWithPath: $0) } ?? support)
        modelRoot = preferences.string(forKey: "modelRoot") ?? ""
        if modelRoot.isEmpty && suppliedResources == nil {
            let existing = "/Volumes/Fast HD/AIModels/h3-ncnn"
            if FileManager.default.fileExists(atPath: existing + "/h3/NOTICE") { modelRoot = existing }
        }
        do { lease = try LibraryLease(root: library.root) } catch { libraryHealthy = false; self.error = error.localizedDescription }
        do { items = try library.load() } catch { libraryHealthy = false; self.error = "Could not read the generation library: \(error.localizedDescription). Your files have been preserved. Repair or move generations.json in the library folder before relaunching." }
        if libraryHealthy {
            for i in items.indices where ["Generating", "Converting", "Queued"].contains(items[i].state) {
                items[i].state = "Interrupted"; items[i].detail = "The app closed before this generation completed. Reuse its settings to try again."
            }
        }
        selected = items.first?.id
        persist()
    }
    func persist() { guard libraryHealthy else { return }; do { try library.save(items) } catch { self.error = "Could not save history: \(error.localizedDescription)" } }
    func chooseModels() {
        let panel = NSOpenPanel(); panel.canChooseDirectories = true; panel.canChooseFiles = false
        panel.message = "Select the folder containing h3 and adapters. You can also select the h3 folder itself."
        if panel.runModal() == .OK, let url = panel.url {
            modelRoot = (url.lastPathComponent == "h3" ? url.deletingLastPathComponent() : url).path
        }
    }
    func missingDescription() -> String {
        guard !manifest.isEmpty else { return "The model manifest is missing. Reinstall H3 Local." }
        let missing = manifest.filter { (try? root.appendingPathComponent($0.path).resourceValues(forKeys: [.fileSizeKey]).fileSize) != Int($0.size) }
        return missing.isEmpty ? "All \(manifest.count) required files found. Use Verify to check weight hashes." : "\(missing.count) files need downloading or repair."
    }
    func reuse(_ item: Generation) {
        prompt = item.prompt; resolution = "\(item.width) × \(item.height)"; frames = item.frames; seed = "\(item.seed)"; mode = item.mode
    }
    func append(_ text: String) {
        logs += text
        if logs.count > 100_000 { logs = String(logs.suffix(80_000)) }
        if let data = text.data(using: .utf8) { try? logFile?.write(contentsOf: data) }
        pendingLog += text
        let parts = pendingLog.components(separatedBy: "\n"); pendingLog = parts.last ?? ""
        for line in parts.dropLast() {
            var stage = RuntimeProgress.stage(line)
            if line.hasPrefix("DiT ") && line.contains("/") { stage = "Generating · " + line }
            if line.hasPrefix("loading ") { stage = "Loading " + line.dropFirst(8) }
            if let stage, let i = items.firstIndex(where: { $0.id == activeID }) { items[i].detail = stage }
        }
    }
    func start() {
        guard libraryHealthy else { error = "Repair the generation library before starting a new video."; return }
        guard !busy, !downloading, !checking else { return }
        do {
            guard !manifest.isEmpty, ready else { setup = true; throw H3Error.invalid(missingDescription()) }
            let dimensions = resolution.components(separatedBy: " × ").compactMap(Int.init)
            guard dimensions.count == 2, let number = UInt32(seed) else { throw H3Error.invalid("Seed must be a whole number from 0 to 4,294,967,295.") }
            var job = Generation(prompt: prompt.trimmingCharacters(in: .whitespacesAndNewlines), width: dimensions[0], height: dimensions[1], frames: frames, seed: number, mode: mode)
            try job.validate()
            let memory = ProcessInfo.processInfo.physicalMemory / (1024 * 1024 * 1024)
            guard memory >= 48 else { throw H3Error.invalid("This release requires at least 48 GB of unified memory. The tested configuration is an M4 Max with 64 GB or more.") }
            let scratch = root.appendingPathComponent("work", isDirectory: true)
            try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
            let free = (try FileManager.default.attributesOfFileSystem(forPath: scratch.path)[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
            guard free >= 45 * 1024 * 1024 * 1024 else { throw H3Error.invalid("The model drive needs at least 45 GiB of free scratch space.") }
            let folder = library.root.appendingPathComponent("Generations/\(job.id.uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            job.output = folder.appendingPathComponent("video.webm").path
            job.preview = folder.appendingPathComponent("video.mp4").path
            job.thumbnail = folder.appendingPathComponent("poster.jpg").path
            job.state = "Generating"; job.detail = "Starting local runtime"
            let runtime = resources.appendingPathComponent("bin/h3-ncnn-vulkan")
            guard FileManager.default.isExecutableFile(atPath: runtime.path) else { throw H3Error.invalid("The bundled runtime is missing. Reinstall H3 Local.") }
            let task = Process(); task.executableURL = runtime
            task.arguments = job.arguments(models: root, output: URL(fileURLWithPath: job.output), ram: 16384, vram: 24576)
            var env = ProcessInfo.processInfo.environment
            for key in Array(env.keys) where key.hasPrefix("H3_") || key.hasPrefix("NCNN_") || key.hasPrefix("DYLD_") { env.removeValue(forKey: key) }
            env["H3_WEIGHT_TMPDIR"] = scratch.path; env["TMPDIR"] = scratch.path
            env["NCNN_INITIALIZE_WEIGHT_FILE"] = "1"; env["MVK_CONFIG_LOG_LEVEL"] = "1"
            task.environment = env; task.currentDirectoryURL = folder
            logs = ""; pendingLog = ""; wasCancelled = false; activeID = job.id; selected = job.id
            let logURL = folder.appendingPathComponent("runtime.log")
            FileManager.default.createFile(atPath: logURL.path, contents: nil); logFile = try FileHandle(forWritingTo: logURL)
            items.insert(job, at: 0); busy = true; startTime = Date(); persist()
            power = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "Generating a local H3 video")
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in Task { @MainActor in
                guard let self, let i = self.items.firstIndex(where: { $0.id == self.activeID }) else { return }
                self.items[i].elapsed = Date().timeIntervalSince(self.startTime)
            } }
            process = task
            launch(task) { [weak self] code in self?.generationExited(code) }
        } catch { self.error = error.localizedDescription }
    }
    func launch(_ task: Process, completion: @escaping (Int32) -> Void) {
        // Both streams are continuously drained through one pipe, including the final tail.
        let pipe = Pipe(); task.standardOutput = pipe; task.standardError = pipe
        let source = pipe.fileHandleForReading
        source.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if !data.isEmpty { Task { @MainActor in self?.append(String(decoding: data, as: UTF8.self)) } }
        }
        task.terminationHandler = { [weak self] ended in
            source.readabilityHandler = nil
            let tail = source.readDataToEndOfFile()
            Task { @MainActor in
                if !tail.isEmpty { self?.append(String(decoding: tail, as: UTF8.self)) }
                completion(ended.terminationStatus)
            }
        }
        do { try task.run() } catch { append(error.localizedDescription); completion(-1) }
    }
    func generationExited(_ code: Int32) {
        if wasCancelled { finish("Cancelled", "Generation cancelled. No automatic retry."); return }
        guard code == 0, let job = active, FileManager.default.fileExists(atPath: job.output) else {
            finish("Failed", "Runtime exited with code \(code). Open the log for details."); return
        }
        if let i = items.firstIndex(where: { $0.id == activeID }) { items[i].state = "Converting"; items[i].detail = "Preparing MP4 playback"; persist() }
        let task = Process(); task.executableURL = resources.appendingPathComponent("bin/ffmpeg")
        task.arguments = ["-nostdin", "-y", "-i", job.output, "-c:v", "h264_videotoolbox", "-b:v", "6M", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", "-metadata", "comment=AI generated with MiniMax H3; H3 Local", job.preview]
        process = task
        launch(task) { [weak self] code in
            guard let self else { return }
            if self.wasCancelled { self.finish("Cancelled", "Preview conversion cancelled. Original WebM preserved."); return }
            guard code == 0 else { self.finish("Preview failed", "Video generated; MP4 conversion failed. Original WebM and log are available."); return }
            self.makePoster(job)
        }
    }
    func makePoster(_ job: Generation) {
        let asset = AVURLAsset(url: URL(fileURLWithPath: job.preview))
        Task {
            do {
                let duration = try await asset.load(.duration)
                guard duration.seconds.isFinite, duration.seconds > 0 else { throw H3Error.invalid("The converted video has no duration.") }
                let generator = AVAssetImageGenerator(asset: asset); generator.appliesPreferredTrackTransform = true
                let (image, _) = try await generator.image(at: .zero)
                let bitmap = NSBitmapImageRep(cgImage: image)
                if let jpeg = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) { try jpeg.write(to: URL(fileURLWithPath: job.thumbnail)) }
                finish("Completed", "Video & stereo audio ready · \(String(format: "%.2f", duration.seconds)) seconds")
            } catch { finish("Preview failed", "Video generated but preview validation failed: \(error.localizedDescription)") }
        }
    }
    func finish(_ state: String, _ detail: String) {
        if let i = items.firstIndex(where: { $0.id == activeID }) { items[i].state = state; items[i].detail = detail; items[i].elapsed = Date().timeIntervalSince(startTime) }
        timer?.invalidate(); timer = nil
        if let power { ProcessInfo.processInfo.endActivity(power) }; power = nil
        try? logFile?.close(); logFile = nil
        process = nil; busy = false; activeID = nil; persist()
    }
    func cancel() {
        guard let process, process.isRunning else { return }; wasCancelled = true
        process.terminate()
        // The runtime is one native child process. Escalate only for this PID if it ignores SIGTERM.
        let pid = process.processIdentifier
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak process] in if process?.isRunning == true { kill(pid, SIGKILL) } }
    }
    func importVideos() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.mpeg4Movie]; panel.allowsMultipleSelection = true
        if panel.runModal() == .OK { for url in panel.urls { importVideo(url) } }
    }
    func importVideo(_ url: URL) {
        guard libraryHealthy else { error = "The generation library is unavailable or open in another instance."; return }
        var job = Generation(prompt: url.deletingPathExtension().lastPathComponent)
        job.state = "Imported"; job.detail = "Imported video · generation settings unavailable"; job.mode = "Imported"
        let folder = library.root.appendingPathComponent("Generations/\(job.id)")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let dest = folder.appendingPathComponent("video.mp4"); try FileManager.default.copyItem(at: url, to: dest)
            job.preview = dest.path; job.output = dest.path; job.thumbnail = folder.appendingPathComponent("poster.jpg").path
            items.insert(job, at: 0); selected = job.id; persist()
            let item = job
            Task {
                if let (image, _) = try? await AVAssetImageGenerator(asset: AVURLAsset(url: dest)).image(at: .zero), let data = NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [:]) { try? data.write(to: URL(fileURLWithPath: item.thumbnail)); objectWillChange.send() }
            }
        } catch { self.error = error.localizedDescription }
    }
    func export(_ job: Generation) {
        let path = FileManager.default.fileExists(atPath: job.preview) ? job.preview : job.output
        guard FileManager.default.fileExists(atPath: path) else { error = "The video file is unavailable."; return }
        let panel = NSSavePanel(); panel.nameFieldStringValue = "H3-\(job.id.uuidString.prefix(8)).\(URL(fileURLWithPath: path).pathExtension)"
        if panel.runModal() == .OK, let url = panel.url {
            do { if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }; try FileManager.default.copyItem(at: URL(fileURLWithPath: path), to: url) } catch { self.error = error.localizedDescription }
        }
    }
    func remove(_ job: Generation) {
        guard libraryHealthy else { error = "The generation library is unavailable or open in another instance."; return }
        guard job.id != activeID else { return }
        let folder = library.root.appendingPathComponent("Generations/\(job.id.uuidString)")
        do { if FileManager.default.fileExists(atPath: folder.path) { try FileManager.default.trashItem(at: folder, resultingItemURL: nil) }; items.removeAll { $0.id == job.id }; if selected == job.id { selected = items.first?.id }; persist() } catch { self.error = error.localizedDescription }
    }
    func verifyModels(download: Bool) {
        guard !busy, !downloading, !checking else { return }
        guard !modelRoot.isEmpty, !manifest.isEmpty else { error = "Choose a model folder first."; return }
        checking = !download; downloading = download; verificationCancelled = false
        let files = manifest, folder = root
        Task {
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let missingBytes = files.reduce(Int64(0)) { sum, file in
                    let size = (try? folder.appendingPathComponent(file.path).resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                    return sum + max(0, file.size - Int64(size))
                }
                if download {
                    let free = (try FileManager.default.attributesOfFileSystem(forPath: folder.path)[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
                    guard free > missingBytes + 45 * 1024 * 1024 * 1024 else { throw H3Error.invalid("This drive needs room for the missing model files plus 45 GiB of generation scratch space.") }
                }
                for (index, file) in files.enumerated() {
                    if verificationCancelled { throw CancellationError() }
                    downloadStatus = "\(index + 1)/\(files.count) · \(file.path)"; downloadFraction = Double(index) / Double(files.count)
                    let dest = folder.appendingPathComponent(file.path)
                    if (try? dest.resourceValues(forKeys: [.fileSizeKey]).fileSize) != Int(file.size) {
                        guard download else { throw H3Error.invalid("Missing or incomplete: \(file.path). Use Download / repair.") }
                        try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                        let partial = dest.appendingPathExtension("partial")
                        let code: Int32 = try await withCheckedThrowingContinuation { continuation in
                            let task = Process(); task.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                            task.arguments = ["--fail", "--location", "--retry", "3", "--connect-timeout", "30", "--continue-at", "-", "--output", partial.path, file.url]
                            let log = folder.appendingPathComponent("download.log")
                            if !FileManager.default.fileExists(atPath: log.path) { FileManager.default.createFile(atPath: log.path, contents: nil) }
                            let handle = try? FileHandle(forWritingTo: log); _ = try? handle?.seekToEnd(); task.standardOutput = handle; task.standardError = handle
                            task.terminationHandler = { task in try? handle?.close(); continuation.resume(returning: task.terminationStatus) }
                            downloadProcess = task
                            do { try task.run() } catch { continuation.resume(throwing: error) }
                        }
                        downloadProcess = nil
                        if verificationCancelled { throw CancellationError() }
                        guard code == 0, (try? partial.resourceValues(forKeys: [.fileSizeKey]).fileSize) == Int(file.size) else { throw H3Error.invalid("Download interrupted: \(file.path). Partial data was saved; try Download / repair to resume. See download.log in the model folder.") }
                        if FileManager.default.fileExists(atPath: dest.path) { try FileManager.default.removeItem(at: dest) }
                        try FileManager.default.moveItem(at: partial, to: dest)
                    }
                    if let expected = file.sha256 {
                        downloadStatus = "Checking SHA-256 · \(file.path)"
                        let hash = Task.detached(priority: .utility) { () throws -> String in
                            let handle = try FileHandle(forReadingFrom: dest); defer { try? handle.close() }
                            var hash = SHA256()
                            while let data = try handle.read(upToCount: 8 * 1024 * 1024), !data.isEmpty { try Task.checkCancellation(); hash.update(data: data) }
                            return hash.finalize().map { String(format: "%02x", $0) }.joined()
                        }
                        hashTask = hash
                        let actual = try await hash.value
                        hashTask = nil
                        guard actual == expected else {
                            // Quarantine a bad file so Repair will fetch it rather than repeatedly trusting its size.
                            let bad = dest.appendingPathExtension("invalid-\(UUID().uuidString)")
                            try FileManager.default.moveItem(at: dest, to: bad)
                            throw H3Error.invalid("SHA-256 mismatch: \(file.path). The invalid file was preserved as \(bad.lastPathComponent). Use Download / repair to replace it.")
                        }
                    }
                }
                downloadFraction = 1; downloadStatus = "All files verified. Ready to generate."
            } catch is CancellationError { downloadStatus = "Stopped. Partial downloads are saved for resuming." }
            catch { self.error = error.localizedDescription; downloadStatus = "Setup needs attention." }
            checking = false; downloading = false; downloadProcess = nil; hashTask = nil
        }
    }
    func stopDownload() { verificationCancelled = true; downloadProcess?.terminate(); hashTask?.cancel() }
}
