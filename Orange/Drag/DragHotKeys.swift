import AppKit
import Carbon.HIToolbox

/// Teclas que valem só enquanto um arquivo é arrastado.
///
/// Letras e números não aparecem em `CGEventSource.keyState` sem a permissão de
/// Monitoramento de Entrada. Atalhos do sistema chegam sem permissão e ainda
/// evitam que a letra vá para o Finder.
@MainActor
final class DragHotKeys {
    static let signature = OSType(0x4F524344) // "ORCD"
    var action: ((Int) -> Void)?
    private var hotKeys: [Int: EventHotKeyRef] = [:]
    private var eventHandler: EventHandlerRef?

    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let context, let id = EventHotKeyID(event: event), id.signature == DragHotKeys.signature else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<DragHotKeys>.fromOpaque(context).takeUnretainedValue()
            DispatchQueue.main.async { MainActor.assumeIsolated { owner.received(Int(id.id)) } }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
    }

    func register(_ codes: [Int]) {
        for code in codes where hotKeys[code] == nil {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: Self.signature, id: UInt32(code))
            let status = RegisterEventHotKey(UInt32(code), 0, id, GetApplicationEventTarget(), 0, &ref)
            if let ref { hotKeys[code] = ref } else { NSLog("Tecla \(code) indisponível no arrasto: \(status)") }
        }
    }

    func unregisterAll() {
        hotKeys.values.forEach { UnregisterEventHotKey($0) }
        hotKeys.removeAll()
    }

    /// Ignora uma tecla que chegou depois do fim do arrasto.
    private func received(_ code: Int) {
        if hotKeys[code] != nil { action?(code) }
    }
}

extension EventHotKeyID {
    init?(event: EventRef?) {
        self.init()
        guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                MemoryLayout<EventHotKeyID>.size, nil, &self) == noErr else { return nil }
    }
}
