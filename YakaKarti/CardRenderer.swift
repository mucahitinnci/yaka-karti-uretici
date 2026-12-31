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

    init(_ s: FieldStyle) {
        fontName = s.fontName
        size = CGFloat(s.fontSize)
        color = HexColor.cgColor(s.colorHex)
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
        let top = max(ascent, hasInk ? ink.maxY : 0)
        let bottom = max(descent, hasInk ? -ink.minY : 0)
        return LineBox(line: line, minX: minX, maxX: maxX, top: top, bottom: bottom)
    }

    private static func boxes(_ b: Block) -> [LineBox] {
        b.lines.map { box($0, style: b.style, size: b.size) }
    }

    private static func width(_ b: Block) -> CGFloat {
        boxes(b).map(\.width).max() ?? 0
    }

    /// İsim ile unvan arasındaki boşluk.
    private static func gap(_ blocks: [Block]) -> CGFloat {
        blocks.count == 2 ? blocks[1].size * 0.35 : 0
    }

    private static func totalHeight(_ blocks: [Block]) -> CGFloat {
        blocks.reduce(0) { $0 + boxes($1).reduce(0) { $0 + $1.height } } + gap(blocks)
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

    /// İsim (üstte) ve unvanı (altta) alanın içine, ortalı ve taşmadan yerleştirir.
    static func layout(name: String, title: String, nameStyle: TextStyle, titleStyle: TextStyle,
                       in area: CGRect, hAlign: HAlign = .center, vAlign: VAlign = .middle) -> [PlacedLine] {
        let W = area.width, H = area.height
        guard W > 0, H > 0 else { return [] }

        var blocks: [Block] = []
        for (text, style) in [(name, nameStyle), (title, titleStyle)] where !text.isEmpty {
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
            blocks.append(block)
        }
        guard !blocks.isEmpty else { return [] }

        // 3) Yükseklik: ikisi birlikte sığmıyorsa oranlı küçült.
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
            if bi == 1 { cursorTop -= gap(blocks) }
            for lb in boxes(block) {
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
    let nameStyle: TextStyle
    let titleStyle: TextStyle
    let hAlign: HAlign
    let vAlign: VAlign

    init(settings: TemplateSettings) {
        size = CGSize(width: Units.mmToPt(settings.widthMM), height: Units.mmToPt(settings.heightMM))
        let a = settings.textArea
        textArea = CGRect(x: CGFloat(a.x) * size.width,
                          y: (1 - CGFloat(a.y) - CGFloat(a.h)) * size.height,
                          width: CGFloat(a.w) * size.width,
                          height: CGFloat(a.h) * size.height)
        nameStyle = TextStyle(settings.nameStyle)
        titleStyle = TextStyle(settings.titleStyle)
        hAlign = settings.hAlign
        vAlign = settings.vAlign
    }

    func layout(name: String, title: String) -> [PlacedLine] {
        TextFitter.layout(name: name, title: title, nameStyle: nameStyle, titleStyle: titleStyle, in: textArea,
                         hAlign: hAlign, vAlign: vAlign)
    }
}

enum PDFExportError: LocalizedError {
    case cannotCreate
    var errorDescription: String? { "PDF dosyası oluşturulamadı. Başka bir konuma kaydetmeyi deneyin." }
}

enum CardRenderer {
    /// Tüm kartları tek PDF'e yazar; her sayfa bir kart, sayfa boyutu kart ölçüsü.
    /// Aynı arka plan nesnesi her sayfada çizildiği için PDF'e bir kez gömülür.
    /// Dijitalde tasarımın küçük kopyası kullanılır; metin iki türde de vektördür.
    static func exportPDF(to url: URL, spec: CardSpec, design original: DesignSource?, purpose: PDFPurpose = .print,
                          cards: [(name: String, title: String)],
                          progress: (Int) -> Void) throws {
        let design = purpose == .digital ? original?.digitalCopy() : original
        var mediaBox = CGRect(origin: .zero, size: spec.size)
        let info: [CFString: Any] = [
            kCGPDFContextCreator: "Yaka Kartı Üretici",
            kCGPDFContextTitle: url.deletingPathExtension().lastPathComponent,
        ]
        guard let ctx = CGContext(url as CFURL, mediaBox: &mediaBox, info as CFDictionary) else {
            throw PDFExportError.cannotCreate
        }
        // Arka plan bir kez CGLayer'a çizilir; PDF'e tek bir form nesnesi olarak gömülür
        // ve her sayfada aynı nesneye başvurulur.
        var background: CGLayer?
        for (i, card) in cards.enumerated() {
            autoreleasepool {
                ctx.beginPDFPage(nil)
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
                TextFitter.draw(spec.layout(name: card.name, title: card.title), in: ctx)
                ctx.endPDFPage()
            }
            progress(i + 1)
        }
        ctx.closePDF()
    }
}
