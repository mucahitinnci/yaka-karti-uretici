import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Görünüme ait küçük durumlar (sürükle-bırak vurgusu, HEX kutusu).
final class ViewFlags: ObservableObject {
    @Published var targeted = false
    @Published var text = ""
}

/// Sürüklenen dosyayı uygulamaya iletir.
func handleFileDrop(_ providers: [NSItemProvider], state: AppState) -> Bool {
    guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
        return false
    }
    _ = provider.loadObject(ofClass: URL.self) { url, _ in
        if let url { DispatchQueue.main.async { state.open(droppedURL: url) } }
    }
    return true
}

// MARK: - Ana pencere

struct ContentView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            UpdateBanner()
            HStack(spacing: 0) {
                Sidebar()
                    .frame(width: 340)
                Divider()
                Workspace()
                Divider()
                PagesPanel()
            }
        }
        .frame(minWidth: 1320, minHeight: 760)
        .onAppear { state.applyAppearance() }
        .navigationTitle(state.windowTitle)
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Menu {
                    Button("Şablon Aç…") { state.openTemplate() }
                    Button("Şablonu Kaydet…") { state.saveTemplate() }
                        .disabled(state.design == nil)
                    if !state.recentTemplates.isEmpty {
                        Divider()
                        Text("Son şablonlar")
                        ForEach(state.recentTemplates.prefix(8)) { t in
                            Button(t.name) { state.openTemplate(at: t.url) }
                        }
                    }
                    Divider()
                    Button("Şablon Klasörünü Göster") { state.showTemplatesFolder() }
                } label: {
                    Label("Şablonlar", systemImage: "folder")
                }
                .labelStyle(.titleAndIcon)
                .help("Şablonlar Belgeler › Yaka Kartı Şablonları klasöründe saklanır")

                Button {
                    state.showHelp = true
                } label: {
                    Label("Nasıl kullanılır?", systemImage: "questionmark.circle")
                }
                .labelStyle(.titleAndIcon)

                Button {
                    state.isDark.toggle()
                } label: {
                    Label(state.isDark ? "Açık" : "Koyu", systemImage: state.isDark ? "sun.max" : "moon")
                }
                .labelStyle(.titleAndIcon)
                .help(state.isDark ? "Açık görünüme geç" : "Koyu görünüme geç")
            }
        }
        .sheet(isPresented: $state.showHelp) { HelpSheet() }
        .alert("Uyarı", isPresented: Binding(get: { state.alertMessage != nil },
                                              set: { if !$0 { state.alertMessage = nil } })) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(state.alertMessage ?? "")
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if state.design != nil {
            parts.append("\(fmt(state.settings.widthMM)) × \(fmt(state.settings.heightMM)) mm")
        }
        if state.hasList { parts.append("\(state.people.count) kişi") }
        return parts.joined(separator: " · ")
    }
}

func fmt(_ v: Double) -> String {
    v.formatted(.number.precision(.fractionLength(0...1)))
}

// MARK: - Sol panel

struct Sidebar: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            StepBar()
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 12)
            Divider()
            Group {
                switch state.step {
                case .design: DesignStep()
                case .list: ListStep()
                case .text: TextStep()
                }
            }
            .frame(maxHeight: .infinity)
            Divider()
            GeneratePanel()
                .padding(16)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct StepBar: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Step.allCases) { s in
                Button {
                    state.step = s
                } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(fill(for: s))
                                .frame(width: 30, height: 30)
                            if isDone(s) && state.step != s {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                            } else {
                                Text("\(s.rawValue + 1)")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(state.step == s ? .white : .secondary)
                            }
                        }
                        Text(s.title)
                            .font(.system(size: 12, weight: state.step == s ? .semibold : .regular))
                            .foregroundColor(state.step == s ? .primary : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if s != Step.allCases.last {
                    Capsule()
                        .fill(isDone(s) ? Color.green.opacity(0.6) : Color.secondary.opacity(0.25))
                        .frame(height: 2)
                        .frame(maxWidth: 40)
                        .padding(.top, 14)
                }
            }
        }
    }

    private func isDone(_ s: Step) -> Bool {
        switch s {
        case .design: return state.design != nil
        case .list: return state.hasList
        case .text: return false
        }
    }

    private func fill(for s: Step) -> Color {
        if state.step == s { return .accentColor }
        if isDone(s) { return .green }
        return Color.secondary.opacity(0.18)
    }
}

