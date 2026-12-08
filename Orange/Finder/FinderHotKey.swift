import AppKit
import Carbon.HIToolbox

/// Atalho ⌥⌘C. Só fica registrado enquanto o Finder está na frente, para não
/// tomar a mesma combinação de outros apps. Não precisa de Acessibilidade.
@MainActor
final class FinderHotKey {
    var action: (() -> Void)?
    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var observer: NSObjectProtocol?

    /// Liga ou desliga o atalho (ajuste do usuário ou pausa).
    var isEnabled = false {
        didSet { refresh(frontmost: NSWorkspace.shared.frontmostApplication) }
    }

    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return noErr }
            let owner = Unmanaged<FinderHotKey>.fromOpaque(context).takeUnretainedValue()
            DispatchQueue.main.async { MainActor.assumeIsolated { owner.action?() } }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
        observer = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.refresh(frontmost: app) }
        }
    }

    private func refresh(frontmost: NSRunningApplication?) {
        let wanted = isEnabled && frontmost?.bundleIdentifier == "com.apple.finder"
        if wanted, hotKey == nil {
            let id = EventHotKeyID(signature: OSType(0x4F524343), id: 1) // "ORCC"
            let status = RegisterEventHotKey(UInt32(kVK_ANSI_C), UInt32(optionKey | cmdKey), id, GetApplicationEventTarget(), 0, &hotKey)
            if status != noErr { NSLog("Atalho ⌥⌘C indisponível: \(status)") }
        } else if !wanted, let current = hotKey {
            UnregisterEventHotKey(current)
            hotKey = nil
        }
    }
}
