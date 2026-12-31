import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let yakaKartiTemplate = UTType(exportedAs: "com.yakakarti.sablon", conformingTo: .data)
    static let xlsx = UTType(filenameExtension: "xlsx") ?? .data
}

/// Sol paneldeki adımlar.
enum Step: Int, CaseIterable, Identifiable {
    case design, list, text

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .design: return "Tasarım"
        case .list: return "Liste"
        case .text: return "Yazı"
        }
    }

    var symbol: String {
        switch self {
        case .design: return "photo"
        case .list: return "list.bullet.rectangle"
        case .text: return "textformat"
        }
    }
}

/// Şablonlar klasöründeki bir şablon.
struct TemplateEntry: Identifiable, Hashable {
    let url: URL
    let modified: Date
    var id: URL { url }
    var name: String { url.deletingPathExtension().lastPathComponent }
}

/// Uygulamanın tüm durumu.
final class AppState: ObservableObject {
    @Published var design: DesignSource?
    @Published var settings = TemplateSettings.makeDefault()
    @Published var people: [Person] = []
    @Published var currentIndex = 0
    @Published var selectedField: CardField = .name
    @Published var searchText = "" {
        didSet { if searchText != oldValue { jumpToFirstMatch() } }
    }
    @Published var step: Step = .design
    @Published var isPickingColor = false
    @Published var isGenerating = false
    /// Her açılışta Baskı ile başlar; yanlışlıkla düşük çözünürlüklü baskı alınmasın.
    @Published var pdfPurpose: PDFPurpose = .print
    @Published var progress: Double = 0
    @Published var alertMessage: String?
    @Published var listFileName: String?
    @Published var templateURL: URL?
    @Published var showHelp = false
    @Published var recentTemplates: [TemplateEntry] = []
    /// Yeni sayfa eklenince "Ad Soyad" kutusuna odaklanmak için artar.
    @Published var focusNameRequest = 0

    /// Son kaydedilen ya da şablondan açılan liste (kaydedilmemiş değişikliği anlamak için).
    private var savedPeople: [Person] = []
    var confirmReplaceList: () -> Bool = AppState.askReplaceList

    /// Liste yüklenmeden önce önizlemede gösterilen örnek kart.
    private var sample = Person(name: "Ad Soyad", title: "Unvan")

    var hasList: Bool { !people.isEmpty }

    init() {
        refreshTemplates()
        #if UITEST
        // Yalnızca arayüz testi derlemesinde: dosyaları panel açmadan yükler.
        let env = ProcessInfo.processInfo.environment
        if let path = env["YK_DESIGN"] { loadDesign(from: URL(fileURLWithPath: path)) }
        if let path = env["YK_LIST"] { loadList(from: URL(fileURLWithPath: path)) }
        if let s = env["YK_STEP"], let n = Int(s), let st = Step(rawValue: n) { step = st }
        #endif
    }

    var currentPerson: Person {
        hasList ? people[min(currentIndex, people.count - 1)] : sample
    }

    var windowTitle: String {
        templateURL?.deletingPathExtension().lastPathComponent ?? "Yaka Kartı Üretici"
    }

    // MARK: - Metinler

    /// Kartta görünen metin: elle yazılan metin ya da listedeki değer, seçili harf dönüşümüyle.
    /// Harf dönüşümü yazarken de uygulanır ("TÜMÜ BÜYÜK" seçiliyse yazılan da büyük görünür).
    func displayText(_ person: Person, _ field: CardField) -> String {
        TurkishText.apply(settings.style(for: field).letterCase, to: person.override(field) ?? person.raw(field))
    }

    func currentText(_ field: CardField) -> String { displayText(currentPerson, field) }

    func setCurrentText(_ text: String, for field: CardField) {
        var p = currentPerson
        if p.isManual {
            if field == .name { p.name = text } else { p.title = text }
        } else {
            let letterCase = settings.style(for: field).letterCase
            let same = TurkishText.apply(letterCase, to: text) == TurkishText.apply(letterCase, to: p.raw(field))
            p.setOverride(same ? nil : text, for: field)
        }
        if hasList { people[min(currentIndex, people.count - 1)] = p } else { sample = p }
    }

