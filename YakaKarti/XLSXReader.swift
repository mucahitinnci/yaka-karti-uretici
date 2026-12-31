import Foundation
import Compression

enum XLSXError: LocalizedError {
    case notZip
    case corrupt(String)
    case noSheet

    var errorDescription: String? {
        switch self {
        case .notZip:
            return "Dosya bir Excel (.xlsx) dosyası değil. Eski .xls dosyalarını Excel'de \".xlsx\" olarak kaydedip tekrar deneyin."
        case .corrupt(let detail):
            return "Excel dosyası okunamadı (\(detail))."
        case .noSheet:
            return "Excel dosyasında sayfa bulunamadı."
        }
    }
}

// MARK: - Basit ZIP okuyucu (yalnızca .xlsx için gereken kadarı)

struct ZipArchive {
    struct Entry {
        let method: UInt16
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
    }

    private let bytes: [UInt8]
    private(set) var entries: [String: Entry] = [:]

    init(data: Data) throws {
        bytes = [UInt8](data)
        guard bytes.count >= 22, bytes[0] == 0x50, bytes[1] == 0x4B else { throw XLSXError.notZip }

        // Merkezi dizin sonu kaydını sondan geriye doğru ara.
        var eocd = -1
        var i = bytes.count - 22
        let lowest = max(0, bytes.count - 65_557)
        while i >= lowest {
            if u32(i) == 0x0605_4B50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw XLSXError.corrupt("zip dizini yok") }

        let count = Int(u16(eocd + 10))
        var p = Int(u32(eocd + 16))
        for _ in 0..<count {
            guard p + 46 <= bytes.count, u32(p) == 0x0201_4B50 else {
                throw XLSXError.corrupt("zip dizini bozuk")
            }
            let method = u16(p + 10)
            let comp = Int(u32(p + 20))
            let uncomp = Int(u32(p + 24))
            let nameLen = Int(u16(p + 28))
            let extraLen = Int(u16(p + 30))
            let commentLen = Int(u16(p + 32))
            let offset = Int(u32(p + 42))
            guard p + 46 + nameLen <= bytes.count else { throw XLSXError.corrupt("zip adı bozuk") }
            let name = String(decoding: bytes[(p + 46)..<(p + 46 + nameLen)], as: UTF8.self)
            entries[name] = Entry(method: method, compressedSize: comp,
                                  uncompressedSize: uncomp, localHeaderOffset: offset)
            p += 46 + nameLen + extraLen + commentLen
        }
    }

    func contains(_ name: String) -> Bool { entries[name] != nil }

    func extract(_ name: String) throws -> Data {
        guard let e = entries[name] else { throw XLSXError.corrupt("\(name) yok") }
        let h = e.localHeaderOffset
        guard h + 30 <= bytes.count, u32(h) == 0x0403_4B50 else { throw XLSXError.corrupt("zip kaydı bozuk") }
        let start = h + 30 + Int(u16(h + 26)) + Int(u16(h + 28))
        let end = start + e.compressedSize
        guard end <= bytes.count else { throw XLSXError.corrupt("zip verisi eksik") }
        let src = Array(bytes[start..<end])

        switch e.method {
        case 0:
            return Data(src)
        case 8:
            return try inflate(src, expected: e.uncompressedSize)
        default:
            throw XLSXError.corrupt("desteklenmeyen sıkıştırma")
        }
    }

    private func inflate(_ src: [UInt8], expected: Int) throws -> Data {
        if expected == 0 { return Data() }
        var capacity = max(expected, src.count * 4, 1024)
        for _ in 0..<6 {
            var dst = [UInt8](repeating: 0, count: capacity)
            let n = src.withUnsafeBufferPointer { s in
                dst.withUnsafeMutableBufferPointer { d in
                    compression_decode_buffer(d.baseAddress!, capacity, s.baseAddress!, s.count,
                                              nil, COMPRESSION_ZLIB)
                }
            }
            if n > 0 && (n < capacity || n == expected) {
                return Data(dst[0..<n])
            }
            capacity *= 4
        }
        throw XLSXError.corrupt("açılamadı")
    }

    private func u16(_ i: Int) -> UInt16 {
        UInt16(bytes[i]) | UInt16(bytes[i + 1]) << 8
    }

