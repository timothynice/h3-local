import SwiftUI
import AVKit
import H3Core

let accent = Studi0Theme.brand
let primarySlate = Studi0Theme.primary
let panelColor = Studi0Theme.card

@main struct H3LocalApp: App {
    @StateObject private var studio = Studio()
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    init() { Studi0Theme.registerFonts() }
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(studio).preferredColorScheme(.dark)
                .frame(minWidth: 1100, minHeight: 740)
                .onAppear { delegate.studio = studio }
        }.defaultSize(width: 1320, height: 860)
            .windowStyle(.hiddenTitleBar)
            .commands {
                CommandGroup(replacing: .newItem) {
                    Button("New generation") { studio.selected = nil }.keyboardShortcut("n")
                    Button("Import MP4…") { studio.importVideos() }.keyboardShortcut("o")
                }
                CommandGroup(after: .appInfo) { Button("Credits & licenses") { studio.credits = true } }
                CommandGroup(replacing: .appSettings) { Button("Model setup…") { studio.setup = true }.keyboardShortcut(",") }
            }
    }
}
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var studio: Studio?
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let studio, studio.busy || studio.downloading || studio.checking else { return .terminateNow }
        let alert = NSAlert(); alert.messageText = "Stop the current task and quit?"; alert.informativeText = "A generation will be marked interrupted. Partial model downloads can be resumed next time."
        alert.addButton(withTitle: "Keep working"); alert.addButton(withTitle: "Stop and quit")
        if alert.runModal() == .alertFirstButtonReturn { return .terminateCancel }
        studio.cancel(); studio.stopDownload(); return .terminateNow
    }
}
struct ContentView: View {
    @EnvironmentObject var studio: Studio
    @State var showLogs = false
    @State var deleteCandidate: Generation?
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: "square.stack.3d.up.fill").font(.title2).foregroundStyle(accent)
                Text("H3 Local").font(Studi0Theme.font(size: 21, weight: .semibold))
                Text("STUDI0 / LOCAL VIDEO").font(.system(size: 10, weight: .medium, design: .monospaced)).foregroundStyle(.secondary).padding(.leading, 8)
                Spacer()
                Label(studio.busy ? "Generating locally" : "Local workspace", systemImage: studio.busy ? "circle.dotted" : "circle.fill")
                    .font(Studi0Theme.font(size: 11)).foregroundStyle(accent)
                Button { studio.credits = true } label: { Image(systemName: "info.circle") }.help("Credits and licenses")
                Button { studio.setup = true } label: { Label("Model setup", systemImage: "externaldrive") }.accessibilityIdentifier("setupButton")
            }.buttonStyle(.borderless).padding(.horizontal, 24).padding(.top, 30).padding(.bottom, 19)
            Divider()
            HStack(spacing: 0) {
                library.frame(width: 235).background(Studi0Theme.sidebar)
                Divider()
                ScrollView { composer.padding(24) }.frame(width: 330).background(panelColor.opacity(0.5))
                Divider()
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(studio.current == nil ? "A little imagination. All local." : "Your screening room.").font(Studi0Theme.font(size: 24, weight: .medium))
                            Text(studio.current?.state ?? "Describe a scene and make it move.").font(Studi0Theme.font(size: 12)).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    preview.frame(maxWidth: .infinity, maxHeight: .infinity)
                    if let job = studio.current {
                        HStack(spacing: 8) {
                            tag("\(job.width) × \(job.height)")
                            tag("\(job.frames) frames")
                            tag("24 fps")
                            if job.mode != "Imported" { tag("Seed \(job.seed)") }
                            Spacer()
                            Text(time(job.elapsed)).monospacedDigit().foregroundStyle(.secondary).font(.caption)
                        }
                        Text(job.prompt).font(Studi0Theme.font(size: 13)).lineLimit(3).textSelection(.enabled)
                        HStack {
                            Button("Reuse settings", systemImage: "arrow.uturn.backward") { studio.reuse(job) }.disabled(job.mode == "Imported")
                            Button("Show in Finder", systemImage: "folder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: job.output)]) }
                            Spacer()
                            Button("Export video…", systemImage: "square.and.arrow.up") { studio.export(job) }.disabled(!["Completed", "Imported", "Preview failed"].contains(job.state))
                        }.font(Studi0Theme.font(size: 11))
                    }
                    HStack {
                        Button { showLogs.toggle() } label: { Label(showLogs ? "Hide runtime log" : "Runtime log", systemImage: "terminal") }
                        Spacer()
                        if let job = studio.current {
                            Button("Open saved log") { NSWorkspace.shared.open(URL(fileURLWithPath: job.output).deletingLastPathComponent().appendingPathComponent("runtime.log")) }.disabled(job.state == "Imported")
                        }
                    }.font(Studi0Theme.font(size: 11)).foregroundStyle(.secondary).buttonStyle(.borderless)
                    if showLogs {
                        ScrollView {
                            Text(studio.logs.isEmpty ? "Runtime messages appear here during a generation. Past logs are saved alongside each video." : studio.logs)
                                .font(.system(size: 10, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(12)
                        }.frame(height: 145).background(.black.opacity(0.3)).clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }.padding(26).frame(maxWidth: .infinity)
            }
            Divider()
            HStack {
                Text("Powered by MiniMax H3").foregroundStyle(.secondary)
                Spacer()
                Text("No account · No generation credits · Runs on your Mac").foregroundStyle(.secondary)
            }.font(Studi0Theme.font(size: 10)).padding(.horizontal, 24).padding(.vertical, 10)
        }.background(Studi0Theme.background).font(Studi0Theme.font(size: 12)).tint(accent)
            .sheet(isPresented: $studio.setup) { SetupView().environmentObject(studio) }
            .sheet(isPresented: $studio.credits) { CreditsView().environmentObject(studio) }
            .alert("Needs attention", isPresented: Binding(get: { studio.error != nil }, set: { if !$0 { studio.error = nil } })) { Button("OK") { studio.error = nil } } message: { Text(studio.error ?? "") }
            .confirmationDialog("Move this generation to Trash?", isPresented: Binding(get: { deleteCandidate != nil }, set: { if !$0 { deleteCandidate = nil } })) {
                Button("Move to Trash", role: .destructive) { if let job = deleteCandidate { studio.remove(job) }; deleteCandidate = nil }
            }
    }
    var library: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack { Text("LIBRARY").font(.system(size: 10, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary); Spacer(); Text("\(studio.items.count)").font(.caption).foregroundStyle(.secondary) }
            Button { studio.selected = nil } label: { Label("New generation", systemImage: "plus").frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4) }.accessibilityIdentifier("newGeneration")
            Studi0Field(placeholder: "Search generations", text: $studio.search).font(Studi0Theme.font(size: 11))
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(studio.filtered) { job in
                        Button { studio.selected = job.id } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                if let image = NSImage(contentsOfFile: job.thumbnail) {
                                    Image(nsImage: image).resizable().aspectRatio(contentMode: .fill).frame(height: 96).clipped().clipShape(RoundedRectangle(cornerRadius: 6))
                                } else {
                                    ZStack { Color.white.opacity(0.04); Image(systemName: job.state == "Failed" ? "exclamationmark.triangle" : "film.stack").foregroundStyle(.secondary) }.frame(height: 72).clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                Text(job.prompt).font(Studi0Theme.font(size: 11, weight: .medium)).lineLimit(2).multilineTextAlignment(.leading)
                                HStack { Text(job.state).foregroundStyle(job.state == "Completed" ? accent : .secondary); Spacer(); Text(job.created, style: .date).foregroundStyle(.secondary) }.font(Studi0Theme.font(size: 9))
                            }.padding(9).background(studio.selected == job.id ? accent.opacity(0.1) : Color.white.opacity(0.02)).clipShape(RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(studio.selected == job.id ? accent.opacity(0.5) : .clear))
                        }.buttonStyle(.plain).contextMenu {
                            Button("Reuse settings") { studio.reuse(job) }.disabled(job.mode == "Imported")
                            Button("Move to Trash", role: .destructive) { deleteCandidate = job }.disabled(job.id == studio.activeID)
                        }
                    }
                    if studio.items.isEmpty { Text("Your videos will live here.\nEvery prompt and seed, saved.").font(Studi0Theme.font(size: 12)).foregroundStyle(.secondary).padding(.top, 30) }
                }
            }
            Button("Import past video…", systemImage: "square.and.arrow.down") { studio.importVideos() }.font(Studi0Theme.font(size: 11)).buttonStyle(.borderless)
        }.padding(16)
    }
    var composer: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 5) { Text("Make a scene.").font(Studi0Theme.font(size: 22, weight: .medium)); Text("Text → video + stereo audio").font(Studi0Theme.font(size: 11)).foregroundStyle(.secondary) }
            VStack(alignment: .leading, spacing: 9) {
                label("01", "Describe your video")
                OverlayTextEditor(text: $studio.prompt).padding(9).frame(height: 155).background(Color.white.opacity(0.035)).clipShape(RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.1))).accessibilityIdentifier("promptEditor")
                Text("Add movement, lighting, and the sounds you want to hear.").font(Studi0Theme.font(size: 10)).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 14) {
                label("02", "Choose your canvas")
                Picker("Resolution", selection: $studio.resolution) {
                    Text("384 × 256 · Quick test").tag("384 × 256")
                    Text("640 × 352 · Landscape").tag("640 × 352")
                    Text("352 × 640 · Portrait").tag("352 × 640")
                    Text("512 × 512 · Square").tag("512 × 512")
                    Text("832 × 480 · Wide").tag("832 × 480")
                }
                Picker("Length", selection: $studio.frames) {
                    Text("0.92 sec · 22 frames").tag(22)
                    Text("2.33 sec · 56 frames").tag(56)
                    Text("5.17 sec · 124 frames").tag(124)
                }
                Picker("Quality", selection: $studio.mode) {
                    Text("Fast · 4 steps").tag("Fast · 4 steps")
                    Text("Base · 49 steps").tag("Base · 49 steps")
                }
                HStack { Text("Seed"); Spacer(); Studi0Field(placeholder: "42", text: $studio.seed).multilineTextAlignment(.trailing).frame(width: 110); Button { studio.seed = "\(UInt32.random(in: 0...UInt32.max))" } label: { Image(systemName: "dice") }.help("Randomize seed") }
                Text(studio.mode.hasPrefix("Fast") ? "Four-step pi-H3 adapter. Start small: larger clips take longer and need more memory." : "Original schedule. Much slower; this full schedule has not been visually validated on this Mac.")
                    .font(Studi0Theme.font(size: 10)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.font(Studi0Theme.font(size: 12))
            VStack(alignment: .leading, spacing: 11) {
                label("03", "Bring it to life")
                Button { studio.start() } label: { HStack { Image(systemName: "play.fill"); Text("Generate video").fontWeight(.semibold); Spacer(); Image(systemName: "arrow.up.right") }.padding(.vertical, 9).padding(.horizontal, 8).foregroundStyle(accent) }
                    .buttonStyle(.borderedProminent).tint(primarySlate).disabled(studio.busy || studio.downloading || studio.checking).accessibilityIdentifier("generateButton")
                if studio.busy {
                    HStack { ProgressView().controlSize(.small); Text(studio.active?.detail ?? "Working…").font(Studi0Theme.font(size: 10)); Spacer() }
                    Button("Cancel generation", role: .destructive) { studio.cancel() }.font(Studi0Theme.font(size: 11)).accessibilityIdentifier("cancelButton")
                } else {
                    Text("Runs entirely on your Mac. Allow minutes, not seconds.").font(Studi0Theme.font(size: 10)).foregroundStyle(.secondary)
                }
            }
        }
    }
    @ViewBuilder var preview: some View {
        if let job = studio.current, ["Completed", "Imported"].contains(job.state), FileManager.default.fileExists(atPath: job.preview) {
            MovieView(url: URL(fileURLWithPath: job.preview)).id(job.preview).clipShape(RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.08)))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 14).fill(LinearGradient(colors: [Color(red: 0.18, green: 0.22, blue: 0.28), panelColor, .black.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing))
                VStack(spacing: 16) {
                    if studio.current?.id == studio.activeID && studio.busy { ProgressView().scaleEffect(1.2) } else { Image(systemName: "play.rectangle.on.rectangle").font(Studi0Theme.font(size: 50, weight: .ultraLight)).foregroundStyle(accent.opacity(0.7)) }
                    Text(studio.current?.detail ?? "Your next idea goes here.").font(Studi0Theme.font(size: 16, weight: .medium)).multilineTextAlignment(.center)
                    Text(studio.current == nil ? "Write a prompt. Pick a canvas. Press play." : "Prompts and videos stay on this Mac.").font(Studi0Theme.font(size: 11)).foregroundStyle(.secondary)
                }.padding(32)
            }.overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.08)))
        }
    }
    func label(_ number: String, _ text: String) -> some View { HStack(spacing: 8) { Text(number).font(.system(size: 10, design: .monospaced)).foregroundStyle(accent); Text(text).font(Studi0Theme.font(size: 12, weight: .medium)) } }
    func tag(_ text: String) -> some View { Text(text).font(.system(size: 9, design: .monospaced)).padding(.horizontal, 7).padding(.vertical, 5).background(.white.opacity(0.05)).clipShape(Capsule()) }
    func time(_ value: Double) -> String { value > 0 ? "\(Int(value) / 60)m \(Int(value) % 60)s" : "" }
}
struct MovieView: NSViewRepresentable {
    let url: URL
    // Avoid the SwiftUI VideoPlayer overlay: its generic VideoPlayerView superclass
    // metadata aborts on the tested macOS 26 / Swift 6.4 SDK combination.
    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView(); view.controlsStyle = .floating
        view.videoGravity = .resizeAspect; view.player = AVPlayer(url: url)
        return view
    }
    func updateNSView(_ view: AVPlayerView, context: Context) {
        if (view.player?.currentItem?.asset as? AVURLAsset)?.url != url { view.player?.replaceCurrentItem(with: AVPlayerItem(url: url)) }
    }
    static func dismantleNSView(_ view: AVPlayerView, coordinator: ()) {
        view.player?.pause(); view.player?.replaceCurrentItem(with: nil)
    }
}
struct OverlayTextEditor: NSViewRepresentable {
    @Binding var text: String
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView(); scroll.drawsBackground = false
        scroll.hasVerticalScroller = true; scroll.scrollerStyle = .overlay; scroll.autohidesScrollers = true
        let view = NSTextView(); view.isRichText = false; view.drawsBackground = false
        view.font = NSFont(name: "Poppins-Regular", size: 13); view.textColor = .labelColor
        view.insertionPointColor = NSColor(calibratedRed: 1, green: 0.982, blue: 0.46, alpha: 1)
        view.selectedTextAttributes = [.backgroundColor: NSColor(calibratedRed: 1, green: 0.982, blue: 0.46, alpha: 0.3), .foregroundColor: NSColor.labelColor]
        view.isVerticallyResizable = true; view.isHorizontallyResizable = false
        view.autoresizingMask = [.width]; view.textContainer?.widthTracksTextView = true
        view.textContainerInset = NSSize(width: 3, height: 4)
        view.string = text; view.delegate = context.coordinator; view.setAccessibilityIdentifier("promptEditor")
        scroll.documentView = view; return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        if let view = scroll.documentView as? NSTextView, view.string != text { view.string = text }
    }
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: OverlayTextEditor
        init(_ parent: OverlayTextEditor) { self.parent = parent }
        func textDidChange(_ notification: Notification) { if let view = notification.object as? NSTextView { parent.text = view.string } }
    }
}
struct Studi0Field: View {
    let placeholder: String
    @Binding var text: String
    @FocusState private var focused: Bool
    var body: some View {
        TextField(placeholder, text: $text).textFieldStyle(.plain).focused($focused)
            .padding(.horizontal, 9).padding(.vertical, 7)
            .background(Studi0Theme.background).clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(focused ? accent : .white.opacity(0.1), lineWidth: focused ? 2 : 1))
    }
}
struct SetupView: View {
    @EnvironmentObject var studio: Studio
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack { Text("Set up your local studio.").font(Studi0Theme.font(size: 26, weight: .medium)); Spacer(); Button("Done") { dismiss() }.keyboardShortcut(.cancelAction) }
            Text("The runtime is already included. Bring an existing model folder, or choose an empty folder on a spacious drive and download the required files.").foregroundStyle(.secondary)
            HStack(spacing: 24) {
                fact("Apple silicon", "macOS 26 or later")
                fact("48 GB+ memory", "64 GB+ recommended")
                fact("~128 GB models", "+45 GiB free scratch")
            }.padding(18).frame(maxWidth: .infinity).background(panelColor).clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 8) {
                Text("MODEL LOCATION").font(.system(size: 10, weight: .semibold, design: .monospaced)).foregroundStyle(accent)
                HStack { Studi0Field(placeholder: "Choose a folder…", text: $studio.modelRoot); Button("Choose…") { studio.chooseModels() } }.disabled(studio.busy || studio.downloading || studio.checking)
                Text(studio.missingDescription()).font(.caption).foregroundStyle(.secondary)
            }
            if studio.downloading || studio.checking {
                ProgressView(value: studio.downloadFraction)
                HStack { Text(studio.downloadStatus).font(.caption).lineLimit(2); Spacer(); Button("Stop") { studio.stopDownload() } }
                Text("Downloads resume after interruption. Hash verification can take several minutes for the largest files.").font(.caption).foregroundStyle(.secondary)
            } else {
                HStack {
                    Button("Download / repair models") { studio.verifyModels(download: true) }.buttonStyle(.borderedProminent).tint(primarySlate).foregroundStyle(.black)
                    Button("Verify existing files") { studio.verifyModels(download: false) }
                    Spacer()
                }.disabled(studio.modelRoot.isEmpty || studio.busy)
                Text(studio.downloadStatus.isEmpty ? "Downloads come directly from pinned Hugging Face revisions. SHA-256 checks protect the large weight files. No Python, Homebrew, or terminal setup is required." : studio.downloadStatus).font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            HStack {
                Link("Model license ↗", destination: URL(string: "https://huggingface.co/MiniMaxAI/MiniMax-H3/blob/main/LICENSE")!).font(Studi0Theme.font(size: 10)).foregroundStyle(.secondary)
                Spacer()
                Button("Open library") { NSWorkspace.shared.open(studio.library.root) }
            }
        }.padding(30).frame(width: 740).background(Studi0Theme.background).font(Studi0Theme.font(size: 12)).tint(accent)
    }
    func fact(_ title: String, _ detail: String) -> some View { VStack(alignment: .leading, spacing: 5) { Text(title).font(Studi0Theme.font(size: 14, weight: .semibold)); Text(detail).font(Studi0Theme.font(size: 10)).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading) }
}
struct CreditsView: View {
    @EnvironmentObject var studio: Studio
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack { Text("Made possible by open work.").font(Studi0Theme.font(size: 24, weight: .medium)); Spacer(); Button("Done") { dismiss() } }
            Text("H3 Local · 1.0.0\nNative Mac app by Timothy Nice. An independent project, unaffiliated with MiniMax.").font(Studi0Theme.font(size: 12)).foregroundStyle(.secondary)
            credit("MiniMax H3 · MiniMax", "Video and synchronized stereo audio model. Community License.", "https://huggingface.co/MiniMaxAI/MiniMax-H3")
            credit("h3-ncnn-vulkan · nihui", "Native inference runtime (Apache 2.0), with a local ExFAT paging initialization patch.", "https://github.com/nihui/h3-ncnn-vulkan")
            credit("ncnn · Tencent / nihui & contributors", "Neural network inference framework (BSD 3-Clause).", "https://github.com/Tencent/ncnn")
            credit("pi-H3 · Hansheng Chen & collaborators", "Four-step adapter; MiniMax H3 Community License.", "https://huggingface.co/Lakonik/pi-H3")
            credit("MoltenVK · Khronos & contributors", "Vulkan over Metal (Apache 2.0).", "https://github.com/KhronosGroup/MoltenVK")
            credit("FFmpeg · FFmpeg contributors", "This software uses FFmpeg under LGPL v2.1 or later for MP4 previews. Corresponding source and build instructions are included with the download.", "https://ffmpeg.org")
            Text("Also includes LLVM OpenMP, glslang, SPIRV-Tools, SPIRV-Headers, Vulkan-Headers, libvpx, libwebm, Opus, libpng, libjpeg-turbo, libwebp and zlib-ng. Qwen3-VL supplies the model’s text encoder. Full notices preserve the respective authors’ copyrights.").font(Studi0Theme.font(size: 11)).foregroundStyle(.secondary)
            HStack { Button("All third-party notices") { NSWorkspace.shared.open(studio.resources.appendingPathComponent("Licenses")) }; Button("Source & build instructions") { NSWorkspace.shared.open(URL(string: "https://h3-local.vercel.app/#credits")!) } }
        }.padding(30).frame(width: 700).background(Studi0Theme.background).font(Studi0Theme.font(size: 12)).tint(accent)
    }
    func credit(_ title: String, _ detail: String, _ url: String) -> some View { VStack(alignment: .leading, spacing: 4) { Link(title + " ↗", destination: URL(string: url)! ).font(Studi0Theme.font(size: 13, weight: .medium)); Text(detail).font(Studi0Theme.font(size: 11)).foregroundStyle(.secondary) } }
}
