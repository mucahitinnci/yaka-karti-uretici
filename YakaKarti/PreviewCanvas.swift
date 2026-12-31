import AppKit
import SwiftUI

/// Kart önizlemesi: tasarım + metinler + taşınabilir/boyutlandırılabilir "Metin alanı".
final class CardCanvasNSView: NSView {
    var design: DesignSource? { didSet { needsDisplay = true } }
    var settings: TemplateSettings? { didSet { if settings != oldValue { needsDisplay = true } } }
    var name = "" { didSet { if name != oldValue { needsDisplay = true } } }
    var title = "" { didSet { if title != oldValue { needsDisplay = true } } }
    var isPickingColor = false {
        didSet { if isPickingColor != oldValue { window?.invalidateCursorRects(for: self); needsDisplay = true } }
    }

    var onAreaChange: ((NormRect) -> Void)?
    var onPickColor: ((CGPoint) -> Void)?

    private enum Drag {
        case move(start: CGPoint, original: NormRect)
        case resize(corner: Int, original: NormRect)
    }
    private var drag: Drag?
    private let handleSize: CGFloat = 9

    override var isFlipped: Bool { false }
    override var acceptsFirstResponder: Bool { true }

    // MARK: Geometri

    private var cardRect: CGRect {
        guard let s = settings, s.widthMM > 0, s.heightMM > 0 else { return .zero }
        // Üstte arama çubuğu için yer bırakılır.
        // Üstte arama çubuğu, altta metin düzenleyici için yer bırakılır.
        let avail = CGRect(x: bounds.minX + 32, y: bounds.minY + 112,
                           width: bounds.width - 64, height: bounds.height - 112 - 76)
        guard avail.width > 0, avail.height > 0 else { return .zero }
        let aspect = s.widthMM / s.heightMM
        var w = avail.width
        var h = w / aspect
        if h > avail.height { h = avail.height; w = h * aspect }
        return CGRect(x: bounds.midX - w / 2, y: bounds.midY - h / 2, width: w, height: h).integral
    }

    private func areaRect(_ n: NormRect) -> CGRect {
        let c = cardRect
        return CGRect(x: c.minX + CGFloat(n.x) * c.width,
                      y: c.maxY - CGFloat(n.y + n.h) * c.height,
                      width: CGFloat(n.w) * c.width,
                      height: CGFloat(n.h) * c.height)
    }

