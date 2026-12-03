import Foundation

/// Curated recipes for the engines supported by this release, not hardware guarantees.
public extension GenerationModel {
    var canvasPresets: [String] {
        if backend == .h3 { return ["384 × 256", "640 × 352", "352 × 640", "512 × 512", "832 × 480"] }
        if isVideo { return ["\(defaultWidth) × \(defaultHeight)", "384 × 256", "512 × 512", "768 × 448", "448 × 768"].uniqued() }
        if recipeID == "sd1" { return ["512 × 512", "768 × 512", "512 × 768", "768 × 768"] }
        return ["1024 × 1024", "1152 × 768", "768 × 1152", "1344 × 768", "768 × 1344", "768 × 768"]
    }
    var framePresets: [Int] {
        if backend == .h3 { return [22, 56, 124] }
        return isVideo ? [25, 49, 81, 121, 161, 241] : [1]
    }
    var stepPresets: [Int] {
        switch recipeID {
        case "sdxl", "sd1": return [20, 25, 30, 40, 50]
        case "wan22-ti2v": return [10, 20, 30, 40]
        case "flux2-klein": return [4, 8]
        default: return [4, 8, 12]
        }
    }
    var guidancePresets: [Double] {
        switch recipeID {
        case "sdxl", "sd1": return [4, 5, 7, 7.5, 9]
        case "wan22-ti2v": return [3, 4, 5, 6, 7]
        default: return [1]
        }
    }
    var supportsNegativePrompt: Bool { ["sdxl", "sd1", "wan22-ti2v"].contains(recipeID) }
    var strengths: String {
        switch recipeID {
        case "sd1": return "Compact still-image workflows at 512 pixels, with reference images and negative prompts. Family guidance; checkpoint style depends on its training."
        case "sdxl": return "General-purpose still images, illustration, and flexible guidance with negative prompts."
        case "flux2-klein": return "Quick four-step still-image drafts and reference-image workflows."
        case "ernie-turbo": return "Quick eight-step text-to-image exploration."
        case "wan22-ti2v": return "Silent text-to-video and image-to-video with adjustable guidance."
        case "h3": return "Text-to-video with synchronized audio; fast adapter or base quality."
        default: return "Text-to-video and image-to-video with generated audio at 25 fps."
        }
    }
    var weaknesses: String {
        switch recipeID {
        case "sd1": return "Older 512-pixel model family; large canvases, fine text and anatomy can need retries. Consult the checkpoint model card for training-specific tradeoffs."
        case "sdxl": return "More sampling steps than distilled image models; fine text and anatomy can need retries."
        case "flux2-klein", "ernie-turbo": return "Distilled settings favor speed; more steps or guidance do not necessarily improve results."
        case "wan22-ti2v": return "No audio output; longer clips and larger canvases increase memory use and render time."
        case "h3": return "Very large weights (~128 GB), 48 GB+ memory and 45 GiB free scratch space."
        default: return "Large model and text encoder; loading can take minutes. Audio and motion may need retries."
        }
    }
    var limitations: String {
        let input = supportsInputImage ? "Reference images use a fixed 0.75 strength and center crop." : "Text input only; no reference images."
        if backend == .h3 { return "\(input) 24 fps; 22, 56 or 124 frames; dimensions in multiples of 32. Negative prompts unavailable."
        }
        let temporal = isVideo ? " \(fps) fps; \(id.hasPrefix("ltx") ? "8n+1" : "4n+1") frames, 9–257." : " PNG images; no duration or audio controls."
        return "\(input) Dimensions in multiples of 64, 128–2048 per side.\(temporal) Presets are starting points, not memory guarantees."
    }
    var guide: String {
        let body = "Strengths: \(strengths)\n\nTradeoffs: \(weaknesses)\n\nLimits: \(limitations)"
        guard let source = imported else { return body }
        return "\(name)\nImported \(source.profileID == "sd1" ? "SD 1.x" : "SDXL") recipe · \(defaultSteps) steps · guidance \(defaultGuidance)\n\n\(source.notes ?? "Family guidance below; consult the pinned model card for checkpoint-specific details.")\n\n\(body)"
    }
    var huggingFaceURL: URL {
        if let source = imported { return URL(string: "https://huggingface.co/\(source.repository)/blob/\(source.revision)/README.md")! }
        var components = URLComponents(string: "https://huggingface.co/models")!
        let query: String
        switch recipeID {
        case "h3": query = "MiniMax-H3"
        case "sdxl": query = "stable-diffusion-xl-base-1.0"
        case "flux2-klein": query = "FLUX.2-klein"
        case "ernie-turbo": query = "ERNIE-Image-Turbo"
        case "wan22-ti2v": query = "Wan2.2-TI2V-5B"
        default: query = "LTX-2.3"
        }
        components.queryItems = [URLQueryItem(name: "search", value: query)]
        return components.url!
    }
}
private extension Array where Element: Hashable {
    func uniqued() -> [Element] { var seen = Set<Element>(); return filter { seen.insert($0).inserted } }
}
