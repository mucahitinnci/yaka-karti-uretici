import AppKit

/// Bir font ailesindeki tek bir ağırlık/stil.
struct FontMember: Hashable, Identifiable {
    let postScriptName: String
    let styleName: String
    /// NSFontManager ağırlığı (0…15; 5 = Regular, 9 = Bold)
    let weight: Int
    let isItalic: Bool

    var id: String { postScriptName }
}

/// Bilgisayarda yüklü fontlar.
enum FontCatalog {
    static let families: [String] = NSFontManager.shared.availableFontFamilies
        .filter { !$0.hasPrefix(".") }
        .sorted { $0.localizedStandardCompare($1) == .orderedAscending }

    static var defaultFamily: String {
        for candidate in ["Helvetica Neue", "Helvetica", "Arial"] where families.contains(candidate) {
            return candidate
        }
        return families.first ?? "Helvetica"
    }

    private static var cache: [String: [FontMember]] = [:]

    static func members(of family: String) -> [FontMember] {
        if let cached = cache[family] { return cached }
        let raw = NSFontManager.shared.availableMembers(ofFontFamily: family) ?? []
        var result: [FontMember] = []
        for item in raw where item.count >= 4 {
            guard let ps = item[0] as? String else { continue }
            let style = (item[1] as? String) ?? ps
            let weight = (item[2] as? NSNumber)?.intValue ?? 5
            let traits = (item[3] as? NSNumber)?.uintValue ?? 0
            let italic = traits & NSFontTraitMask.italicFontMask.rawValue != 0
            result.append(FontMember(postScriptName: ps, styleName: style, weight: weight, isItalic: italic))
        }
        result.sort { a, b in
            if a.isItalic != b.isItalic { return !a.isItalic }
            return a.weight < b.weight
        }
        cache[family] = result
        return result
    }

    static func closestMember(in family: String, toWeight weight: Int, italic: Bool) -> FontMember? {
        let list = members(of: family)
        let sameStyle = list.filter { $0.isItalic == italic }
        let pool = sameStyle.isEmpty ? list : sameStyle
        return pool.min { abs($0.weight - weight) < abs($1.weight - weight) }
    }

    static func member(postScriptName: String) -> FontMember? {
        guard let font = NSFont(name: postScriptName, size: 12), let family = font.familyName else { return nil }
        return members(of: family).first { $0.postScriptName == postScriptName }
    }

    static func isInstalled(postScriptName: String) -> Bool {
        NSFont(name: postScriptName, size: 12)?.fontName == postScriptName
    }
}
