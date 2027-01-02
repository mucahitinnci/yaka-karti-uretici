import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let yakaKartiTemplate = UTType(exportedAs: "com.yakakarti.sablon-dosyasi", conformingTo: .data)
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

enum AppSheet: String, Identifiable {
    case help, output, saveTemplate
    var id: String { rawValue }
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
    @Published var progress: Double = 0
    @Published var alertMessage: String?
    @Published var listFileName: String?
    @Published var templateURL: URL?
    /// Açık olan küçük pencere (kılavuz, kayıt türü, şablon kaydetme).
    @Published var sheet: AppSheet?
    /// Şablon kaydedilince kısa süre gösterilen onay.
    @Published var savedMessage: String?
    /// PDF/JPG kaydedilince sol altta kısa süre görünen yazı.
    @Published var exportMessage: String?
    @Published var recentTemplates: [TemplateEntry] = []
    /// Yeni sayfa eklenince "Ad Soyad" kutusuna odaklanmak için artar.
    @Published var focusNameRequest = 0

    /// Son kaydedilen ya da şablondan açılan liste (kaydedilmemiş değişikliği anlamak için).
    private var savedPeople: [Person] = []
    var confirmReplaceList: () -> Bool = AppState.askReplaceList
    var confirmReplaceFile: (URL) -> Bool = AppState.askReplaceFile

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

    func cardText(_ person: Person) -> CardText {
        // Kutuya yazılan ya da eski şablondan gelen "-" de karta basılmaz.
        func text(_ field: CardField) -> String { TurkishText.meaningful(displayText(person, field)) }
        return CardText(name: text(.name), title: text(.title), org: text(.org))
    }

    /// Listede en az bir kişinin kurumu var mı?
    var hasOrganizations: Bool { people.contains { !($0.orgOverride ?? $0.org).isEmpty } }

    func currentText(_ field: CardField) -> String { displayText(currentPerson, field) }

    func setCurrentText(_ text: String, for field: CardField) {
        var p = currentPerson
        if p.isManual {
            p.setRaw(text, for: field)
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
        if !canOpen(step) { step = .list }
    }

    /// Adımlar sırayla açılır: tasarım → liste → yazı.
    func canOpen(_ s: Step) -> Bool {
        switch s {
        case .design: return true
        case .list: return design != nil || hasList
        case .text: return design != nil && hasList
        }
    }

    func selectPage(_ index: Int) {
        guard people.indices.contains(index) else { return }
        currentIndex = index
    }

    /// PDF'e girecek kartlar (boş bırakılmış yeni sayfalar atlanır).
    private func exportCards(_ indices: [Int]) -> [CardText] {
        indices.compactMap { i in
            let p = people[i]
            if p.isManual && p.isEmpty { return nil }
            return cardText(p)
        }
    }

    /// Yalnızca tek bir sayfayı seçili türde (Baskı, Dijital, JPG) kaydeder.
    func saveSinglePage(_ index: Int, as kind: OutputKind) {
        guard design != nil, people.indices.contains(index) else { return }
        let p = people[index]
        guard !p.isEmpty, let card = exportCards([index]).first else {
            alertMessage = "Bu sayfa boş. Önce Ad Soyad yazın."
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [kind == .jpg ? .jpeg : .pdf]
        let base = TurkishText.clean(card.name)
        panel.nameFieldStringValue = (base.isEmpty ? "Yaka Kartı" : base) + kind.fileSuffix + "." + kind.fileExtension
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if kind == .jpg {
                try CardRenderer.exportJPG(to: url, settings: settings, design: design, card: card)
            } else {
                try CardRenderer.exportPDF(to: url, settings: settings, design: design, kind: kind, cards: [card]) { _ in }
            }
            announceExport(url)
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    /// Klasör açılmaz; nereye kaydedildiği pencerede yazar ve kendiliğinden kaybolur.
    private func announceExport(_ url: URL) {
        let message = "Kaydedildi: \(url.lastPathComponent) · \(AppState.placeName(of: url))"
        exportMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [self] in
            if exportMessage == message { exportMessage = nil }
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
                alertMessage = "Listede isim bulunamadı. 1. sütunda Ad Soyad, 2. sütunda Unvan, varsa 3. sütunda Kurum olmalı."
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

    static var templatesFolder: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
        return docs.appendingPathComponent("Yaka Kartı Şablonları", isDirectory: true)
    }()

    static var desktopFolder: URL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")

    @discardableResult
    private func ensureTemplatesFolder() -> URL {
        let url = AppState.templatesFolder
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static let recentsKey = "sonSablonlar"

    /// Açılış ekranındaki liste: şablon klasöründekiler ve başka yerlere kaydedilen/oralardan açılan son şablonlar.
    /// Başka yerdekiler dosyaya dokunmadan listelenir; macOS gereksiz izin sormasın.
    func refreshTemplates() {
        let folder = AppState.templatesFolder
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])) ?? []
        let inFolder = urls
            .filter { $0.pathExtension.lowercased() == "yakakarti" }
            .map { url in
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return TemplateEntry(url: url, modified: date)
            }
        let elsewhere = savedRecents().map { TemplateEntry(url: URL(fileURLWithPath: $0.key), modified: $0.value) }
        recentTemplates = (inFolder + elsewhere).sorted { $0.modified > $1.modified }
    }

    private func savedRecents() -> [String: Date] {
        UserDefaults.standard.dictionary(forKey: AppState.recentsKey) as? [String: Date] ?? [:]
    }

    private func remember(_ url: URL) {
        let path = url.standardizedFileURL.path
        if url.standardizedFileURL.deletingLastPathComponent().path != AppState.templatesFolder.standardizedFileURL.path {
            var all = savedRecents()
            all[path] = Date()
            for old in all.sorted(by: { $0.value > $1.value }).dropFirst(10) { all[old.key] = nil }
            UserDefaults.standard.set(all, forKey: AppState.recentsKey)
        }
        refreshTemplates()
    }

    private func forget(_ url: URL) {
        var all = savedRecents()
        // Silinen dosyada standart yol farklı yazılabilir; listedeki yol da denenir.
        all[url.path] = nil
        all[url.standardizedFileURL.path] = nil
        UserDefaults.standard.set(all, forKey: AppState.recentsKey)
        refreshTemplates()
    }

    /// Şablonun bulunduğu yerin görünen adı ("Şablonlarım", "Masaüstü", klasör adı).
    static func placeName(of url: URL) -> String {
        let parent = url.standardizedFileURL.deletingLastPathComponent()
        if parent.path == templatesFolder.standardizedFileURL.path { return "Şablonlarım" }
        if parent.path == desktopFolder.standardizedFileURL.path { return "Masaüstü" }
        return FileManager.default.displayName(atPath: parent.path)
    }

    func showTemplatesFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([ensureTemplatesFolder()])
    }

