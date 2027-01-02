import Foundation
import CoreGraphics

/// Kartta yukarıdan aşağıya yer alan metin alanları. Kurum isteğe bağlıdır.
enum CardField: String, Codable, CaseIterable, Identifiable {
    case name
    case title
    case org

    var id: String { rawValue }

    var label: String {
        switch self {
        case .name: return "İsim"
        case .title: return "Unvan"
        case .org: return "Kurum"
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

/// Bir kartın üzerinde görünen metinler.
struct CardText: Equatable {
    var name: String
    var title: String
    var org = ""

    subscript(field: CardField) -> String {
        switch field { case .name: return name; case .title: return title; case .org: return org }
    }
    var isEmpty: Bool { name.isEmpty && title.isEmpty && org.isEmpty }
}

/// Bir metin alanının (isim, unvan ya da kurum) stili.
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

/// Kartların hangi biçimde kaydedileceği.
enum OutputKind: String, CaseIterable, Identifiable {
    case print, digital, jpg
    var id: String { rawValue }
    var label: String {
        switch self { case .print: return "PDF · Baskı için"; case .digital: return "PDF · Dijital için"; case .jpg: return "JPG" }
    }
    var summary: String {
        switch self {
        case .print: return "Matbaa için tek dosya. Baskı renkleri (CMYK), tam kalite."
        case .digital: return "WhatsApp ve e-posta için tek, küçük dosya. Ekran renkleri."
        case .jpg: return "Yeni bir klasöre her kişi için ayrı resim."
        }
    }
    var symbol: String {
        switch self { case .print: return "printer"; case .digital: return "paperplane"; case .jpg: return "photo.on.rectangle" }
    }
    var fileExtension: String { self == .jpg ? "jpg" : "pdf" }
    /// Önerilen dosya adına eklenir; türler birbirinin üzerine yazılmaz.
    var fileSuffix: String { self == .print ? " - Baskı" : self == .digital ? " - Dijital" : "" }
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
    var orgStyle: FieldStyle
    var hAlign: HAlign = .center
    var vAlign: VAlign = .middle

    /// Alanın stili. Punto, isim > unvan > kurum farkı gözle görülsün diye üst sınırla döner.
    func style(for field: CardField) -> FieldStyle {
        var s: FieldStyle
        switch field { case .name: s = nameStyle; case .title: s = titleStyle; case .org: s = orgStyle }
        if let limit = sizeLimit(for: field) { s.fontSize = min(s.fontSize, limit) }
        return s
    }

    /// Unvan ismin en çok %60'ı, kurum unvanın en çok %80'i kadar olabilir.
    func sizeLimit(for field: CardField) -> Double? {
        switch field {
        case .name: return nil
        case .title: return max(1, (nameStyle.fontSize * 0.6).rounded())
        case .org: return max(1, (style(for: .title).fontSize * 0.8).rounded())
        }
    }

    mutating func setStyle(_ style: FieldStyle, for field: CardField) {
        switch field { case .name: nameStyle = style; case .title: titleStyle = style; case .org: orgStyle = style }
    }

    /// Kurum stili belirlenmemişse unvanla aynı görünüm, daha küçük punto.
    static func orgStyle(from title: FieldStyle) -> FieldStyle {
        var s = title
        s.fontSize = max(1, (title.fontSize * 0.78).rounded())
        return s
    }

    static func makeDefault() -> TemplateSettings {
        let family = FontCatalog.defaultFamily
        let bold = FontCatalog.closestMember(in: family, toWeight: 9, italic: false)
        let regular = FontCatalog.closestMember(in: family, toWeight: 5, italic: false)
        let title = FieldStyle(fontName: regular?.postScriptName ?? "Helvetica",
                               fontSize: 16, colorHex: "#333333", letterCase: .asIs, tracking: 0, wrap: true)
        return TemplateSettings(
            widthMM: 90,
            heightMM: 130,
            dpi: 300,
            textArea: .defaultTextArea,
            fontFamily: family,
            nameStyle: FieldStyle(fontName: bold?.postScriptName ?? "Helvetica-Bold",
                                  fontSize: 28, colorHex: "#000000", letterCase: .asIs,
                                  tracking: 0, wrap: true),
            titleStyle: title,
            orgStyle: orgStyle(from: title)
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
        orgStyle = try c.decodeIfPresent(FieldStyle.self, forKey: .orgStyle) ?? TemplateSettings.orgStyle(from: titleStyle)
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
    var org = ""
    /// Kullanıcının yalnızca bu kart için yazdığı metin. Harf dönüşümü bunun üzerine de uygulanır.
    var nameOverride: String?
    var titleOverride: String?
    var orgOverride: String?
    /// "Yeni Sayfa" ile elle eklenen kişi.
    var isManual = false

    /// Kimlik (id) kaydedilmez; dosyadan okunan her kişi yeni bir kimlik alır.
    private enum CodingKeys: String, CodingKey {
        case name, title, org, nameOverride, titleOverride, orgOverride, isManual
    }

    /// Kimlik dışında aynı içeriğe sahip mi?
    func hasSameContent(as o: Person) -> Bool {
        isManual == o.isManual && CardField.allCases.allSatisfy { raw($0) == o.raw($0) && override($0) == o.override($0) }
    }

    var isEmpty: Bool { CardField.allCases.allSatisfy { (override($0) ?? raw($0)).isEmpty } }

    func raw(_ field: CardField) -> String {
        switch field { case .name: return name; case .title: return title; case .org: return org }
    }
    func override(_ field: CardField) -> String? {
        switch field { case .name: return nameOverride; case .title: return titleOverride; case .org: return orgOverride }
    }

    mutating func setRaw(_ value: String, for field: CardField) {
        switch field { case .name: name = value; case .title: title = value; case .org: org = value }
    }
    mutating func setOverride(_ value: String?, for field: CardField) {
        switch field { case .name: nameOverride = value; case .title: titleOverride = value; case .org: orgOverride = value }
    }
}

extension Person {
    /// 1.7'den önceki şablonlarda kurum yoktur.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(name: try c.decode(String.self, forKey: .name),
                  title: try c.decode(String.self, forKey: .title),
                  org: try c.decodeIfPresent(String.self, forKey: .org) ?? "",
                  nameOverride: try c.decodeIfPresent(String.self, forKey: .nameOverride),
                  titleOverride: try c.decodeIfPresent(String.self, forKey: .titleOverride),
                  orgOverride: try c.decodeIfPresent(String.self, forKey: .orgOverride),
                  isManual: try c.decodeIfPresent(Bool.self, forKey: .isManual) ?? false)
    }
}

enum Units {
    static func mmToPt(_ mm: Double) -> CGFloat { CGFloat(mm / 25.4 * 72.0) }
}