    private func u32(_ i: Int) -> UInt32 {
        UInt32(bytes[i]) | UInt32(bytes[i + 1]) << 8 | UInt32(bytes[i + 2]) << 16 | UInt32(bytes[i + 3]) << 24
    }
}

// MARK: - XLSX okuyucu

enum XLSXReader {
    /// İlk sayfanın satırlarını döndürür (her satır sütun dizisi; boş hücreler "").
    static func readFirstSheet(data: Data) throws -> [[String]] {
        let zip = try ZipArchive(data: data)

        var sharedStrings: [String] = []
        if zip.contains("xl/sharedStrings.xml") {
            sharedStrings = SharedStringsParser.parse(try zip.extract("xl/sharedStrings.xml"))
        }

        let sheetPath = try firstSheetPath(zip)
        return SheetParser.parse(try zip.extract(sheetPath), sharedStrings: sharedStrings)
    }

    /// Ad Soyad / Unvan listesini okur. Başlık satırını ve boş satırları atlar.
    static func readPeople(from url: URL) throws -> [Person] {
        let rows = try readFirstSheet(data: try Data(contentsOf: url))
        var people: [Person] = []
        for (index, row) in rows.enumerated() {
            let name = TurkishText.clean(row.count > 0 ? row[0] : "")
            let title = TurkishText.clean(row.count > 1 ? row[1] : "")
            if name.isEmpty && title.isEmpty { continue }
            if people.isEmpty && isHeader(name: name, title: title) && index == firstNonEmptyIndex(rows) {
                continue
            }
            people.append(Person(name: name, title: title))
        }
        return people
    }

    private static func firstNonEmptyIndex(_ rows: [[String]]) -> Int {
        rows.firstIndex { row in row.prefix(2).contains { !TurkishText.clean($0).isEmpty } } ?? 0
    }

    static func isHeader(name: String, title: String) -> Bool {
        let n = TurkishText.searchKey(name).replacingOccurrences(of: "-", with: " ")
        let t = TurkishText.searchKey(title)
        let nameHeaders: Set<String> = [
            "ad soyad", "adsoyad", "ad soyadi", "adi soyadi", "adi soyad", "ad ve soyad", "ad ve soyadi",
            "isim", "isim soyisim", "isim soyad", "ad", "adi", "name", "full name", "katilimci", "katilimci adi",
        ]
        let titleHeaders: Set<String> = [
            "unvan", "unvani", "gorev", "gorevi", "pozisyon", "title", "kurum", "unvan / kurum",
        ]
        return nameHeaders.contains(n) || titleHeaders.contains(t)
    }

    private static func firstSheetPath(_ zip: ZipArchive) throws -> String {
        if zip.contains("xl/workbook.xml"), zip.contains("xl/_rels/workbook.xml.rels") {
            let wb = WorkbookParser()
            wb.parse(try zip.extract("xl/workbook.xml"))
            let rels = RelsParser()
            rels.parse(try zip.extract("xl/_rels/workbook.xml.rels"))
            if let rid = wb.firstSheetRelId, let target = rels.targets[rid] {
                let path = target.hasPrefix("/") ? String(target.dropFirst()) : "xl/" + target
                if zip.contains(path) { return path }
            }
        }
        if zip.contains("xl/worksheets/sheet1.xml") { return "xl/worksheets/sheet1.xml" }
        if let any = zip.entries.keys.filter({ $0.hasPrefix("xl/worksheets/") && $0.hasSuffix(".xml") }).sorted().first {
            return any
        }
        throw XLSXError.noSheet
    }

    /// OOXML kaçışları: "_x000D_" gibi.
    static func unescapeOOXML(_ s: String) -> String {
        guard s.contains("_x") else { return s }
        var result = ""
        var rest = Substring(s)
        while let r = rest.range(of: "_x") {
            result += rest[..<r.lowerBound]
            let after = rest[r.upperBound...]
            if after.count >= 5, after[after.index(after.startIndex, offsetBy: 4)] == "_",
               let code = UInt32(after.prefix(4), radix: 16), let scalar = Unicode.Scalar(code) {
                result.unicodeScalars.append(scalar)
                rest = after.dropFirst(5)
            } else {
                result += "_x"
                rest = after
            }
        }
        return result + rest
    }

