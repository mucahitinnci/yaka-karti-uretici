import Foundation
import CoreGraphics
import CoreText

// MARK: - Renk

enum HexColor {
    /// "#RGB", "#RRGGBB" ya da başında # olmadan. Geçersizse nil.
    static func parse(_ s: String) -> (r: Double, g: Double, b: Double)? {
        var hex = s.trimmingCharacters(in: .whitespaces).uppercased()
        if hex.hasPrefix("#") { hex.removeFirst() }
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        guard hex.count == 6, let v = UInt32(hex, radix: 16) else { return nil }
        return (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
    }

    static func normalized(_ s: String) -> String? {
        guard let c = parse(s) else { return nil }
        return format(r: c.r, g: c.g, b: c.b)
    }

    static func format(r: Double, g: Double, b: Double) -> String {
        func c(_ v: Double) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", c(r), c(g), c(b))
    }

    static func cgColor(_ s: String) -> CGColor {
        let c = parse(s) ?? (0, 0, 0)
        return CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                       components: [CGFloat(c.r), CGFloat(c.g), CGFloat(c.b), 1])!
    }
}

// MARK: - Metin yerleşimi

/// Metin çizimi için hazır stil.
struct TextStyle {
    var fontName: String
    var size: CGFloat
    var color: CGColor
    /// em'in binde biri
    var tracking: CGFloat
    var wrap: Bool

    init(_ s: FieldStyle, cmyk: Bool = false) {
        fontName = s.fontName
        size = CGFloat(s.fontSize)
        color = cmyk ? PrintColor.cgColor(s.colorHex) : HexColor.cgColor(s.colorHex)
        tracking = CGFloat(s.tracking)
        wrap = s.wrap
    }
}

/// Konumlandırılmış tek bir satır (taban çizgisi başlangıcı, kart koordinatlarında).
struct PlacedLine {
    let line: CTLine
    let origin: CGPoint
    /// Mürekkebin kapladığı gerçek alan (doğrulama için).
    let inkRect: CGRect
}

enum TextFitter {
    /// En küçük punto; altına inilmez.
    static let minimumSize: CGFloat = 0.5

    private struct LineBox {
        let line: CTLine
        let minX: CGFloat
        let maxX: CGFloat
        /// taban çizgisinin üstü
        let top: CGFloat
        /// taban çizgisinin altı (pozitif)
        let bottom: CGFloat
        var width: CGFloat { maxX - minX }
        var height: CGFloat { top + bottom }
    }

    private struct Block {
        var lines: [String]
        var style: TextStyle
        var size: CGFloat
    }

    static func makeLine(_ text: String, style: TextStyle, size: CGFloat) -> CTLine {
        let font = CTFontCreateWithName(style.fontName as CFString, size, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): style.color,
            NSAttributedString.Key(kCTKernAttributeName as String): style.tracking / 1000 * size,
            NSAttributedString.Key(kCTLigatureAttributeName as String): style.tracking == 0 ? 1 : 0,
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    }

    private static func box(_ text: String, style: TextStyle, size: CGFloat) -> LineBox {
        let line = makeLine(text, style: style, size: size)
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let hasInk = !ink.isNull && !ink.isEmpty
        let minX = hasInk ? ink.minX : 0
        let maxX = hasInk ? ink.maxX : max(0, width)
        // Bazı fontların satır boşluğu çok geniştir; harf yüksekliğine göre sınırlanır. Gerçek mürekkep
        // her zaman kutunun içinde kaldığı için satırlar birbirine değmez.
        let cap = CTFontGetCapHeight(CTFontCreateWithName(style.fontName as CFString, size, nil))
        let top = max(min(ascent, cap * 1.35), hasInk ? ink.maxY : 0)
        let bottom = max(min(descent, size * 0.2), hasInk ? -ink.minY : 0)
        return LineBox(line: line, minX: minX, maxX: maxX, top: top, bottom: bottom)
    }

    private static func boxes(_ b: Block) -> [LineBox] {
        b.lines.map { box($0, style: b.style, size: b.size) }
    }

    private static func width(_ b: Block) -> CGFloat {
        boxes(b).map(\.width).max() ?? 0
    }

    /// Alttaki alanla arasındaki boşluk; küçük tutulur ama hiçbir zaman sıfır olmaz.
    private static func gap(before block: Block) -> CGFloat { block.size * 0.12 }

