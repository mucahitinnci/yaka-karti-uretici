import SwiftUI
import AppKit

// MARK: - Küçük kart görseli

/// Bir kartın küçük önizlemesi (PDF ile aynı yerleşim motoruyla çizilir).
final class CardThumbnailNSView: NSView {
    var design: DesignSource? { didSet { if design !== oldValue { needsDisplay = true } } }
    var settings: TemplateSettings? { didSet { if settings != oldValue { needsDisplay = true } } }
    var text = CardText(name: "", title: "") { didSet { if text != oldValue { needsDisplay = true } } }

    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext, let settings else { return }
        CardDrawing.drawCard(in: ctx, rect: bounds, design: design, settings: settings, text: text)
    }
}

/// Önizleme ve küçük görsellerin ortak çizimi.
enum CardDrawing {
    static func drawCard(in ctx: CGContext, rect card: CGRect, design: DesignSource?, settings: TemplateSettings,
                         text: CardText) {
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(card)
        if let img = design?.previewImage {
            ctx.saveGState()
            ctx.interpolationQuality = .high
            ctx.draw(img, in: card)
            ctx.restoreGState()
        }
        let spec = CardSpec(settings: settings)
        guard spec.size.width > 0 else { return }
        let scale = card.width / spec.size.width
        ctx.saveGState()
        ctx.translateBy(x: card.minX, y: card.minY)
        ctx.scaleBy(x: scale, y: scale)
        if text.isEmpty {
            // Boş yeni sayfa: nereye yazılacağını soluk bir örnekle göster.
            ctx.setAlpha(0.3)
            TextFitter.draw(spec.layout(CardText(name: "Ad Soyad", title: "Unvan")), in: ctx)
        } else {
            TextFitter.draw(spec.layout(text), in: ctx)
        }
        ctx.restoreGState()
    }
}

struct CardThumbnail: NSViewRepresentable {
    let design: DesignSource?
    let settings: TemplateSettings
    let text: CardText

    func makeNSView(context: Context) -> CardThumbnailNSView { CardThumbnailNSView() }

    func updateNSView(_ v: CardThumbnailNSView, context: Context) {
        v.design = design
        v.settings = settings
        v.text = text
    }
}

// MARK: - Sağ panel: sayfalar

struct PagesPanel: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Sayfalar").font(.system(size: 14, weight: .semibold))
                    Text(state.hasList ? "\(state.people.count) kart" : "Henüz sayfa yok")
                        .font(.caption).foregroundColor(.secondary)
                }
                Spacer()
                Button {
                    state.addPage()
                } label: {
                    Label("Yeni Sayfa", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .help("Elle doldurulacak boş bir kart ekler")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider()

            if state.hasList {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(Array(state.people.indices), id: \.self) { i in
                                PageRow(index: i).id(i)
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: state.currentIndex) { i in
                        withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(i, anchor: .center) }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "rectangle.stack")
                        .font(.system(size: 30, weight: .light))
                        .foregroundColor(.secondary)
                    Text("Excel listesi yüklediğinizde kartlar burada sıralanır.\nTek tek eklemek için Yeni Sayfa'ya tıklayın.")
                        .font(.callout)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(20)
                .frame(maxHeight: .infinity)
            }
        }
        .frame(width: 250)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct PageRow: View {
    @EnvironmentObject var state: AppState
    let index: Int

    var body: some View {
        if index < state.people.count {
            let p = state.people[index]
            let selected = index == state.currentIndex
            let name = state.displayText(p, .name)
            VStack(alignment: .leading, spacing: 6) {
                CardThumbnail(design: state.design, settings: state.settings,
                              text: state.cardText(p))
                    .aspectRatio(CGFloat(state.settings.widthMM / max(state.settings.heightMM, 1)), contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.12),
                                      lineWidth: selected ? 3 : 1))
                    .shadow(color: .black.opacity(0.1), radius: 2, y: 1)

                HStack(spacing: 6) {
                    Text("\(index + 1)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                    Text(name.isEmpty ? "Yeni sayfa" : name)
                        .font(.caption.weight(selected ? .semibold : .regular))
                        .foregroundColor(name.isEmpty ? .secondary : .primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 6) {
                    Menu("PDF") {
                        Button("Baskı için (CMYK)") { state.saveSinglePage(index, as: .print) }
                        Button("Dijital için (küçük dosya)") { state.saveSinglePage(index, as: .digital) }
                    }
                    .fixedSize()
                    .disabled(state.design == nil)
                    .help("Yalnızca bu kartı PDF olarak kaydet")
                    Button("JPG") { state.saveSinglePage(index, as: .jpg) }
                        .disabled(state.design == nil)
                        .help("Yalnızca bu kartı JPG olarak kaydet")
                    Spacer(minLength: 0)
                    if p.isManual {
                        Button {
                            state.deletePage(index)
                        } label: {
                            Image(systemName: "trash").font(.caption)
                        }
                        .help("Bu sayfayı sil")
                    }
                }
                .controlSize(.small)
            }
            .contentShape(Rectangle())
            .onTapGesture { state.selectPage(index) }
        }
    }
}

// MARK: - Önizlemenin altındaki metin düzenleyici

struct CardEditor: View {
    @EnvironmentObject var state: AppState
    @FocusState private var nameFocused: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            field("Ad Soyad", .name, width: 180)
                .focused($nameFocused)
            field("Unvan", .title, width: 200)
            field("Kurum (isteğe bağlı)", .org, width: 170)
            if state.hasList, state.currentPerson.isManual {
                Text("Yeni sayfa")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.accentColor))
                    .padding(.bottom, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.primary.opacity(0.08)))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
        .onChange(of: state.focusNameRequest) { _ in
            DispatchQueue.main.async { nameFocused = true }
        }
    }

    private func field(_ label: String, _ f: CardField, width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.caption).foregroundColor(.secondary)
            TextField(label, text: Binding(get: { state.currentText(f) },
                                           set: { state.setCurrentText($0, for: f) }))
                .textFieldStyle(.roundedBorder)
                .frame(width: width)
        }
    }
}
