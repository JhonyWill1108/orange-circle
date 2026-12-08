import SwiftUI
import AppKit

/// Espera a próxima tecla na janela de Ajustes. Só um campo grava por vez.
@MainActor
final class KeyRecorder: ObservableObject {
    static let shared = KeyRecorder()
    @Published private(set) var activeField: String?
    private var monitor: Any?
    private var observer: NSObjectProtocol?

    func start(_ field: String, parse: @escaping (NSEvent) -> KeyShortcut?, save: @escaping (KeyShortcut) -> Void) {
        stop()
        activeField = field
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { self?.stop(); return nil } // Esc
            guard let key = parse(event) else { NSSound.beep(); return nil }
            save(key)
            self?.stop()
            return nil
        }
        observer = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        monitor = nil
        observer = nil
        activeField = nil
    }
}

struct KeyRecorderRow: View {
    let title: String
    let key: KeyShortcut
    let parse: (NSEvent) -> KeyShortcut?
    let save: (KeyShortcut) -> Void
    @ObservedObject private var recorder = KeyRecorder.shared

    var body: some View {
        let recording = recorder.activeField == title
        LabeledContent(title) {
            Button {
                if recording { recorder.stop() } else { recorder.start(title, parse: parse, save: save) }
            } label: {
                Text(recording ? "Aperte a tecla…" : key.symbol).fontWeight(.semibold).frame(minWidth: 70)
            }
            .help("Clique e aperte a nova tecla. Esc cancela.")
        }
    }
}
