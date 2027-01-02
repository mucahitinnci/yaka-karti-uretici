import AppKit
import SwiftUI

/// Yazı ayarlarındaki renk satırı: tıklayınca sade renk seçici açılır.
struct ColorRow: View {
    @EnvironmentObject var state: AppState
    @StateObject private var popover = ViewFlags()

    var body: some View {
        Button {
            popover.targeted = true
        } label: {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 5)
                    .fill(HexColor.color(state.selectedStyle.colorHex))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.3)))
                    .frame(width: 34, height: 18)
                Text(state.selectedStyle.colorHex).monospacedDigit()
            }
        }
        .popover(isPresented: $popover.targeted, arrowEdge: .trailing) {
            ColorChooser { popover.targeted = false }
                .environmentObject(state)
        }
    }
}

/// Renk çarkı, siyah/beyaz kısayolu, renk kodu ve damlalık. Yalnızca seçili alanın rengini değiştirir.
struct ColorChooser: View {
    @EnvironmentObject var state: AppState
    @StateObject private var code = ViewFlags()
    let close: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Text("\(state.selectedField.label) rengi").font(.headline)
            ColorWheel(hex: state.selectedStyle.colorHex) { setHex($0) }
                .frame(width: 200, height: 200)
            HStack(spacing: 10) {
                shortcut("Siyah", "#000000")
                shortcut("Beyaz", "#FFFFFF")
            }
            HStack(spacing: 8) {
                TextField("Renk kodu", text: $code.text, prompt: Text("#000000"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { code.text = state.selectedStyle.colorHex }
                Button {
                    close()
                    state.isPickingColor = true
                } label: {
                    Label("Damlalık", systemImage: "eyedropper")
                }
                .help("Tasarımdan seç: önizlemede tıklanan noktanın rengini alır")
                .disabled(state.design == nil)
            }
        }
        .padding(18)
        .frame(width: 250)
        .onAppear { code.text = state.selectedStyle.colorHex }
        .onChange(of: state.selectedStyle.colorHex) { if HexColor.normalized(code.text) != $0 { code.text = $0 } }
        .onChange(of: code.text) { typed in
            // Kod tamamlanınca (6 hane) hemen uygulanır.
            if typed.filter(\.isHexDigit).count == 6, let hex = HexColor.normalized(typed) { setHex(hex) }
        }
    }

    private func shortcut(_ title: String, _ hex: String) -> some View {
        let selected = state.selectedStyle.colorHex == hex
        return Button {
            setHex(hex)
        } label: {
            HStack(spacing: 8) {
                Circle().fill(HexColor.color(hex))
                    .overlay(Circle().strokeBorder(Color.gray.opacity(0.7)))
                    .frame(width: 20, height: 20)
                Text(title)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.12)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func setHex(_ hex: String) {
        guard state.selectedStyle.colorHex != hex else { return }
        state.selectedStyle.colorHex = hex
    }
}

/// Her zaman canlı renkleri gösteren çark: açı renk tonu, merkeze uzaklık doygunluk.
struct ColorWheel: View {
    let hex: String
    let pick: (String) -> Void

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height), radius = size / 2
            let mark = ColorWheel.position(of: hex)
            ZStack {
                Circle().fill(AngularGradient(colors: ColorWheel.hues, center: .center))
                Circle().fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center, startRadius: 0, endRadius: radius))
                Circle().fill(HexColor.color(hex))
                    .overlay(Circle().strokeBorder(Color.white, lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.5), radius: 2)
                    .frame(width: 20, height: 20)
                    .position(x: radius + mark.x * radius, y: radius + mark.y * radius)
            }
            .frame(width: size, height: size)
            .overlay(WheelInput { pick(ColorWheel.hex(at: $0)) })
        }
    }

    private static let hues: [Color] = [(1, 0, 0), (1, 1, 0), (0, 1, 0), (0, 1, 1), (0, 0, 1), (1, 0, 1), (1, 0, 0)]
        .map { Color(.sRGB, red: $0.0, green: $0.1, blue: $0.2, opacity: 1) }

    /// Merkezi (0,0), yarıçapı 1 olan çarkta noktanın rengi; dışarı taşan nokta kenara çekilir.
    static func hex(at p: CGPoint) -> String {
        let s = min(1, Double(hypot(p.x, p.y)))
        var h = Double(atan2(p.y, p.x)) / (2 * .pi)
        if h < 0 { h += 1 }
        func channel(_ n: Double) -> Double {
            let k = (n + h * 6).truncatingRemainder(dividingBy: 6)
            return 1 - s * max(0, min(k, 4 - k, 1))
        }
        return HexColor.format(r: channel(5), g: channel(3), b: channel(1))
    }

    static func position(of hex: String) -> CGPoint {
        let c = HexColor.parse(hex) ?? (0, 0, 0)
        let hi = max(c.r, c.g, c.b), d = hi - min(c.r, c.g, c.b)
        guard hi > 0, d > 0 else { return .zero }
        var h: Double
        if hi == c.r { h = (c.g - c.b) / d } else if hi == c.g { h = 2 + (c.b - c.r) / d } else { h = 4 + (c.r - c.g) / d }
        h *= .pi / 3
        return CGPoint(x: cos(h) * d / hi, y: sin(h) * d / hi)
    }
}

/// Çarkın fare girişi: tıklama ve sürükleme, merkezi (0,0) yarıçapı 1 olan noktaya çevrilir (y aşağı doğru).
private struct WheelInput: NSViewRepresentable {
    let onPick: (CGPoint) -> Void

    final class InputView: NSView {
        var onPick: ((CGPoint) -> Void)?
        override var isFlipped: Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { send(event) }
        override func mouseDragged(with event: NSEvent) { send(event) }

        private func send(_ event: NSEvent) {
            let radius = min(bounds.width, bounds.height) / 2
            guard radius > 0 else { return }
            let p = convert(event.locationInWindow, from: nil)
            onPick?(CGPoint(x: (p.x - bounds.midX) / radius, y: (p.y - bounds.midY) / radius))
        }
    }

    func makeNSView(context: Context) -> InputView { InputView() }
    func updateNSView(_ view: InputView, context: Context) { view.onPick = onPick }
}

extension HexColor {
    static func color(_ hex: String) -> Color {
        let c = parse(hex) ?? (0, 0, 0)
        return Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: 1)
    }
}
