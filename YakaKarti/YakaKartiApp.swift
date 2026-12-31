import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct YakaKartiApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var state = AppState()

    var body: some Scene {
        Window("Yaka Kartı Üretici", id: "main") {
            ContentView()
                .environmentObject(state)
                // Finder'da çift tıklanan .yakakarti şablonu.
                .onOpenURL { state.open(droppedURL: $0) }
        }
        .windowToolbarStyle(.unified)
        .commands {
            // Sade menü: yalnızca şablon işlemleri ve kullanım kılavuzu.
            CommandGroup(replacing: .newItem) {
                Button("Şablon Aç…") { state.openTemplate() }
                    .keyboardShortcut("o")
                Button("Şablonu Kaydet…") { state.saveTemplate() }
                    .keyboardShortcut("s")
            }
            CommandGroup(replacing: .help) {
                Button("Nasıl Kullanılır?") { state.showHelp = true }
                    .keyboardShortcut("?")
            }
        }
    }
}
