import AppKit
import Carbon.HIToolbox

/// Atalho do Finder (⌥⌘C, se o usuário não trocar). Só fica registrado enquanto o Finder está na frente, para não
/// tomar a mesma combinação de outros apps. Não precisa de Acessibilidade.
@MainActor
final class FinderHotKey {
    static let signature = OSType(0x4F524343) // "ORCC"
    var action: (() -> Void)?
    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var observer: NSObjectProtocol?

    /// Liga ou desliga o atalho (ajuste do usuário ou pausa).
    var isEnabled = false {
        didSet { refresh(frontmost: NSWorkspace.shared.frontmostApplication) }
    }

    var shortcut = KeyShortcut.finderDefault {
        didSet {
            guard shortcut != oldValue else { return }
            unregister()
            refresh(frontmost: NSWorkspace.shared.frontmostApplication)
        }
    }

    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let id = EventHotKeyID(event: event), id.signature == FinderHotKey.signature else { return OSStatus(eventNotHandledErr) }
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
            let id = EventHotKeyID(signature: Self.signature, id: 1)
            let status = RegisterEventHotKey(UInt32(shortcut.keyCode), shortcut.carbonModifiers, id, GetApplicationEventTarget(), 0, &hotKey)
            if status != noErr { NSLog("Atalho \(shortcut.symbol) indisponível: \(status)") }
        } else if !wanted {
            unregister()
        }
    }

    private func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
    }
}
