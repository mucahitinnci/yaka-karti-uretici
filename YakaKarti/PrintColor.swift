import Foundation
import CoreGraphics

/// Baskı PDF'i için CMYK renkler.
enum PrintColor {
    struct Profile {
        let space: CGColorSpace
        let name: String
        let identifier: String
    }

    /// Avrupa/Türkiye kuşe baskı standardı FOGRA39 (Adobe uygulamalarıyla gelir); Mac'te yoksa
    /// macOS'un genel CMYK profili.
    static let profile: Profile = {
        let path = "Adobe/Color/Profiles/Recommended/CoatedFOGRA39.icc"
        for dir in FileManager.default.urls(for: .applicationSupportDirectory, in: [.localDomainMask, .userDomainMask]) {
            if let data = try? Data(contentsOf: dir.appendingPathComponent(path)),
               let space = CGColorSpace(iccData: data as CFData), space.model == .cmyk {
                return Profile(space: space, name: "Coated FOGRA39", identifier: "FOGRA39")
            }
        }
        return Profile(space: CGColorSpace(name: CGColorSpace.genericCMYK)!, name: "Genel CMYK", identifier: "Custom")
    }()

    /// Ekran rengini CMYK'ya çevirir. Siyah ve griler yalnızca siyah mürekkeple (K) basılır;
    /// böylece küçük yazılarda renk kayması ve bulanıklık olmaz.
    static func cgColor(_ hex: String) -> CGColor {
        let c = HexColor.parse(hex) ?? (0, 0, 0)
        if c.r == c.g, c.g == c.b {
            return CGColor(colorSpace: CGColorSpaceCreateDeviceCMYK(), components: [0, 0, 0, blackInk(forGray: c.r), 1])!
        }
        let rgb = HexColor.cgColor(hex)
        return rgb.converted(to: profile.space, intent: .perceptual, options: nil) ?? rgb
    }

    /// Ekrandaki griye en yakın görünen siyah mürekkep oranı.
    private static func blackInk(forGray gray: Double) -> CGFloat {
        if gray <= 0 { return 1 }
        if gray >= 1 { return 0 }
        let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
        func distance(_ k: CGFloat) -> Double {
            guard let ink = CGColor(colorSpace: profile.space, components: [0, 0, 0, k, 1]),
                  let seen = ink.converted(to: srgb, intent: .relativeColorimetric, options: nil)?.components, seen.count >= 3
            else { return abs(1 - Double(k) - gray) }
            return abs(Double(seen[0] + seen[1] + seen[2]) / 3 - gray)
        }
        return stride(from: CGFloat(0), through: 1, by: 0.01).min { distance($0) < distance($1) } ?? CGFloat(1 - gray)
    }

    /// PDF'e yazılan "bu dosya şu baskı koşuluna göre hazırlandı" bilgisi.
    static var outputIntent: [CFString: Any] {
        [kCGPDFXOutputIntentSubtype: "GTS_PDFX",
         kCGPDFXOutputConditionIdentifier: profile.identifier,
         kCGPDFXOutputCondition: profile.name,
         kCGPDFXRegistryName: "http://www.color.org",
         kCGPDFXInfo: profile.name,
         kCGPDFXDestinationOutputProfile: profile.space]
    }
}
