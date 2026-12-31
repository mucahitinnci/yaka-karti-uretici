import Foundation
import CoreGraphics

/// Kartta yer alan iki metin alanı.
enum CardField: String, Codable, CaseIterable, Identifiable {
    case name
    case title

    var id: String { rawValue }

    var label: String {
        switch self {
        case .name: return "İsim"
        case .title: return "Unvan"
        }
    }
}

/// Harf dönüşümü seçenekleri.
enum LetterCase: String, Codable, CaseIterable, Identifiable {
    case asIs
    case upper
    case title
    case lower

    var id: String { rawValue }

    var label: String {
        switch self {
        case .asIs: return "Listedeki gibi"
        case .upper: return "TÜMÜ BÜYÜK"
        case .title: return "Baş Harfler Büyük"
        case .lower: return "tümü küçük"
        }
    }
}

/// Bir metin alanının (isim ya da unvan) stili.
struct FieldStyle: Codable, Equatable {
    /// Seçili ağırlığın PostScript adı (ör. "HelveticaNeue-Bold").
    var fontName: String
    /// Başlangıç puntosu; sığmazsa otomatik küçülür.
    var fontSize: Double
    /// "#RRGGBB"
    var colorHex: String
    var letterCase: LetterCase
    /// Harf aralığı, em'in binde biri cinsinden (0 = normal).
    var tracking: Double
    /// "Sığmazsa iki satıra böl"
    var wrap: Bool
}

/// Metnin alan içindeki yatay hizası.
enum HAlign: String, Codable, CaseIterable, Identifiable {
    case left, center, right
    var id: String { rawValue }
    var label: String {
        switch self { case .left: return "Sola"; case .center: return "Ortala"; case .right: return "Sağa" }
    }
    var symbol: String {
        switch self { case .left: return "text.alignleft"; case .center: return "text.aligncenter"; case .right: return "text.alignright" }
    }
}

/// Metnin alan içindeki dikey hizası.
enum VAlign: String, Codable, CaseIterable, Identifiable {
    case top, middle, bottom
    var id: String { rawValue }
    var label: String {
        switch self { case .top: return "Üste"; case .middle: return "Ortala"; case .bottom: return "Alta" }
    }
    var symbol: String {
        switch self { case .top: return "align.vertical.top"; case .middle: return "align.vertical.center"; case .bottom: return "align.vertical.bottom" }
    }
}

/// PDF'in kullanım amacı.
enum PDFPurpose: String, CaseIterable, Identifiable {
    case print, digital
    var id: String { rawValue }
    var label: String { self == .print ? "Baskı" : "Dijital" }
    var summary: String {
        self == .print ? "tam kalite, matbaaya uygun" : "küçük dosya, WhatsApp ve e-posta için"
    }
    /// Önerilen dosya adına eklenir; baskı dosyasının üzerine yazılmasını önler.
    var fileSuffix: String { self == .print ? "" : " - Dijital" }
}

/// Kart üzerinde 0…1 aralığında, sol üst köşe başlangıçlı dikdörtgen.
struct NormRect: Codable, Equatable {
    var x: Double
    var y: Double
    var w: Double
    var h: Double

    static let defaultTextArea = NormRect(x: 0.1, y: 0.55, w: 0.8, h: 0.25)
}

/// Şablonda saklanan tüm ayarlar.
struct TemplateSettings: Codable, Equatable {
    var widthMM: Double
    var heightMM: Double
    var dpi: Double
    var textArea: NormRect
    var fontFamily: String
    var nameStyle: FieldStyle
    var titleStyle: FieldStyle
    var hAlign: HAlign = .center
    var vAlign: VAlign = .middle

    func style(for field: CardField) -> FieldStyle {
        field == .name ? nameStyle : titleStyle
    }

    mutating func setStyle(_ style: FieldStyle, for field: CardField) {
        if field == .name { nameStyle = style } else { titleStyle = style }
    }

    static func makeDefault() -> TemplateSettings {
        let family = FontCatalog.defaultFamily
        let bold = FontCatalog.closestMember(in: family, toWeight: 9, italic: false)
        let regular = FontCatalog.closestMember(in: family, toWeight: 5, italic: false)
        return TemplateSettings(
            widthMM: 90,
            heightMM: 130,
            dpi: 300,
            textArea: .defaultTextArea,
            fontFamily: family,
            nameStyle: FieldStyle(fontName: bold?.postScriptName ?? "Helvetica-Bold",
                                  fontSize: 28, colorHex: "#000000", letterCase: .asIs,
                                  tracking: 0, wrap: true),
            titleStyle: FieldStyle(fontName: regular?.postScriptName ?? "Helvetica",
                                   fontSize: 16, colorHex: "#333333", letterCase: .asIs,
                                   tracking: 0, wrap: true)
        )
    }
}

extension TemplateSettings {
    /// Eski şablonlarda bulunmayan alanlar varsayılan değerle okunur.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        widthMM = try c.decode(Double.self, forKey: .widthMM)
        heightMM = try c.decode(Double.self, forKey: .heightMM)
        dpi = try c.decode(Double.self, forKey: .dpi)
        textArea = try c.decode(NormRect.self, forKey: .textArea)
        fontFamily = try c.decode(String.self, forKey: .fontFamily)
        nameStyle = try c.decode(FieldStyle.self, forKey: .nameStyle)
        titleStyle = try c.decode(FieldStyle.self, forKey: .titleStyle)
        hAlign = try c.decodeIfPresent(HAlign.self, forKey: .hAlign) ?? .center
        vAlign = try c.decodeIfPresent(VAlign.self, forKey: .vAlign) ?? .middle
    }
}

/// .yakakarti dosyasının içeriği (JSON). Tasarım dosyası içine gömülüdür.
struct TemplateFile: Codable {
    var format: String = "yakakarti"
    var version: Int = 1
    var designFileName: String
    var designData: Data
    var settings: TemplateSettings
    /// İsim listesi, tek karta yapılan düzeltmeler ve elle eklenen sayfalar. Eski şablonlarda yoktur.
    var people: [Person]?
    var listFileName: String?
}

/// Listedeki bir kişi (bir sayfa).
struct Person: Identifiable, Codable {
    let id = UUID()
    var name: String
    var title: String
    /// Kullanıcının yalnızca bu kart için yazdığı metin. Harf dönüşümü bunun üzerine de uygulanır.
    var nameOverride: String?
    var titleOverride: String?
    /// "Yeni Sayfa" ile elle eklenen kişi.
    var isManual = false

    /// Kimlik (id) kaydedilmez; dosyadan okunan her kişi yeni bir kimlik alır.
    private enum CodingKeys: String, CodingKey { case name, title, nameOverride, titleOverride, isManual }

    /// Kimlik dışında aynı içeriğe sahip mi?
    func hasSameContent(as o: Person) -> Bool {
        name == o.name && title == o.title && nameOverride == o.nameOverride
            && titleOverride == o.titleOverride && isManual == o.isManual
    }

    var isEmpty: Bool { (nameOverride ?? name).isEmpty && (titleOverride ?? title).isEmpty }

    func raw(_ field: CardField) -> String { field == .name ? name : title }
    func override(_ field: CardField) -> String? { field == .name ? nameOverride : titleOverride }

    mutating func setOverride(_ value: String?, for field: CardField) {
        if field == .name { nameOverride = value } else { titleOverride = value }
    }
}

enum Units {
    static func mmToPt(_ mm: Double) -> CGFloat { CGFloat(mm / 25.4 * 72.0) }
}