    /// ⌘S: nereye kaydedileceğini soran küçük pencereyi açar.
    func saveTemplate() {
        guard design != nil else {
            alertMessage = "Şablon kaydetmek için önce bir tasarım yükleyin."
            return
        }
        savedMessage = nil
        sheet = .saveTemplate
    }

    var suggestedTemplateName: String {
        templateURL?.deletingPathExtension().lastPathComponent
            ?? design.map { ($0.fileName as NSString).deletingPathExtension } ?? "Yaka Kartı"
    }

    /// Açık olan şablon dosyasını yerinde günceller.
    func updateTemplate() {
        guard let url = templateURL else { return }
        save(to: url)
    }

    /// Şablonlarım'a (şablon klasörüne) ya da masaüstüne kaydeder; aynı adda başka bir dosya varsa sorar.
    func saveTemplate(named name: String, in folder: URL) {
        guard let url = templateFile(named: name, in: folder) else { return }
        if folder == AppState.templatesFolder { ensureTemplatesFolder() }
        let isOpenFile = url.standardizedFileURL.path == templateURL?.standardizedFileURL.path
        if !isOpenFile, FileManager.default.fileExists(atPath: url.path), !confirmReplaceFile(url) { return }
        save(to: url)
    }

    func templateFile(named name: String, in folder: URL) -> URL? {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return folder.appendingPathComponent(CardRenderer.fileNames(for: [name])[0] + ".yakakarti")
    }

