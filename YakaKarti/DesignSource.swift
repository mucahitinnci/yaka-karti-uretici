import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

enum DesignError: LocalizedError {
    case unreadable

    var errorDescription: String? {
        "Tasarım dosyası açılamadı. PNG, JPG ya da PDF dosyası seçin."
    }
}

/// Yüklenen isimsiz tasarım (PNG, JPG ya da PDF'in ilk sayfası).
final class DesignSource: @unchecked Sendable {
    enum Kind { case image, pdf }

    let kind: Kind
    let data: Data
    let fileName: String
    /// Görselde piksel; PDF'te nokta (1/72 inç).
    let pixelSize: CGSize
    /// Görselin içindeki DPI bilgisi (varsa). PDF için 72.
    let nativeDPI: Double?

    private let image: CGImage?
    private let pdfDocument: CGPDFDocument?
    private let pdfPage: CGPDFPage?

    /// Önizleme ve damlalık için beyaz zemin üstüne çizilmiş raster kopya.
    private(set) lazy var previewImage: CGImage? = makePreviewImage(maxSide: 2400)

    init(data: Data, fileName: String) throws {
        self.data = data
        self.fileName = fileName

        if data.starts(with: Array("%PDF".utf8)) {
            guard let provider = CGDataProvider(data: data as CFData),
                  let doc = CGPDFDocument(provider),
                  let page = doc.page(at: 1) else { throw DesignError.unreadable }
            kind = .pdf
            pdfDocument = doc
            pdfPage = page
            image = nil
            let box = page.getBoxRect(.cropBox)
            let rotated = DesignSource.normalizedRotation(page) % 180 != 0
            pixelSize = rotated ? CGSize(width: box.height, height: box.width) : box.size
            nativeDPI = 72
            return
        }

        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(src) > 0 else { throw DesignError.unreadable }

        var img: CGImage?
        // JPEG verisini PDF'e yeniden sıkıştırmadan aktarabilmek için JPEG sağlayıcısıyla oluştur.
        if let type = CGImageSourceGetType(src) as String?, type == "public.jpeg",
           let provider = CGDataProvider(data: data as CFData) {
            img = CGImage(jpegDataProviderSource: provider, decode: nil, shouldInterpolate: true,
                          intent: .defaultIntent)
        }
        if img == nil {
            img = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        }
        guard let cg = img else { throw DesignError.unreadable }

        var dpi: Double?
        if let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
            let d = (props[kCGImagePropertyDPIWidth] as? NSNumber)?.doubleValue
            if let d, d > 1 { dpi = d }
        }

