import Foundation

/// Türkçe kurallarına uygun metin işlemleri.
///
/// Harf dönüşümünde her kelimenin Türkçe mi yabancı mı olduğuna bakılır:
/// Türkçe kelimede i → İ, ı → I ("ismail ışık" → "İSMAİL IŞIK");
/// yabancı kelimede i → I ("William Smith" → "WILLIAM SMITH").
enum TurkishText {
    static let locale = Locale(identifier: "tr_TR")
    static let latinLocale = Locale(identifier: "en_US_POSIX")

    /// Hücre ya da alan değeri: içinde harf ya da rakam yoksa ("-", "—", ".", "/") boş sayılır.
    static func meaningful(_ s: String) -> String {
        s.contains { $0.isLetter || $0.isNumber } ? s : ""
    }

    /// Baştaki/sondaki boşlukları atar, aradaki boşlukları teke indirir.
    static func clean(_ s: String) -> String {
        s.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
            .joined(separator: " ")
    }

    static func upper(_ s: String) -> String { s.uppercased(with: locale) }
    static func lower(_ s: String) -> String { s.lowercased(with: locale) }

    static func apply(_ letterCase: LetterCase, to s: String) -> String {
        if letterCase == .asIs { return s }
        let words = s.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        let origins = NameOrigin.resolve(words)
        return zip(words, origins).map { word, turkish in
            // Türkçe kelimede i/ı noktası bilinen yazılışa göre düzeltilir ("ISIK" → "IŞIK" değil, "ISIK"; "Ismail" → "İsmail").
            let w = turkish ? NameOrigin.fixDotting(word) : word
            let loc = turkish ? locale : latinLocale
            switch letterCase {
            case .asIs: return word
            case .upper: return w.uppercased(with: loc)
            case .lower: return w.lowercased(with: loc)
            case .title: return titleCase(w, locale: loc)
            }
        }.joined(separator: " ")
    }

    /// "ismail IŞIK" → "İsmail Işık"
    static func titleCase(_ s: String, locale loc: Locale = locale) -> String {
        var result = ""
        var startOfWord = true
        for ch in s.lowercased(with: loc) {
            if startOfWord && ch.isLetter {
                result += String(ch).uppercased(with: loc)
                startOfWord = false
            } else {
                result.append(ch)
                if ch.isWhitespace || "-/(\"“‘.".contains(ch) {
                    startOfWord = true
                } else if ch.isLetter || ch.isNumber {
                    startOfWord = false
                }
            }
        }
        return result
    }

    /// Arama için sadeleştirilmiş biçim: büyük/küçük harf ve Türkçe karakter farkı gözetilmez.
    static func searchKey(_ s: String) -> String {
        var out = ""
        for ch in clean(s) {
            switch ch {
            case "ı", "İ", "I", "î", "Î": out.append("i")
            case "ş", "Ş": out.append("s")
            case "ğ", "Ğ": out.append("g")
            case "ü", "Ü", "û", "Û": out.append("u")
            case "ö", "Ö": out.append("o")
            case "ç", "Ç": out.append("c")
            case "â", "Â": out.append("a")
            default: out += String(ch).lowercased(with: latinLocale)
            }
        }
        return out
    }
}
