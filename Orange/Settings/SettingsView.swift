import SwiftUI
import AppKit

struct SettingsView: View {
    @ObservedObject var settings = AppSettings.shared

    var body: some View {
        Form {
            Section("Teclas da roda") {
                Picker("Converter", selection: $settings.convertModifier) { modifierOptions }
                Picker("Ferramentas", selection: $settings.toolsModifier) { modifierOptions }
                Picker("Ações", selection: $settings.actionsModifier) { modifierOptions }
                Text("Comece a arrastar, toque na tecla e solte o arquivo no formato. Esc cancela.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Sem arrastar") {
                Toggle("Usar ⌥⌘C no Finder para converter a seleção", isOn: $settings.finderHotKeyEnabled)
                Text("Com isto ligado, ⌥⌘C deixa de copiar o caminho do arquivo no Finder. Para isso, use Ações → Caminho.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Resultado") {
                Picker("Salvar", selection: $settings.outputLocation) {
                    ForEach(OutputLocation.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("Terminal", selection: $settings.terminalApp) {
                    ForEach(TerminalApp.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Sons", isOn: $settings.soundsEnabled)
                Toggle("Vibração no trackpad", isOn: $settings.hapticsEnabled)
                Toggle("Abrir ao iniciar o Mac", isOn: $settings.launchAtLogin)
                Slider(value: $settings.wheelRadius, in: 110...220, step: 10) { Text("Tamanho da roda") }
            }
            Section("Programas auxiliares (opcionais)") {
                HStack {
                    TextField("Caminho do ffmpeg", text: Binding(get: { settings.ffmpegPath ?? "" }, set: { settings.ffmpegPath = $0.isEmpty ? nil : $0 }))
                    Button("Escolher…") {
                        let panel = NSOpenPanel(); panel.canChooseFiles = true; panel.canChooseDirectories = false
                        if panel.runModal() == .OK, let url = panel.url { settings.ffmpegPath = url.path }
                    }
                }
                ToolStatusRow(tool: .ffmpeg, note: "MP3, OGG, MKV, WebM, GIF, AVIF")
                ToolStatusRow(tool: .cwebp, note: "WebP")
                ToolStatusRow(tool: .soffice, note: "PowerPoint, Word .doc, Excel .xls")
                ToolStatusRow(tool: .unar, note: "RAR e 7z")
                ToolStatusRow(tool: .exiftool, note: "metadados avançados")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .frame(width: 540, height: 640)
        .background(Brand.background)
        .tint(Brand.orange)
    }

    private var modifierOptions: some View {
        ForEach(ModifierKey.allCases) { key in Text("\(key.symbol) \(key.title)").tag(key) }
    }
}

struct ToolStatusRow: View {
    let tool: ToolLocator.Tool
    let note: String
    var body: some View {
        let url = ToolLocator.url(for: tool)
        HStack {
            Image(systemName: url == nil ? "xmark.circle" : "checkmark.circle.fill")
                .foregroundStyle(url == nil ? Color.secondary : Brand.teal)
            Text(tool.rawValue).font(.body.monospaced())
            Text(note).foregroundStyle(.secondary)
            Spacer()
            Text(url?.path ?? "não instalado").font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
        }
    }
}

@MainActor
final class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()
    private init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 560), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Ajustes do \(Brand.name)"
        window.contentViewController = NSHostingController(rootView: SettingsView())
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }
    required init?(coder: NSCoder) { fatalError() }
    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}
