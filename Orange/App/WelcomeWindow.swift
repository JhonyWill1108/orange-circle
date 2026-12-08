import SwiftUI
import AppKit

struct WelcomeView: View {
    @ObservedObject var settings = AppSettings.shared
    var onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                VStack(alignment: .leading) {
                    Text(Brand.name).font(.largeTitle.bold())
                    Text("Converta arquivos sem sair do Finder.").foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                step(settings.convertKey.symbol, "Converter", "Arraste um arquivo, toque em \(settings.convertKey.symbol) e solte no formato.")
                step(settings.toolsKey.symbol, "Ferramentas", "Toque em \(settings.toolsKey.symbol) ao arrastar para comprimir, recortar, juntar e mais.")
                step(settings.actionsKey.symbol, "Ações", "Toque em \(settings.actionsKey.symbol) ao arrastar para enviar pelo Blip, copiar, mover e mais.")
                step(settings.finderShortcut.symbol, "Sem arrastar", "Selecione no Finder, aperte \(settings.finderShortcut.symbol) e clique no formato.")
            }
            Text("Também dá para escolher com as teclas 1 a 9 ou com as setas e Return. Esc cancela. Tudo roda no seu Mac.")
                .font(.callout).foregroundStyle(.secondary)
            Divider()
            Toggle("Abrir ao iniciar o Mac", isOn: $settings.launchAtLogin)
            Text("MP4, MOV, M4A e WAV funcionam só com o macOS. Outros formatos de vídeo e áudio usam o ffmpeg; os Ajustes mostram o que está instalado.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Abrir Ajustes") { SettingsWindowController.shared.show() }
                Button("Começar") { onDone() }.keyboardShortcut(.defaultAction).buttonStyle(BrandButtonStyle())
            }
        }
        .padding(24)
        .frame(width: 520)
        .background(Brand.background)
        .tint(Brand.orange)
    }

    private func step(_ key: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(key).font(.system(size: key.count > 1 ? 14 : 20, weight: .bold, design: .rounded))
                .foregroundStyle(Brand.orange)
                .frame(width: 48, height: 40)
                .background(RoundedRectangle(cornerRadius: 9).fill(Brand.petal))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

@MainActor
final class WelcomeWindowController: NSWindowController {
    static let shared = WelcomeWindowController()
    private init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 440), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Boas-vindas ao \(Brand.name)"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.contentViewController = NSHostingController(rootView: WelcomeView { [weak self] in
            AppSettings.shared.hasSeenWelcome = true
            self?.window?.close()
        })
    }
    required init?(coder: NSCoder) { fatalError() }
    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}