    // MARK: - Sayfalar

    /// Boş, elle doldurulacak yeni bir sayfa ekler ve onu açar.
    func addPage() {
        people.append(Person(name: "", title: "", isManual: true))
        searchText = ""
        currentIndex = people.count - 1
        focusNameRequest += 1
    }

    func deletePage(_ index: Int) {
        guard people.indices.contains(index), people[index].isManual else { return }
        people.remove(at: index)
        currentIndex = min(currentIndex, max(0, people.count - 1))
    }

    func selectPage(_ index: Int) {
        guard people.indices.contains(index) else { return }
        currentIndex = index
    }

    /// PDF'e girecek kartlar (boş bırakılmış yeni sayfalar atlanır).
    private func exportCards(_ indices: [Int]) -> [(name: String, title: String)] {
        indices.compactMap { i in
            let p = people[i]
            if p.isManual && p.isEmpty { return nil }
            return (name: displayText(p, .name), title: displayText(p, .title))
        }
    }

    /// Yalnızca tek bir sayfayı PDF olarak kaydeder.
    func saveSinglePage(_ index: Int) {
        guard design != nil, people.indices.contains(index) else { return }
        let p = people[index]
        if p.isEmpty {
            alertMessage = "Bu sayfa boş. Önce Ad Soyad yazın."
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let base = TurkishText.clean(displayText(p, .name))
        panel.nameFieldStringValue = (base.isEmpty ? "Yaka Kartı" : base) + pdfPurpose.fileSuffix + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try CardRenderer.exportPDF(to: url, spec: CardSpec(settings: settings), design: design, purpose: pdfPurpose,
                                       cards: exportCards([index])) { _ in }
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    // MARK: - Görünüm (açık / koyu)

    @Published var isDark: Bool = UserDefaults.standard.object(forKey: "koyuTema") as? Bool
        ?? (UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark") {
        didSet {
            UserDefaults.standard.set(isDark, forKey: "koyuTema")
            applyAppearance()
        }
    }

    func applyAppearance() {
        NSApp?.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    }

    // MARK: - Stil ve hizalama

    var selectedStyle: FieldStyle {
        get { settings.style(for: selectedField) }
        set { settings.setStyle(newValue, for: selectedField) }
    }

    func setFontFamily(_ family: String) {
        settings.fontFamily = family
        for field in CardField.allCases {
            var s = settings.style(for: field)
            let old = FontCatalog.member(postScriptName: s.fontName)
            if let m = FontCatalog.closestMember(in: family, toWeight: old?.weight ?? 5, italic: old?.isItalic ?? false) {
                s.fontName = m.postScriptName
            }
            settings.setStyle(s, for: field)
        }
    }

    /// Metin alanını kartın yatay ortasına taşır.
    func centerAreaHorizontally() {
        settings.textArea.x = (1 - settings.textArea.w) / 2
    }

    // MARK: - Ölçü ve DPI (görselin piksel boyutuna bağlı)

    func setWidthMM(_ mm: Double) {
        guard let d = design, mm > 0 else { return }
        settings.dpi = Double(d.pixelSize.width) * 25.4 / mm
        settings.widthMM = mm
        settings.heightMM = Double(d.pixelSize.height) * 25.4 / settings.dpi
    }

    func setHeightMM(_ mm: Double) {
        guard let d = design, mm > 0 else { return }
        settings.dpi = Double(d.pixelSize.height) * 25.4 / mm
        settings.heightMM = mm
        settings.widthMM = Double(d.pixelSize.width) * 25.4 / settings.dpi
    }

    func setDPI(_ dpi: Double) {
        guard let d = design, dpi > 0 else { return }
        settings.dpi = dpi
        settings.widthMM = Double(d.pixelSize.width) * 25.4 / dpi
        settings.heightMM = Double(d.pixelSize.height) * 25.4 / dpi
    }

    // MARK: - Tasarım ve liste

    func chooseDesign() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .pdf]
        panel.message = "İsimsiz tasarımı seçin (PNG, JPG ya da PDF)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        loadDesign(from: url)
    }