        kind = .image
        image = cg
        pdfDocument = nil
        pdfPage = nil
        pixelSize = CGSize(width: cg.width, height: cg.height)
        nativeDPI = dpi
    }

    /// Tasarımı verilen dikdörtgeni tam dolduracak biçimde çizer (vektör PDF vektör kalır).
    func draw(in ctx: CGContext, rect: CGRect) {
        switch kind {
        case .image:
            guard let image else { return }
            ctx.saveGState()
            ctx.interpolationQuality = .high
            ctx.draw(image, in: rect)
            ctx.restoreGState()
        case .pdf:
            guard let page = pdfPage else { return }
            let box = page.getBoxRect(.cropBox)
            let rot = DesignSource.normalizedRotation(page)
            let eff = rot % 180 == 0 ? box.size : CGSize(width: box.height, height: box.width)
            guard eff.width > 0, eff.height > 0 else { return }
            ctx.saveGState()
            ctx.clip(to: rect)
            ctx.translateBy(x: rect.minX, y: rect.minY)
            ctx.scaleBy(x: rect.width / eff.width, y: rect.height / eff.height)
            switch rot {
            case 90:
                ctx.translateBy(x: 0, y: eff.height)
                ctx.rotate(by: -.pi / 2)
            case 180:
                ctx.translateBy(x: eff.width, y: eff.height)
                ctx.rotate(by: .pi)
            case 270:
                ctx.translateBy(x: eff.width, y: 0)
                ctx.rotate(by: .pi / 2)
            default:
                break
            }
            ctx.translateBy(x: -box.minX, y: -box.minY)
            ctx.clip(to: box)
            ctx.drawPDFPage(page)
            ctx.restoreGState()
        }
    }

    /// Dijital PDF için ekrana uygun, küçük kopya: uzun kenar en çok 2000 piksel, sRGB, JPEG.
    /// Küçülmeyecekse tasarım olduğu gibi kullanılır. Vektör PDF tasarım yalnızca büyükse (1 MB+) resme çevrilir.
    func digitalCopy() -> DesignSource {
        let original = embeddedSize()
        if kind == .pdf && original < 1_000_000 { return self }
        guard let raster = makePreviewImage(maxSide: 2000),
              let small = DesignSource.jpeg(raster, quality: 0.7),
              let copy = try? DesignSource(data: small, fileName: fileName) else { return self }
        // CMYK görseller telefonda yanlış renkle açılabildiği için her durumda sRGB'ye çevrilir.
        let isRGB = image.map { $0.colorSpace?.model == .rgb || $0.colorSpace?.model == .monochrome } ?? true
        return copy.embeddedSize() < original || !isRGB ? copy : self
    }

    private init(image: CGImage, fileName: String) {
        kind = .image
        data = Data()
        self.fileName = fileName
        self.image = image
        pdfDocument = nil
        pdfPage = nil
        pixelSize = CGSize(width: image.width, height: image.height)
        nativeDPI = nil
    }

    /// Baskı PDF'i için tam çözünürlüklü CMYK kopya. Zaten CMYK olan görseller ve PDF tasarımlar
    /// (kendi renkleri ve vektörleriyle) olduğu gibi kalır.
    func printCopy() -> DesignSource {
        guard kind == .image, let image, image.colorSpace?.model != .cmyk else { return self }
        let full = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        // Saydam alanlar önce beyaz zemine oturtulur; CMYK'da saydamlık yoktur.
        var opaque = image
        if ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo) {
            guard let flat = makePreviewImage(maxSide: max(full.width, full.height)) else { return self }
            opaque = flat
        }
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: PrintColor.profile.space, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return self }
        ctx.setRenderingIntent(.perceptual)
        ctx.interpolationQuality = .none
        ctx.draw(opaque, in: full)
        guard let cmyk = ctx.makeImage() else { return self }
        // JPEG tasarım yüksek kaliteli JPEG, diğerleri kayıpsız gömülür.
        if data.starts(with: [0xFF, 0xD8]), let jpg = DesignSource.jpeg(cmyk, quality: 0.95),
           let copy = try? DesignSource(data: jpg, fileName: fileName), copy.image?.colorSpace?.model == .cmyk { return copy }
        return DesignSource(image: cmyk, fileName: fileName)
    }

    static func jpeg(_ image: CGImage, quality: Double, dpi: Double? = nil) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        var options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        if let dpi {
            options[kCGImagePropertyDPIWidth] = dpi
            options[kCGImagePropertyDPIHeight] = dpi
        }
        CGImageDestinationAddImage(dest, image, options as CFDictionary)
        return CGImageDestinationFinalize(dest) ? data as Data : nil
    }

    /// Tasarımın PDF içinde gerçekte kaplayacağı yer (bayt).
    private func embeddedSize() -> Int {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: pixelSize)
        guard let consumer = CGDataConsumer(data: data),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else { return self.data.count }
        ctx.beginPDFPage(nil)
        draw(in: ctx, rect: box)
        ctx.endPDFPage()
        ctx.closePDF()
        return data.length
    }

    private static func normalizedRotation(_ page: CGPDFPage) -> Int {
        ((Int(page.rotationAngle) % 360) + 360) % 360
    }

    private func makePreviewImage(maxSide: CGFloat) -> CGImage? {
        let longest = max(pixelSize.width, pixelSize.height)
        guard longest > 0 else { return nil }
        let scale: CGFloat = kind == .pdf ? maxSide / longest : min(1, maxSide / longest)
        let w = max(1, Int((pixelSize.width * scale).rounded()))
        let h = max(1, Int((pixelSize.height * scale).rounded()))
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        draw(in: ctx, rect: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage()
    }

    /// Önizleme görselinde (0…1, sol üst başlangıçlı) noktadaki rengi "#RRGGBB" olarak verir.
    func colorHex(atNormalized p: CGPoint) -> String? {
        guard let img = previewImage else { return nil }
        let px = min(max(Int(p.x * CGFloat(img.width)), 0), img.width - 1)
        let pyTop = min(max(Int(p.y * CGFloat(img.height)), 0), img.height - 1)
        var pixel = [UInt8](repeating: 0, count: 4)
        let ok: Bool = pixel.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                      bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            // İstenen pikseli (0,0)'a getirecek biçimde çiz.
            let yFromBottom = img.height - 1 - pyTop
            ctx.interpolationQuality = .none
            ctx.draw(img, in: CGRect(x: -px, y: -yFromBottom, width: img.width, height: img.height))
            return true
        }
        guard ok else { return nil }
        return String(format: "#%02X%02X%02X", pixel[0], pixel[1], pixel[2])
    }
}