    /// İki satıra bölünen metnin satırları arasındaki boşluk; harfler birbirine değmesin.
    private static func lineGap(_ block: Block) -> CGFloat { block.size * 0.05 }

    private static func totalHeight(_ blocks: [Block]) -> CGFloat {
        blocks.enumerated().reduce(0) { sum, b in
            sum + boxes(b.element).reduce(0) { $0 + $1.height } + lineGap(b.element) * CGFloat(b.element.lines.count - 1) + (b.offset > 0 ? gap(before: b.element) : 0)
        }
    }

    /// Metni iki satıra en dengeli biçimde böler.
    private static func bestSplit(_ text: String, style: TextStyle, size: CGFloat) -> [String]? {
        let words = text.split(separator: " ").map(String.init)
        guard words.count >= 2 else { return nil }
        var best: [String]?
        var bestWidth = CGFloat.greatestFiniteMagnitude
        for i in 1..<words.count {
            let a = words[0..<i].joined(separator: " ")
            let b = words[i...].joined(separator: " ")
            let w = max(box(a, style: style, size: size).width, box(b, style: style, size: size).width)
            if w < bestWidth { bestWidth = w; best = [a, b] }
        }
        return best
    }

    /// Alanları (isim, unvan, kurum) yukarıdan aşağıya, taşmadan ve üst üste binmeden yerleştirir.
    static func layout(_ fields: [(text: String, style: TextStyle)],
                       in area: CGRect, hAlign: HAlign = .center, vAlign: VAlign = .middle) -> [PlacedLine] {
        let W = area.width, H = area.height
        guard W > 0, H > 0 else { return [] }

        var blocks: [Block] = []
        for (text, style) in fields where !text.isEmpty {
            var block = Block(lines: [text], style: style, size: max(style.size, minimumSize))
            // 1) Genişliğe sığmıyorsa ve izinliyse önce iki satıra böl.
            if style.wrap, width(block) > W,
               let split = bestSplit(text, style: style, size: block.size) {
                block.lines = split
            }
            // 2) Hâlâ sığmıyorsa küçült.
            let w = width(block)
            if w > W { block.size = max(minimumSize, block.size * W / w) }
            while width(block) > W && block.size > minimumSize {
                block.size = max(minimumSize, block.size * 0.98)
            }
            // Üstteki alan küçüldüyse alttaki de aynı oranda küçülür; aralarındaki fark korunur.
            if let above = blocks.last, style.size < above.style.size {
                block.size = max(minimumSize, min(block.size, above.size * style.size / above.style.size))
                if block.lines.count == 2 {
                    let single = Block(lines: [text], style: style, size: block.size)
                    if width(single) <= W { block = single }
                }
            }
            blocks.append(block)
        }
        guard !blocks.isEmpty else { return [] }

        // 3) Yükseklik: hepsi birlikte sığmıyorsa oranlı küçült.
        let h = totalHeight(blocks)
        if h > H {
            let k = H / h
            for i in blocks.indices { blocks[i].size = max(minimumSize, blocks[i].size * k) }
        }
        while totalHeight(blocks) > H && blocks.contains(where: { $0.size > minimumSize }) {
            for i in blocks.indices { blocks[i].size = max(minimumSize, blocks[i].size * 0.98) }
        }

        // 4) Hizala ve yerleştir.
        let total = totalHeight(blocks)
        var cursorTop: CGFloat
        switch vAlign {
        case .top: cursorTop = area.maxY
        case .middle: cursorTop = area.midY + total / 2
        case .bottom: cursorTop = area.minY + total
        }
        var placed: [PlacedLine] = []
        for (bi, block) in blocks.enumerated() {
            if bi > 0 { cursorTop -= gap(before: block) }
            for (li, lb) in boxes(block).enumerated() {
                if li > 0 { cursorTop -= lineGap(block) }
                let baseline = cursorTop - lb.top
                let x: CGFloat
                switch hAlign {
                case .left: x = area.minX - lb.minX
                case .center: x = area.midX - (lb.minX + lb.maxX) / 2
                case .right: x = area.maxX - lb.maxX
                }
                let ink = CTLineGetBoundsWithOptions(lb.line, .useGlyphPathBounds)
                    .offsetBy(dx: x, dy: baseline)
                placed.append(PlacedLine(line: lb.line, origin: CGPoint(x: x, y: baseline), inkRect: ink))
                cursorTop -= lb.height
            }
        }
        return placed
    }

