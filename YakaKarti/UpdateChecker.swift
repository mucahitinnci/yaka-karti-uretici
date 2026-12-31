import AppKit
import SwiftUI

/// Açılışta bir kez GitHub'daki son sürüm numarasına bakar. Uygulamanın internete bağlandığı tek yer
/// burasıdır; hiçbir kullanıcı verisi (liste, tasarım, şablon) gönderilmez. Bağlantı yoksa sessizce geçilir.
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()

    static let latestURL = URL(string: "https://api.github.com/repos/mucahitinnci/yaka-karti-uretici/releases/latest")!
    static let downloadURL = URL(string: "https://github.com/mucahitinnci/yaka-karti-uretici/releases/latest/download/Yaka-Karti-Uretici.dmg")!

    /// Kurulu olandan daha yeni bir sürüm varsa numarası.
    @Published var newVersion: String?
    @Published var downloadStarted = false

    let currentVersion: String
    private let endpoint: URL
    private var checked = false

    init(currentVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
         endpoint: URL = UpdateChecker.latestURL) {
        self.currentVersion = currentVersion
        self.endpoint = endpoint
    }

    func check(completion: (() -> Void)? = nil) {
        guard !checked else { return }
        checked = true
        var request = URLRequest(url: endpoint, timeoutInterval: 10)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        // Çerez ve önbellek tutmayan oturum.
        URLSession(configuration: .ephemeral).dataTask(with: request) { [weak self] data, response, _ in
            let ok = (response as? HTTPURLResponse)?.statusCode == 200
            let latest = ok ? data.flatMap(UpdateChecker.version(fromRelease:)) : nil
            DispatchQueue.main.async {
                if let self, let latest, UpdateChecker.isNewer(latest, than: self.currentVersion) {
                    self.newVersion = latest
                }
                completion?()
            }
        }.resume()
    }

    func download() {
        NSWorkspace.shared.open(UpdateChecker.downloadURL)
        downloadStarted = true
    }

    /// GitHub yanıtındaki etiketi ("v1.3") sürüm numarasına ("1.3") çevirir.
    static func version(fromRelease data: Data) -> String? {
        struct Release: Decodable { let tag_name: String }
        guard let tag = try? JSONDecoder().decode(Release.self, from: data).tag_name else { return nil }
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        return numbers(version) == nil ? nil : version
    }

    /// Sayı sayı karşılaştırır: 1.10 > 1.9, 1.3 == 1.3.0. Okunamayan sürümde bildirim gösterilmez.
    static func isNewer(_ a: String, than b: String) -> Bool {
        guard var x = numbers(a), var y = numbers(b) else { return false }
        while x.count < y.count { x.append(0) }
        while y.count < x.count { y.append(0) }
        return y.lexicographicallyPrecedes(x)
    }

    private static func numbers(_ s: String) -> [Int]? {
        let parts = s.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard !parts.isEmpty, parts.allSatisfy({ $0 != nil && $0! >= 0 }) else { return nil }
        return parts.compactMap { $0 }
    }
}

/// Yeni sürüm varsa pencerenin üstünde görünen ince şerit.
struct UpdateBanner: View {
    @ObservedObject var updates = UpdateChecker.shared

    var body: some View {
        VStack(spacing: 0) {
            if let version = updates.newVersion {
                HStack(spacing: 10) {
                    Image(systemName: updates.downloadStarted ? "checkmark.circle.fill" : "arrow.down.circle.fill")
                        .foregroundColor(.accentColor)
                    if updates.downloadStarted {
                        Text("İndirme tarayıcınızda başladı. Çalışmanızı kaydedip uygulamayı kapatın, sonra inen dosyadaki uygulamayı Applications klasörüne sürükleyip Değiştir deyin.")
                    } else {
                        Text("Yeni sürüm var: \(version)").fontWeight(.medium)
                        Text("(sizdeki \(updates.currentVersion))").foregroundColor(.secondary)
                    }
                    Spacer()
                    if !updates.downloadStarted {
                        Button("İndir") { updates.download() }
                            .buttonStyle(.borderedProminent)
                    }
                    Button(updates.downloadStarted ? "Kapat" : "Sonra") { updates.newVersion = nil }
                }
                .font(.callout)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.12))
                Divider()
            }
        }
        .onAppear { updates.check() }
    }
}