    func loadDesign(from url: URL) {
        do {
            let d = try DesignSource(data: try Data(contentsOf: url), fileName: url.lastPathComponent)
            design = d
            setDPI(d.kind == .pdf ? 72 : (d.nativeDPI.flatMap { $0 > 72 ? $0 : nil } ?? 300))
            step = .design
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    func chooseList() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.xlsx]
        panel.message = "İsim listesini seçin (Excel .xlsx)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        loadList(from: url)
    }

    func loadList(from url: URL) {
        do {
            let list = try XLSXReader.readPeople(from: url)
            guard !list.isEmpty else {
                alertMessage = "Listede isim bulunamadı. 1. sütunda Ad Soyad, 2. sütunda Unvan olmalı."
                return
            }
            // Elle eklenen sayfalar korunur, listenin sonuna eklenir.
            people = list + people.filter(\.isManual)
            currentIndex = 0
            listFileName = url.lastPathComponent
            searchText = ""
            step = .list
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    /// Pencereye ya da bırakma alanlarına sürüklenen dosyayı türüne göre açar.
    func open(droppedURL url: URL) {
        switch url.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "pdf": loadDesign(from: url)
        case "xlsx": loadList(from: url)
        case "yakakarti": openTemplate(at: url)
        case "xls": alertMessage = XLSXError.notZip.errorDescription
        default: alertMessage = "Bu dosya türü desteklenmiyor. Tasarım için PNG, JPG ya da PDF; liste için Excel (.xlsx) kullanın."
        }
    }

    // MARK: - Şablonlar (Belgeler/Yaka Kartı Şablonları)

    static var templatesFolder: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
        return docs.appendingPathComponent("Yaka Kartı Şablonları", isDirectory: true)
    }

    @discardableResult
    private func ensureTemplatesFolder() -> URL {
        let url = AppState.templatesFolder
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func refreshTemplates() {
        let folder = AppState.templatesFolder
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
        recentTemplates = urls
            .filter { $0.pathExtension.lowercased() == "yakakarti" }
            .map { url in
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return TemplateEntry(url: url, modified: date)
            }
            .sorted { $0.modified > $1.modified }
    }

    func showTemplatesFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([ensureTemplatesFolder()])
    }

    func saveTemplate() {
        guard let d = design else {
            alertMessage = "Şablon kaydetmek için önce bir tasarım yükleyin."
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.yakaKartiTemplate]
        panel.directoryURL = ensureTemplatesFolder()
        panel.nameFieldStringValue = templateURL?.lastPathComponent
            ?? ((d.fileName as NSString).deletingPathExtension + ".yakakarti")
        panel.message = hasList
            ? "Tasarım, ayarlar ve isim listesi (düzeltmelerinizle birlikte) kaydedilir."
            : "Şablonlar Belgeler › Yaka Kartı Şablonları klasöründe saklanır."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        writeTemplate(to: url, design: d)
    }

    func writeTemplate(to url: URL, design d: DesignSource) {
        do {
            let file = TemplateFile(designFileName: d.fileName, designData: d.data, settings: settings,
                                    people: hasList ? people : nil, listFileName: hasList ? listFileName : nil)
            try JSONEncoder().encode(file).write(to: url, options: .atomic)
            templateURL = url
            savedPeople = people
            refreshTemplates()
        } catch {
            alertMessage = "Şablon kaydedilemedi: \(error.localizedDescription)"
        }
    }