    static func localName(_ qName: String) -> String {
        if let i = qName.lastIndex(of: ":") { return String(qName[qName.index(after: i)...]) }
        return qName
    }

    /// "AB12" → 27 (0 tabanlı sütun)
    static func columnIndex(fromRef ref: String) -> Int? {
        var col = 0
        var found = false
        for ch in ref.uppercased() {
            guard let a = ch.asciiValue, a >= 65, a <= 90 else { break }
            col = col * 26 + Int(a - 64)
            found = true
        }
        return found ? col - 1 : nil
    }
}

// MARK: - XML ayrıştırıcıları

private final class WorkbookParser: NSObject, XMLParserDelegate {
    var firstSheetRelId: String?

    func parse(_ data: Data) {
        let p = XMLParser(data: data)
        p.delegate = self
        p.parse()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String] = [:]) {
        guard firstSheetRelId == nil, XLSXReader.localName(elementName) == "sheet" else { return }
        firstSheetRelId = attributes.first { $0.key == "id" || $0.key.hasSuffix(":id") }?.value
    }
}

private final class RelsParser: NSObject, XMLParserDelegate {
    var targets: [String: String] = [:]

    func parse(_ data: Data) {
        let p = XMLParser(data: data)
        p.delegate = self
        p.parse()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String] = [:]) {
        guard XLSXReader.localName(elementName) == "Relationship",
              let id = attributes["Id"], let target = attributes["Target"] else { return }
        targets[id] = target
    }
}

private final class SharedStringsParser: NSObject, XMLParserDelegate {
    private var strings: [String] = []
    private var current = ""
    private var inSI = false
    private var inT = false
    private var phoneticDepth = 0

    static func parse(_ data: Data) -> [String] {
        let d = SharedStringsParser()
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        return d.strings
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String] = [:]) {
        switch XLSXReader.localName(elementName) {
        case "si": inSI = true; current = ""
        case "rPh": phoneticDepth += 1
        case "t": inT = inSI && phoneticDepth == 0
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        switch XLSXReader.localName(elementName) {
        case "si":
            strings.append(XLSXReader.unescapeOOXML(current))
            inSI = false
        case "rPh": phoneticDepth -= 1
        case "t": inT = false
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inT { current += string }
    }
}

private final class SheetParser: NSObject, XMLParserDelegate {
    private let shared: [String]
    private var rows: [[String]] = []
    private var row: [Int: String] = [:]
    private var rowNumber = 0
    private var nextColumn = 0

    private var cellColumn = 0
    private var cellType = ""
    private var value = ""
    private var capture = false
    private var inInline = false

    init(shared: [String]) { self.shared = shared }

    static func parse(_ data: Data, sharedStrings: [String]) -> [[String]] {
        let d = SheetParser(shared: sharedStrings)
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        return d.rows
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String] = [:]) {
        switch XLSXReader.localName(elementName) {
        case "row":
            row = [:]
            nextColumn = 0
            if let r = attributes["r"], let n = Int(r) {
                // Atlanan satırları boş satır olarak ekle (sıra korunur).
                while rowNumber + 1 < n { rows.append([]); rowNumber += 1 }
                rowNumber = n
            } else {
                rowNumber += 1
            }
        case "c":
            cellColumn = attributes["r"].flatMap(XLSXReader.columnIndex(fromRef:)) ?? nextColumn
            nextColumn = cellColumn + 1
            cellType = attributes["t"] ?? ""
            value = ""
        case "v":
            capture = true
        case "is":
            inInline = true
        case "t":
            if inInline { capture = true }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        switch XLSXReader.localName(elementName) {
        case "v", "t":
            capture = false
        case "is":
            inInline = false
        case "c":
            var text = value
            if cellType == "s", let idx = Int(value.trimmingCharacters(in: .whitespaces)), idx < shared.count {
                text = shared[idx]
            } else {
                text = XLSXReader.unescapeOOXML(value)
            }
            if cellColumn < 2 { row[cellColumn] = text }
        case "row":
            let maxCol = (row.keys.max() ?? -1)
            rows.append(maxCol < 0 ? [] : (0...maxCol).map { row[$0] ?? "" })
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if capture { value += string }
    }
}