    static func draw(_ lines: [PlacedLine], in ctx: CGContext) {
        ctx.saveGState()
        ctx.textMatrix = .identity
        for l in lines {
            ctx.textPosition = l.origin
            CTLineDraw(l.line, ctx)
        }
        ctx.restoreGState()
    }
}

// MARK: - Kart ve PDF

/// Bir kartı çizmek için gereken her şey (kart koordinatları nokta cinsinden, sol alt başlangıçlı).
struct CardSpec {
    let size: CGSize
    let textArea: CGRect
    let styles: [CardField: TextStyle]
    let hAlign: HAlign
    let vAlign: VAlign

    init(settings: TemplateSettings, kind: OutputKind = .digital) {
        size = CGSize(width: Units.mmToPt(settings.widthMM), height: Units.mmToPt(settings.heightMM))
        let a = settings.textArea
        textArea = CGRect(x: CGFloat(a.x) * size.width,
                          y: (1 - CGFloat(a.y) - CGFloat(a.h)) * size.height,
                          width: CGFloat(a.w) * size.width,
                          height: CGFloat(a.h) * size.height)
        styles = Dictionary(uniqueKeysWithValues: CardField.allCases.map {
            ($0, TextStyle(settings.style(for: $0), cmyk: kind == .print))
        })
        hAlign = settings.hAlign
        vAlign = settings.vAlign
    }

    func layout(_ text: CardText) -> [PlacedLine] {
        TextFitter.layout(CardField.allCases.map { (text[$0], styles[$0]!) }, in: textArea,
                         hAlign: hAlign, vAlign: vAlign)
    }
}

enum PDFExportError: LocalizedError {
    case cannotCreate
    var errorDescription: String? { "Dosya oluşturulamadı. Başka bir konuma kaydetmeyi deneyin." }
}

enum CardRenderer {
    /// Tüm kartları tek PDF'e yazar; her sayfa bir kart, sayfa boyutu kart ölçüsü.
    /// Aynı arka plan nesnesi her sayfada çizildiği için PDF'e bir kez gömülür.
    /// Baskıda tasarım ve metin CMYK'dır; dijitalde tasarımın küçük kopyası kullanılır. Metin hep vektördür.
    static func exportPDF(to url: URL, settings: TemplateSettings, design original: DesignSource?, kind: OutputKind,
                          cards: [CardText],
                          progress: (Int) -> Void) throws {
        let spec = CardSpec(settings: settings, kind: kind)
        let design = kind == .print ? original?.printCopy() : original?.digitalCopy()
        var mediaBox = CGRect(origin: .zero, size: spec.size)
        var info: [CFString: Any] = [
            kCGPDFContextCreator: "Yaka Kartı Üretici",
            kCGPDFContextTitle: url.deletingPathExtension().lastPathComponent,
        ]
        var pageInfo: [CFString: Any] = [:]
        if kind == .print {
            info[kCGPDFContextOutputIntent] = PrintColor.outputIntent
            let box = Data(bytes: &mediaBox, count: MemoryLayout<CGRect>.size) as CFData
            pageInfo = [kCGPDFContextTrimBox: box, kCGPDFContextBleedBox: box]
        }
        guard let ctx = CGContext(url as CFURL, mediaBox: &mediaBox, info as CFDictionary) else {
            throw PDFExportError.cannotCreate
        }
        // Arka plan bir kez CGLayer'a çizilir; PDF'e tek bir form nesnesi olarak gömülür
        // ve her sayfada aynı nesneye başvurulur.
        var background: CGLayer?
        for (i, card) in cards.enumerated() {
            autoreleasepool {
                ctx.beginPDFPage(pageInfo as CFDictionary)
                if let design {
                    if background == nil, let layer = CGLayer(ctx, size: mediaBox.size, auxiliaryInfo: nil),
                       let lctx = layer.context {
                        design.draw(in: lctx, rect: CGRect(origin: .zero, size: mediaBox.size))
                        background = layer
                    }
                    if let background {
                        ctx.draw(background, in: mediaBox)
                    } else {
                        design.draw(in: ctx, rect: mediaBox)
                    }
                }
                TextFitter.draw(spec.layout(card), in: ctx)
                ctx.endPDFPage()
            }
            progress(i + 1)
        }
        ctx.closePDF()
    }

