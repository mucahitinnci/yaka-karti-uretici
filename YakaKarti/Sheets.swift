import SwiftUI

/// Küçük pencerelerdeki büyük seçim satırı.
private struct ChoiceRow: View {
    let symbol: String
    let title: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9).fill(Color.accentColor.opacity(0.14)).frame(width: 42, height: 42)
                    Image(systemName: symbol).font(.system(size: 18)).foregroundColor(.accentColor)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    Text(detail).font(.callout).foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundColor(.secondary)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Üret'e basınca: kartlar hangi türde kaydedilsin?
struct OutputSheet: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Nasıl kaydedilsin?").font(.system(size: 20, weight: .semibold))
                Text("\(state.people.count) kart").foregroundColor(.secondary)
            }
            VStack(spacing: 10) {
                ForEach(OutputKind.allCases) { kind in
                    ChoiceRow(symbol: kind.symbol, title: kind.label, detail: kind.summary) {
                        state.closeSheet { state.generate(as: kind) }
                    }
                }
            }
            HStack {
                Spacer()
                Button("Vazgeç") { state.sheet = nil }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}

/// ⌘S: şablon nereye kaydedilsin?
struct SaveTemplateSheet: View {
    @EnvironmentObject var state: AppState
    @StateObject private var name = ViewFlags()

    var body: some View {
        Group {
            if let saved = state.savedMessage {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 44)).foregroundColor(.green)
                    Text("Şablon kaydedildi").font(.system(size: 18, weight: .semibold))
                    Text(saved).foregroundColor(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
            } else {
                form
            }
        }
        .padding(24)
        .frame(width: 480)
        .onAppear { name.text = state.suggestedTemplateName }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Şablonu kaydet").font(.system(size: 20, weight: .semibold))
                Text("Tasarım, ayarlar, isim listesi ve düzeltmeleriniz birlikte kaydedilir.").foregroundColor(.secondary)
            }
            if let url = state.templateURL {
                Button {
                    state.updateTemplate()
                } label: {
                    Text("Açık şablonu güncelle: \(url.deletingPathExtension().lastPathComponent) (\(AppState.placeName(of: url)))")
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                Text("ya da ayrı bir şablon olarak kaydedin:").font(.callout).foregroundColor(.secondary)
            }
            HStack {
                Text("Ad")
                TextField("Şablon adı", text: $name.text).textFieldStyle(.roundedBorder)
            }
            VStack(spacing: 10) {
                ChoiceRow(symbol: "square.stack", title: "Şablonlarım", detail: "Uygulamanın kendi şablon klasöründe durur.") {
                    state.saveTemplate(named: name.text, in: AppState.templatesFolder)
                }
                ChoiceRow(symbol: "menubar.dock.rectangle", title: "Masaüstü", detail: "Dosya masaüstünüze kaydedilir.") {
                    state.saveTemplate(named: name.text, in: AppState.desktopFolder)
                }
                ChoiceRow(symbol: "folder", title: "Başka klasör…", detail: "Klasörü kendiniz seçin.") {
                    state.saveTemplateElsewhere(named: name.text)
                }
            }
            .disabled(name.text.trimmingCharacters(in: .whitespaces).isEmpty)
            HStack {
                Spacer()
                Button("Vazgeç") { state.sheet = nil }.keyboardShortcut(.cancelAction)
            }
        }
    }
}