/// Adımın altındaki "Devam" düğmesi.
struct NextStepButton: View {
    @EnvironmentObject var state: AppState
    let title: String
    let target: Step

    var body: some View {
        HStack {
            Spacer()
            Button {
                state.step = target
            } label: {
                HStack(spacing: 4) {
                    Text(title)
                    Image(systemName: "arrow.right")
                }
            }
            .controlSize(.large)
        }
    }
}

// MARK: - 1. Tasarım

struct DesignStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Form {
            Section {
                DropCard(kind: .design)
            } header: {
                StepHeader(title: "Kart tasarımı", text: "Üzerinde isim olmayan kart tasarımını yükleyin.")
            } footer: {
                Text("PNG, JPG ya da PDF. Dosyayı buraya ya da sağdaki alana sürükleyebilirsiniz.")
            }

            Section {
                NumberRow(label: "Genişlik", unit: "mm", value: state.settings.widthMM) { state.setWidthMM($0) }
                NumberRow(label: "Yükseklik", unit: "mm", value: state.settings.heightMM) { state.setHeightMM($0) }
                NumberRow(label: "Çözünürlük", unit: "DPI", value: state.settings.dpi) { state.setDPI($0) }
            } header: {
                Text("Kart ölçüsü")
            } footer: {
                Text("Birini değiştirip Enter'a basın; diğerleri görselin piksel boyutuna göre hesaplanır.")
            }
            .disabled(state.design == nil)

            if state.design != nil {
                NextStepButton(title: "İsim listesi", target: .list)
                    .listRowBackground(Color.clear)
            }
        }
        .formStyle(.grouped)
    }
}

struct StepHeader: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 15, weight: .semibold)).foregroundColor(.primary)
            Text(text).font(.callout).foregroundColor(.secondary)
        }
        .textCase(nil)
        .padding(.bottom, 4)
    }
}

struct NumberRow: View {
    let label: String
    let unit: String
    let value: Double
    let set: (Double) -> Void

    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 6) {
                TextField("", value: Binding(get: { value }, set: set),
                          format: .number.precision(.fractionLength(0...1)))
                    .multilineTextAlignment(.trailing)
                    .frame(width: 76)
                Text(unit)
                    .foregroundColor(.secondary)
                    .frame(width: 30, alignment: .leading)
            }
        }
    }
}

/// Dosya bırakma/seçme kartı.
struct DropCard: View {
    enum Kind { case design, list }

    @EnvironmentObject var state: AppState
    @StateObject private var flags = ViewFlags()
    let kind: Kind

    var body: some View {
        VStack(spacing: 10) {
            if kind == .design, let d = state.design {
                if let cg = d.previewImage {
                    Image(nsImage: NSImage(cgImage: cg, size: .zero))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxHeight: 130)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
                }
                Text(d.fileName).font(.callout.weight(.medium)).lineLimit(1).truncationMode(.middle)
                Text("\(Int(d.pixelSize.width)) × \(Int(d.pixelSize.height)) \(d.kind == .pdf ? "pt" : "piksel")")
                    .font(.caption).foregroundColor(.secondary)
                Button("Değiştir…") { state.chooseDesign() }
            } else if kind == .list, state.hasList {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.green)
                Text(state.listFileName ?? "").font(.callout.weight(.medium)).lineLimit(1).truncationMode(.middle)
                Text("\(state.people.count) kişi yüklendi").font(.caption).foregroundColor(.secondary)
                Button("Değiştir…") { state.chooseList() }
            } else {
                Image(systemName: kind == .design ? "photo.on.rectangle.angled" : "tablecells")
                    .font(.system(size: 30, weight: .light))
                    .foregroundColor(.accentColor)
                Text(kind == .design ? "Tasarımı buraya sürükleyin" : "Excel dosyasını buraya sürükleyin")
                    .font(.callout.weight(.medium))
                Text("ya da").font(.caption).foregroundColor(.secondary)
                Button(kind == .design ? "Dosya Seç…" : "Excel Seç…") {
                    kind == .design ? state.chooseDesign() : state.chooseList()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(flags.targeted ? Color.accentColor : Color.secondary.opacity(0.3),
                              style: StrokeStyle(lineWidth: flags.targeted ? 2 : 1, dash: [5, 4]))
                .background(RoundedRectangle(cornerRadius: 10)
                    .fill(flags.targeted ? Color.accentColor.opacity(0.08) : Color.clear))
        )
        .onDrop(of: [.fileURL], isTargeted: $flags.targeted) { handleFileDrop($0, state: state) }
    }
}