    func openTemplate() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.yakaKartiTemplate]
        panel.directoryURL = ensureTemplatesFolder()
        panel.message = "Açmak istediğiniz şablonu seçin"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openTemplate(at: url)
    }

    /// Ekrandaki liste son kaydedilen/açılan şablondakinden farklı mı?
    var hasUnsavedPeople: Bool {
        hasList && !(people.count == savedPeople.count
                     && zip(people, savedPeople).allSatisfy { $0.hasSameContent(as: $1) })
    }

    private static func askReplaceList() -> Bool {
        let alert = NSAlert()
        alert.messageText = "Ekrandaki isim listesi kaydedilmedi"
        alert.informativeText = "Bu şablonun kendi isim listesi var. Açarsanız ekrandaki liste ve düzeltmeleriniz silinir."
        alert.addButton(withTitle: "Vazgeç")
        alert.addButton(withTitle: "Yine de Aç")
        return alert.runModal() == .alertSecondButtonReturn
    }

    func openTemplate(at url: URL) {
        do {
            let file = try JSONDecoder().decode(TemplateFile.self, from: Data(contentsOf: url))
            let d = try DesignSource(data: file.designData, fileName: file.designFileName)
            let savedList = file.people ?? []
            if !savedList.isEmpty, hasUnsavedPeople, !confirmReplaceList() { return }
            var s = file.settings
            var missing = false
            for field in CardField.allCases {
                var st = s.style(for: field)
                if !FontCatalog.isInstalled(postScriptName: st.fontName) {
                    missing = true
                    let fallback = FontCatalog.closestMember(in: FontCatalog.defaultFamily,
                                                             toWeight: field == .name ? 9 : 5, italic: false)
                    st.fontName = fallback?.postScriptName ?? st.fontName
                    s.setStyle(st, for: field)
                }
            }
            if missing || !FontCatalog.families.contains(s.fontFamily) {
                s.fontFamily = FontCatalog.defaultFamily
                alertMessage = "Şablondaki font bu bilgisayarda yüklü değil; yerine \(FontCatalog.defaultFamily) kullanılıyor."
            }
            design = d
            settings = s
            templateURL = url
            // Şablonda liste varsa kalınan yerden devam edilir; yoksa ekrandaki liste korunur.
            if !savedList.isEmpty {
                searchText = ""
                people = savedList
                savedPeople = savedList
                currentIndex = 0
                listFileName = file.listFileName
            }
            step = hasList ? .text : .list
        } catch {
            alertMessage = "Şablon açılamadı. Dosya bozuk ya da bir .yakakarti şablonu değil."
        }
    }

    // MARK: - Üret

    func generate() {
        guard hasList, design != nil, !isGenerating else { return }
        guard !exportCards(Array(people.indices)).isEmpty else {
            alertMessage = "Üretilecek dolu sayfa yok. Yeni sayfalara Ad Soyad yazın."
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = (templateURL?.deletingPathExtension().lastPathComponent ?? "Yaka Kartları")
            + pdfPurpose.fileSuffix + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let spec = CardSpec(settings: settings)
        let cards = exportCards(Array(people.indices))
        let design = self.design
        let purpose = pdfPurpose
        let total = cards.count
        isGenerating = true
        progress = 0

        DispatchQueue.global(qos: .userInitiated).async {
            var lastReported = 0
            do {
                try CardRenderer.exportPDF(to: url, spec: spec, design: design, purpose: purpose, cards: cards) { done in
                    if done - lastReported >= 5 || done == total {
                        lastReported = done
                        DispatchQueue.main.async { self.progress = Double(done) / Double(total) }
                    }
                }
                DispatchQueue.main.async {
                    self.isGenerating = false
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
            } catch {
                DispatchQueue.main.async {
                    self.isGenerating = false
                    self.alertMessage = error.localizedDescription
                }
            }
        }
    }

    // MARK: - Arama ve gezinme

    var matches: [Int] {
        let q = TurkishText.searchKey(searchText)
        guard !q.isEmpty else { return Array(people.indices) }
        return people.indices.filter {
            TurkishText.searchKey(people[$0].name).contains(q)
                || TurkishText.searchKey(displayText(people[$0], .name)).contains(q)
        }
    }

    private func jumpToFirstMatch() {
        guard hasList, !searchText.isEmpty else { return }
        if let first = matches.first { currentIndex = first }
    }

    func move(_ delta: Int) {
        let m = matches
        guard !m.isEmpty else { return }
        if let pos = m.firstIndex(of: currentIndex) {
            currentIndex = m[(pos + delta + m.count) % m.count]
        } else {
            currentIndex = delta > 0 ? (m.first { $0 > currentIndex } ?? m[0])
                                     : (m.last { $0 < currentIndex } ?? m[m.count - 1])
        }
    }

    // MARK: - Damlalık

    func pickColor(atNormalized p: CGPoint) {
        guard let hex = design?.colorHex(atNormalized: p) else { return }
        var s = selectedStyle
        s.colorHex = hex
        selectedStyle = s
        isPickingColor = false
    }
}