    // MARK: JPG

    /// Her kartı klasöre ayrı bir JPG olarak yazar. İlerleme herhangi bir iş parçacığından bildirilir.
    static func exportJPGs(to folder: URL, settings: TemplateSettings, design: DesignSource?,
                           cards: [CardText], progress: @escaping (Int) -> Void) throws {
        let painter = try JPGPainter(settings: settings, design: design)
        let names = fileNames(for: cards.map(\.name))
        let lock = NSLock()
        var done = 0
        var failure: Error?
        DispatchQueue.concurrentPerform(iterations: cards.count) { i in
            lock.lock(); let stop = failure != nil; lock.unlock()
            if stop { return }
            autoreleasepool {
                do {
                    try painter.jpeg(cards[i])
                        .write(to: folder.appendingPathComponent(names[i] + ".jpg"), options: .withoutOverwriting)
                    lock.lock(); done += 1; let n = done; lock.unlock()
                    progress(n)
                } catch {
                    lock.lock(); failure = failure ?? error; lock.unlock()
                }
            }
        }
        if let failure { throw failure }
    }

    static func exportJPG(to url: URL, settings: TemplateSettings, design: DesignSource?,
                          card: CardText) throws {
        try JPGPainter(settings: settings, design: design).jpeg(card)
            .write(to: url, options: .atomic)
    }

    /// Kişi adından dosya adı; aynı isimler "Ad 2", "Ad 3" olur (macOS büyük/küçük harf ayırmaz).
    static func fileNames(for names: [String]) -> [String] {
        var used = Set<String>()
        return names.enumerated().map { i, name in
            var base = name.components(separatedBy: CharacterSet(charactersIn: "/\\:*?\"<>|").union(.controlCharacters).union(.newlines))
                .joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: ". "))
            base = String(base.prefix(80))
            if base.isEmpty { base = "Kart \(i + 1)" }
            var candidate = base, n = 2
            while !used.insert(candidate.folding(options: .caseInsensitive, locale: nil)).inserted {
                candidate = "\(base) \(n)"; n += 1
            }
            return candidate
        }
    }
}

/// Kartları sRGB JPG'ye çizer; arka plan bir kez hazırlanır.
private final class JPGPainter: @unchecked Sendable {
    private let spec: CardSpec
    private let width: Int, height: Int
    private let scale: CGFloat
    private let background: CGImage
    private static let srgb = CGColorSpace(name: CGColorSpace.sRGB)!

    init(settings: TemplateSettings, design: DesignSource?) throws {
        spec = CardSpec(settings: settings, kind: .jpg)
        let longest = max(spec.size.width, spec.size.height)
        guard longest > 0 else { throw PDFExportError.cannotCreate }
        // Uzun kenar tasarımın pikseli kadar, ama 2000–3000 arasında: yazı net, dosya makul.
        let native = design.map { $0.kind == .image ? max($0.pixelSize.width, $0.pixelSize.height) : 0 } ?? 0
        scale = min(max(native, 2000), 3000) / longest
        width = max(1, Int((spec.size.width * scale).rounded()))
        height = max(1, Int((spec.size.height * scale).rounded()))
        guard let ctx = JPGPainter.context(width, height) else { throw PDFExportError.cannotCreate }
        let full = CGRect(x: 0, y: 0, width: width, height: height)
        ctx.setFillColor(CGColor(colorSpace: JPGPainter.srgb, components: [1, 1, 1, 1])!)
        ctx.fill(full)
        design?.draw(in: ctx, rect: full)
        guard let image = ctx.makeImage() else { throw PDFExportError.cannotCreate }
        background = image
    }

    private static func context(_ w: Int, _ h: Int) -> CGContext? {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: srgb,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    }

    func jpeg(_ text: CardText) throws -> Data {
        guard let ctx = JPGPainter.context(width, height) else { throw PDFExportError.cannotCreate }
        ctx.draw(background, in: CGRect(x: 0, y: 0, width: width, height: height))
        ctx.setShouldSmoothFonts(false)
        ctx.scaleBy(x: scale, y: scale)
        TextFitter.draw(spec.layout(text), in: ctx)
        guard let image = ctx.makeImage(),
              let data = DesignSource.jpeg(image, quality: 0.85, dpi: Double(scale) * 72) else { throw PDFExportError.cannotCreate }
        return data
    }
}
