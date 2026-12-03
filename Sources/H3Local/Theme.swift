import SwiftUI
import CoreText

// Canonical HSL values from Timothy Nice's Studi0-design.md.
enum Studi0Theme {
    static let background = hsl(210, 15, 15)
    static let card = hsl(214, 19, 18)
    static let sidebar = hsl(210, 14, 12)
    static let primary = hsl(215, 20, 45)
    static let brand = hsl(58, 100, 73)
    static let secondary = hsl(210, 12, 22)
    static func hsl(_ hue: Double, _ saturation: Double, _ lightness: Double) -> Color {
        let s = saturation / 100, l = lightness / 100
        let v = l + s * min(l, 1-l)
        return Color(hue: hue / 360, saturation: v == 0 ? 0 : 2 * (1 - l / v), brightness: v)
    }
    static func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let face = weight == .bold ? "Bold" : weight == .semibold ? "SemiBold" : weight == .medium ? "Medium" : "Regular"
        return .custom("Poppins-\(face)", size: size)
    }
    static func registerFonts() {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("Fonts"), let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        for file in files where file.pathExtension == "ttf" { CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil) }
    }
}