    /// Köşeler: 0 sol üst, 1 sağ üst, 2 sağ alt, 3 sol alt
    private func corners(_ r: CGRect) -> [CGPoint] {
        [CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.maxX, y: r.maxY),
         CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.minX, y: r.minY)]
    }

    // MARK: Çizim

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        NSColor.underPageBackgroundColor.setFill()
        bounds.fill()

        guard design != nil, let settings else { return }
        let card = cardRect
        guard card.width > 0 else { return }

        // Gölge + zemin
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 10, color: NSColor.black.withAlphaComponent(0.3).cgColor)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(card)
        ctx.restoreGState()

        // Tasarım ve metinler (PDF ile aynı yerleşim motoru)
        CardDrawing.drawCard(in: ctx, rect: card, design: design, settings: settings, name: name, title: title)

        // Metin alanı
        let area = areaRect(settings.textArea)
        ctx.saveGState()
        ctx.setStrokeColor(NSColor.controlAccentColor.cgColor)
        ctx.setLineWidth(1.5)
        ctx.setLineDash(phase: 0, lengths: [6, 4])
        ctx.stroke(area)
        ctx.restoreGState()

        for p in corners(area) {
            let r = CGRect(x: p.x - handleSize / 2, y: p.y - handleSize / 2, width: handleSize, height: handleSize)
            ctx.setFillColor(NSColor.white.cgColor)
            ctx.fill(r)
            ctx.setStrokeColor(NSColor.controlAccentColor.cgColor)
            ctx.setLineWidth(1.5)
            ctx.stroke(r)
        }

        let label = NSAttributedString(string: " Metin alanı ", attributes: [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.white,
            .backgroundColor: NSColor.controlAccentColor,
        ])
        let ls = label.size()
        var labelOrigin = CGPoint(x: area.minX, y: area.maxY + 3)
        if labelOrigin.y + ls.height > card.maxY + 28 { labelOrigin.y = area.maxY - ls.height - 3 }
        label.draw(at: labelOrigin)

        if isPickingColor {
            let hint = NSAttributedString(string: "  Rengini almak istediğiniz noktaya tıklayın (Esc: vazgeç)  ", attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor.white,
                .backgroundColor: NSColor.black.withAlphaComponent(0.75),
            ])
            let hs = hint.size()
            hint.draw(at: CGPoint(x: bounds.midX - hs.width / 2, y: bounds.maxY - hs.height - 8))
        }
    }

    // MARK: İmleç

    override func resetCursorRects() {
        let card = cardRect
        guard design != nil, let settings, card.width > 0 else { return }
        if isPickingColor {
            addCursorRect(card, cursor: .crosshair)
            return
        }
        let area = areaRect(settings.textArea)
        addCursorRect(area, cursor: .openHand)
        for p in corners(area) {
            addCursorRect(CGRect(x: p.x - handleSize, y: p.y - handleSize, width: handleSize * 2, height: handleSize * 2),
                          cursor: .crosshair)
        }
    }

    // MARK: Fare

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let card = cardRect
        guard design != nil, let settings, card.width > 0 else { return }

        if isPickingColor {
            guard card.contains(p) else { return }
            onPickColor?(CGPoint(x: (p.x - card.minX) / card.width, y: (card.maxY - p.y) / card.height))
            return
        }

        let area = areaRect(settings.textArea)
        for (i, c) in corners(area).enumerated() where abs(c.x - p.x) <= handleSize && abs(c.y - p.y) <= handleSize {
            drag = .resize(corner: i, original: settings.textArea)
            return
        }
        if area.contains(p) {
            drag = .move(start: p, original: settings.textArea)
            NSCursor.closedHand.set()
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let drag, let settings else { return }
        let card = cardRect
        guard card.width > 0 else { return }
        let p = convert(event.locationInWindow, from: nil)
        // Fare konumu kart oranı olarak (sol üst başlangıçlı)
        let nx = Double((p.x - card.minX) / card.width)
        let ny = Double((card.maxY - p.y) / card.height)
        let minW = 0.04, minH = 0.02
        var r = settings.textArea

        switch drag {
        case let .move(start, original):
            let dx = Double((p.x - start.x) / card.width)
            let dy = Double((start.y - p.y) / card.height)
            r.x = min(max(original.x + dx, 0), 1 - original.w)
            r.y = min(max(original.y + dy, 0), 1 - original.h)
        case let .resize(corner, o):
            var left = o.x, top = o.y, right = o.x + o.w, bottom = o.y + o.h
            let cx = min(max(nx, 0), 1), cy = min(max(ny, 0), 1)
            switch corner {
            case 0: left = min(cx, right - minW); top = min(cy, bottom - minH)
            case 1: right = max(cx, left + minW); top = min(cy, bottom - minH)
            case 2: right = max(cx, left + minW); bottom = max(cy, top + minH)
            default: left = min(cx, right - minW); bottom = max(cy, top + minH)
            }
            r = NormRect(x: left, y: top, w: right - left, h: bottom - top)
        }
        onAreaChange?(r)
    }

    override func mouseUp(with event: NSEvent) {
        drag = nil
        window?.invalidateCursorRects(for: self)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53, isPickingColor { // Esc
            onPickColor?(CGPoint(x: -1, y: -1))
        } else {
            super.keyDown(with: event)
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        window?.invalidateCursorRects(for: self)
    }
}

struct CardCanvas: NSViewRepresentable {
    @ObservedObject var state: AppState

    func makeNSView(context: Context) -> CardCanvasNSView {
        let v = CardCanvasNSView()
        v.onAreaChange = { r in state.settings.textArea = r }
        v.onPickColor = { p in
            if p.x < 0 { state.isPickingColor = false } else { state.pickColor(atNormalized: p) }
        }
        return v
    }

    func updateNSView(_ v: CardCanvasNSView, context: Context) {
        if v.design !== state.design { v.design = state.design }
        v.settings = state.settings
        v.name = state.currentText(.name)
        v.title = state.currentText(.title)
        v.isPickingColor = state.isPickingColor
        v.window?.invalidateCursorRects(for: v)
        if state.isPickingColor { v.window?.makeFirstResponder(v) }
    }
}