// MARK: - 2. Liste

struct ListStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Form {
            Section {
                DropCard(kind: .list)
            } header: {
                StepHeader(title: "İsim listesi", text: "Kartlara basılacak kişileri Excel'den yükleyin.")
            } footer: {
                Text("1. sütun Ad Soyad, 2. sütun Unvan (.xlsx). Başlık satırı ve boş satırlar kendiliğinden atlanır.")
            }

            if state.hasList {
                NextStepButton(title: "Yazı ayarları", target: .text)
                    .listRowBackground(Color.clear)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - 3. Yazı

struct TextStep: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Form {
            Section {
                LabeledContent("Yatay") {
                    Picker("", selection: $state.settings.hAlign) {
                        ForEach(HAlign.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 190)
                }
                LabeledContent("Dikey") {
                    Picker("", selection: $state.settings.vAlign) {
                        ForEach(VAlign.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 190)
                }
                LabeledContent("Kartta") {
                    Button {
                        state.centerAreaHorizontally()
                    } label: {
                        Label("Alanı ortala", systemImage: "arrow.left.and.right")
                    }
                }
            } header: {
                StepHeader(title: "Metin alanı",
                           text: "Önizlemedeki mavi kutuyu sürükleyip köşelerinden boyutlandırın.")
            }

            Section {
                Picker("", selection: $state.selectedField) {
                    ForEach(CardField.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

            } header: {
                Text("Ayarlanan alan")
            } footer: {
                Text("Bir kişinin yazısını değiştirmek için önizlemenin altındaki Ad Soyad / Unvan kutularını kullanın; değişiklik yalnızca o karta uygulanır.")
            }

            Section {
                Picker("Font", selection: Binding(get: { state.settings.fontFamily }, set: { state.setFontFamily($0) })) {
                    ForEach(FontCatalog.families, id: \.self) { Text($0).tag($0) }
                }
                Picker("Kalınlık", selection: styleBinding(\.fontName)) {
                    ForEach(FontCatalog.members(of: state.settings.fontFamily)) { Text($0.styleName).tag($0.postScriptName) }
                }
                LabeledContent("Punto") {
                    HStack(spacing: 4) {
                        TextField("", value: Binding(get: { state.selectedStyle.fontSize },
                                                     set: { v in setStyle { $0.fontSize = min(max(v, 1), 400) } }),
                                  format: .number.precision(.fractionLength(0...1)))
                            .multilineTextAlignment(.trailing)
                            .frame(width: 52)
                        Stepper("", value: Binding(get: { state.selectedStyle.fontSize },
                                                   set: { v in setStyle { $0.fontSize = min(max(v, 1), 400) } }),
                                in: 1...400)
                            .labelsHidden()
                    }
                }
                LabeledContent("Renk") { ColorRow() }
                Picker("Harfler", selection: styleBinding(\.letterCase)) {
                    ForEach(LetterCase.allCases) { Text($0.label).tag($0) }
                }
                LabeledContent("Harf aralığı") {
                    HStack(spacing: 6) {
                        Slider(value: Binding(get: { state.selectedStyle.tracking },
                                              set: { v in setStyle { $0.tracking = v.rounded() } }),
                               in: -100...400)
                            .frame(width: 110)
                        Text("\(Int(state.selectedStyle.tracking))")
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                            .frame(width: 30, alignment: .trailing)
                    }
                }
                Toggle("Sığmazsa iki satıra böl", isOn: styleBinding(\.wrap))
            } header: {
                Text("\(state.selectedField.label) stili")
            } footer: {
                Text("Font, isim ve unvana birlikte uygulanır. Metin alana sığmazsa punto kendiliğinden küçülür.")
            }
        }
        .formStyle(.grouped)
    }

    private func styleBinding<T>(_ key: WritableKeyPath<FieldStyle, T>) -> Binding<T> {
        Binding(get: { state.selectedStyle[keyPath: key] },
                set: { v in setStyle { $0[keyPath: key] = v } })
    }

    private func setStyle(_ change: (inout FieldStyle) -> Void) {
        var s = state.selectedStyle
        change(&s)
        state.selectedStyle = s
    }
}

struct ColorRow: View {
    @EnvironmentObject var state: AppState
    @StateObject private var hex = ViewFlags()

    var body: some View {
        HStack(spacing: 6) {
            ColorPicker("", selection: Binding(get: { color(from: state.selectedStyle.colorHex) },
                                               set: { setHex(hexString(from: $0)) }),
                        supportsOpacity: false)
                .labelsHidden()
            TextField("HEX", text: $hex.text, prompt: Text("#000000"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .frame(width: 80)
                .onSubmit { commitHex() }
            Button {
                state.isPickingColor.toggle()
            } label: {
                Image(systemName: "eyedropper")
                    .foregroundColor(state.isPickingColor ? .white : .primary)
                    .frame(width: 18, height: 16)
                    .background(RoundedRectangle(cornerRadius: 4)
                        .fill(state.isPickingColor ? Color.accentColor : Color.clear)
                        .padding(-3))
            }
            .help("Tasarımdan seç: önizlemede tıklanan noktanın rengini alır")
            .disabled(state.design == nil)
        }
        .onAppear { hex.text = state.selectedStyle.colorHex }
        .onChange(of: state.selectedStyle.colorHex) { hex.text = $0 }
        .onChange(of: state.selectedField) { _ in hex.text = state.selectedStyle.colorHex }
    }

    private func commitHex() {
        if let n = HexColor.normalized(hex.text) { setHex(n) } else { hex.text = state.selectedStyle.colorHex }
    }

    private func setHex(_ value: String) {
        var s = state.selectedStyle
        s.colorHex = value
        state.selectedStyle = s
        hex.text = value
    }

    private func color(from hex: String) -> Color {
        let c = HexColor.parse(hex) ?? (0, 0, 0)
        return Color(.sRGB, red: c.r, green: c.g, blue: c.b, opacity: 1)
    }

    private func hexString(from color: Color) -> String {
        guard let ns = NSColor(color).usingColorSpace(.sRGB) else { return state.selectedStyle.colorHex }
        return HexColor.format(r: Double(ns.redComponent), g: Double(ns.greenComponent), b: Double(ns.blueComponent))
    }
}

// MARK: - Üret

struct GeneratePanel: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if state.isGenerating {
                ProgressView(value: state.progress)
                Text("\(Int(state.progress * Double(state.people.count))) / \(state.people.count) kart hazırlanıyor…")
                    .font(.caption).foregroundColor(.secondary)
            }
            HStack {
                Text("PDF türü")
                Spacer()
                Picker("PDF türü", selection: $state.pdfPurpose) {
                    ForEach(PDFPurpose.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            .disabled(state.isGenerating)
            .help("Baskı: tam kalite. Dijital: WhatsApp ve e-posta için küçük dosya. Tek sayfa PDF düğmeleri de bu seçimi kullanır.")
            Button {
                state.generate()
            } label: {
                Label(state.isGenerating ? "Üretiliyor…" : "Üret", systemImage: "doc.richtext")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(state.design == nil || !state.hasList || state.isGenerating)

            if !state.isGenerating {
                Text(hint).font(.caption).foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private var hint: String {
        if state.design == nil { return "Önce bir tasarım yükleyin." }
        if !state.hasList { return "Önce isim listesini yükleyin." }
        return "\(state.people.count) kart · \(state.pdfPurpose.summary)"
    }
}

// MARK: - Sağ alan (önizleme)

struct Workspace: View {
    @EnvironmentObject var state: AppState
    @StateObject private var flags = ViewFlags()

    var body: some View {
        ZStack(alignment: .top) {
            CardCanvas(state: state)
            if state.design == nil {
                WelcomeView()
            } else {
                CardNavigator()
                    .padding(.top, 16)
                VStack {
                    Spacer()
                    CardEditor()
                        .padding(.bottom, 18)
                }
            }
            if flags.targeted {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.accentColor.opacity(0.06)))
                    .overlay(Text("Dosyayı bırakın").font(.title2.weight(.semibold)).foregroundColor(.accentColor))
                    .padding(12)
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $flags.targeted) { handleFileDrop($0, state: state) }
    }
}

/// Önizlemenin üstündeki arama ve gezinme çubuğu.
struct CardNavigator: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        Group {
            if state.hasList {
                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                        TextField("İsim ara", text: $state.searchText)
                            .textFieldStyle(.plain)
                            .frame(width: 190)
                            .onSubmit { state.move(1) }
                        if !state.searchText.isEmpty {
                            Button { state.searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Divider().frame(height: 18)
                    Button { state.move(-1) } label: { Image(systemName: "chevron.left") }
                        .buttonStyle(.borderless)
                        .help("Önceki kart")
                    Text(position)
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                        .frame(minWidth: 70)
                    Button { state.move(1) } label: { Image(systemName: "chevron.right") }
                        .buttonStyle(.borderless)
                        .help("Sonraki kart")
                }
            } else {
                Label("Örnek kart — isim listesi yüklenince gerçek kartlar burada görünür",
                      systemImage: "info.circle")
                    .foregroundColor(.secondary)
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08)))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
    }

    private var position: String {
        if !state.searchText.isEmpty && state.matches.isEmpty { return "Bulunamadı" }
        let base = "\(state.currentIndex + 1) / \(state.people.count)"
        if !state.searchText.isEmpty { return "\(base) · \(state.matches.count) eşleşme" }
        return base
    }
}

// MARK: - Karşılama ekranı

struct WelcomeView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        ZStack {
            Color(nsColor: .underPageBackgroundColor)
            VStack(spacing: 30) {
                VStack(spacing: 12) {
                    Image(systemName: "person.text.rectangle")
                        .font(.system(size: 54, weight: .light))
                        .foregroundColor(.accentColor)
                    Text("Yaka kartlarını üç adımda hazırlayın")
                        .font(.system(size: 26, weight: .semibold))
                    Text("Tasarımı ve isim listesini yükleyin, yazıyı yerleştirin,\ntek tıkla baskıya hazır PDF alın.")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 14) {
                    ActionTile(symbol: "photo.on.rectangle.angled", title: "Yeni Tasarım",
                               subtitle: "PNG, JPG ya da PDF yükleyin", prominent: true) { state.chooseDesign() }
                    ActionTile(symbol: "folder", title: "Şablon Aç",
                               subtitle: "Kayıtlı bir şablondan başlayın", prominent: false) { state.openTemplate() }
                }

                if !state.recentTemplates.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Son şablonlar")
                            .font(.headline)
                        VStack(spacing: 0) {
                            ForEach(Array(state.recentTemplates.prefix(5).enumerated()), id: \.element.id) { i, t in
                                if i > 0 { Divider().padding(.leading, 40) }
                                Button {
                                    state.openTemplate(at: t.url)
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "doc.text.image")
                                            .font(.system(size: 18))
                                            .foregroundColor(.accentColor)
                                            .frame(width: 24)
                                        Text(t.name).lineLimit(1)
                                        Spacer()
                                        Text(t.modified, style: .date)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.08)))
                    }
                    .frame(width: 444)
                }

                Label("Dosyaları bu pencereye sürükleyip bırakabilirsiniz", systemImage: "arrow.down.doc")
                    .font(.callout)
                    .foregroundColor(.secondary)
            }
            .padding(40)
        }
    }
}

struct ActionTile: View {
    let symbol: String
    let title: String
    let subtitle: String
    let prominent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 24))
                Spacer(minLength: 0)
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12))
                    .opacity(0.8)
            }
            .foregroundColor(prominent ? .white : .primary)
            .padding(16)
            .frame(width: 215, height: 128, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(prominent ? Color.accentColor : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.primary.opacity(prominent ? 0 : 0.08)))
            .shadow(color: .black.opacity(prominent ? 0.18 : 0.06), radius: 8, y: 3)
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Yardım