    /// Kullanıcının seçtiği herhangi bir klasöre kaydeder.
    func saveTemplateElsewhere(named name: String) {
        closeSheet { [self] in
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.yakaKartiTemplate]
            panel.directoryURL = AppState.desktopFolder
            panel.canCreateDirectories = true
            panel.nameFieldStringValue = templateFile(named: name, in: AppState.desktopFolder)?.lastPathComponent
                ?? suggestedTemplateName + ".yakakarti"
            panel.message = "Şablonun kaydedileceği klasörü seçin."
            guard panel.runModal() == .OK, let url = panel.url else { return }
            save(to: url)
        }
    }

    private func save(to url: URL) {
        guard let d = design else { return }
        guard writeTemplate(to: url, design: d) else {
            // Uyarı, küçük pencere kapandıktan sonra gösterilir.
            let problem = alertMessage
            alertMessage = nil
            closeSheet { [self] in alertMessage = problem }
            return
        }
        let message = "\(url.deletingPathExtension().lastPathComponent) · \(AppState.placeName(of: url))"
        savedMessage = message
        sheet = .saveTemplate
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [self] in
            if sheet == .saveTemplate, savedMessage == message { sheet = nil }
        }
    }

    private static func askReplaceFile(_ url: URL) -> Bool {
        let alert = NSAlert()
        alert.messageText = "“\(url.deletingPathExtension().lastPathComponent)” zaten var"
        alert.informativeText = "\(placeName(of: url)) içindeki şablonun yerine bu şablon kaydedilsin mi?"
        alert.addButton(withTitle: "Vazgeç")
        alert.addButton(withTitle: "Değiştir")
        return alert.runModal() == .alertSecondButtonReturn
    }

    @discardableResult
    func writeTemplate(to url: URL, design d: DesignSource) -> Bool {
        do {
            let file = TemplateFile(designFileName: d.fileName, designData: d.data, settings: settings,
                                    people: hasList ? people : nil, listFileName: hasList ? listFileName : nil)
            try JSONEncoder().encode(file).write(to: url, options: .atomic)
            templateURL = url
            savedPeople = people
            remember(url)
            return true
        } catch {
            alertMessage = "Şablon kaydedilemedi: \(error.localizedDescription)"
            return false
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
        guard FileManager.default.fileExists(atPath: url.path) else {
            forget(url)
            alertMessage = "“\(url.deletingPathExtension().lastPathComponent)” bulunamadı. Taşınmış ya da silinmiş olabilir."
            return
        }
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
            remember(url)
        } catch {
            alertMessage = "Şablon açılamadı. Dosya bozuk ya da bir .yakakarti şablonu değil."
        }
    }

    // MARK: - Üret

    /// Küçük pencereyi kapatır, kapanınca işi yapar (kaydetme paneli onun üstünde açılmasın).
    func closeSheet(then action: @escaping () -> Void) {
        sheet = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: action)
    }

    func generate(as kind: OutputKind) {
        guard hasList, design != nil, !isGenerating else { return }
        guard !exportCards(Array(people.indices)).isEmpty else {
            alertMessage = "Üretilecek dolu sayfa yok. Yeni sayfalara Ad Soyad yazın."
            return
        }
        let baseName = templateURL?.deletingPathExtension().lastPathComponent ?? "Yaka Kartları"
        let url: URL
        if kind == .jpg {
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.canCreateDirectories = true
            panel.prompt = "Buraya Kaydet"
            panel.message = "JPG'lerin kaydedileceği yeri seçin; içinde yeni bir klasör oluşturulur."
            guard panel.runModal() == .OK, let parent = panel.url else { return }
            do { url = try AppState.makeNewFolder(named: baseName + " - JPG", in: parent) } catch {
                alertMessage = "Klasör oluşturulamadı: \(error.localizedDescription)"
                return
            }
        } else {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.pdf]
            panel.nameFieldStringValue = baseName + kind.fileSuffix + ".pdf"
            guard panel.runModal() == .OK, let chosen = panel.url else { return }
            url = chosen
        }
        export(as: kind, to: url)
    }

    func export(as kind: OutputKind, to url: URL) {
        let settings = self.settings
        let cards = exportCards(Array(people.indices))
        let design = self.design
        let total = cards.count
        isGenerating = true
        progress = 0
        exportMessage = nil
        let report: (Int) -> Void = { done in
            guard done % 5 == 0 || done == total else { return }
            DispatchQueue.main.async { self.progress = max(self.progress, Double(done) / Double(total)) }
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result {
                if kind == .jpg {
                    try CardRenderer.exportJPGs(to: url, settings: settings, design: design, cards: cards, progress: report)
                } else {
                    try CardRenderer.exportPDF(to: url, settings: settings, design: design, kind: kind, cards: cards, progress: report)
                }
            }
            DispatchQueue.main.async {
                self.isGenerating = false
                switch result {
                case .success: self.announceExport(url)
                case .failure(let error): self.alertMessage = error.localizedDescription
                }
            }
        }
    }

    /// Var olan hiçbir klasöre dokunmadan yeni bir klasör açar ("Ad", "Ad 2", "Ad 3"…).
    static func makeNewFolder(named name: String, in parent: URL) throws -> URL {
        var url = parent.appendingPathComponent(name, isDirectory: true), n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = parent.appendingPathComponent("\(name) \(n)", isDirectory: true); n += 1
        }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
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