struct HelpSheet: View {
    @EnvironmentObject var state: AppState

    private let steps: [(String, String, String)] = [
        ("photo.on.rectangle.angled", "Tasarımı yükleyin",
         "İsimsiz kart tasarımını seçin (PNG, JPG ya da PDF). Kart ölçüsünü mm ya da DPI olarak girin; biri değişince diğerleri hesaplanır."),
        ("tablecells", "İsim listesini yükleyin",
         "Excel (.xlsx) dosyasında 1. sütun Ad Soyad, 2. sütun Unvan olmalı. Başlık ve boş satırlar atlanır."),
        ("textformat", "Yazıyı yerleştirin",
         "Önizlemedeki mavi \"Metin alanı\" kutusunu sürükleyip boyutlandırın. Hizalamayı, fontu, rengi ve harf dönüşümünü seçin."),
        ("doc.richtext", "Üretin",
         "Baskı (tam kalite) ya da Dijital (WhatsApp ve e-posta için küçük dosya) seçip Üret'e basın; tüm kartlar her sayfada bir kart olacak şekilde tek PDF'e kaydedilir."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) {
                Image(systemName: "questionmark.circle.fill")
                    .font(.system(size: 34))
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Nasıl kullanılır?").font(.system(size: 22, weight: .semibold))
                    Text("Dört adımda baskıya hazır yaka kartları").foregroundColor(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .top, spacing: 14) {
                        ZStack {
                            Circle().fill(Color.accentColor.opacity(0.14)).frame(width: 36, height: 36)
                            Image(systemName: s.0).foregroundColor(.accentColor)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(i + 1). \(s.1)").font(.system(size: 14, weight: .semibold))
                            Text(s.2).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Label("İpuçları", systemImage: "lightbulb").font(.system(size: 13, weight: .semibold))
                Text("• Bir kişinin yazısını düzeltmek için üstteki arama kutusuyla kişiyi bulun, önizlemenin altındaki Ad Soyad / Unvan kutularında düzeltin.")
                Text("• Listede olmayan biri için sağdaki Yeni Sayfa'ya tıklayıp adını ve unvanını yazın. Tek bir kartı PDF olarak almak için sağdaki görselin yanındaki PDF düğmesine basın.")
                Text("• Çalışmanızı üst çubuktaki Şablonlar › Şablonu Kaydet ile saklayın. Tasarım, ayarlar, isim listesi ve düzeltmeleriniz birlikte kaydedilir; şablonu açınca kaldığınız yerden devam edersiniz. Yeni bir etkinlikte yeni Excel'i yüklemeniz yeter.")
                Text("• Dosyaları pencereye sürükleyip bırakabilirsiniz.")
            }
            .font(.callout)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))

            HStack {
                Spacer()
                Button("Tamam") { state.showHelp = false }
                    .keyboardShortcut(.defaultAction)
                    .controlSize(.large)
            }
        }
        .padding(28)
        .frame(width: 540)
    }
}
