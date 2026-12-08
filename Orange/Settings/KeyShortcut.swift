import AppKit
import Carbon.HIToolbox

/// Uma tecla, com ou sem modificadores, escolhida pelo usuário.
struct KeyShortcut: Codable, Equatable {
    var keyCode: Int
    var character: String
    var modifiers: UInt = 0

    static let z = KeyShortcut(keyCode: kVK_ANSI_Z, character: "Z")
    static let x = KeyShortcut(keyCode: kVK_ANSI_X, character: "X")
    static let c = KeyShortcut(keyCode: kVK_ANSI_C, character: "C")
    static let finderDefault = KeyShortcut(keyCode: kVK_ANSI_C, character: "C", modifiers: NSEvent.ModifierFlags([.option, .command]).rawValue)

    var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }

    var symbol: String {
        var text = ""
        if flags.contains(.control) { text += "⌃" }
        if flags.contains(.option) { text += "⌥" }
        if flags.contains(.shift) { text += "⇧" }
        if flags.contains(.command) { text += "⌘" }
        return text + character
    }

    var carbonModifiers: UInt32 {
        var value = 0
        if flags.contains(.control) { value |= controlKey }
        if flags.contains(.option) { value |= optionKey }
        if flags.contains(.shift) { value |= shiftKey }
        if flags.contains(.command) { value |= cmdKey }
        return UInt32(value)
    }

    /// Letra ou sinal visível da tecla, sem os modificadores. Nulo para setas, F1, Return etc.
    private static func character(of event: NSEvent) -> String? {
        guard let text = event.characters(byApplyingModifiers: [])?.uppercased(), text.count == 1,
              let scalar = text.unicodeScalars.first,
              !CharacterSet.controlCharacters.contains(scalar), !CharacterSet.whitespaces.contains(scalar),
              !(0xF700...0xF8FF).contains(scalar.value) else { return nil }
        return text
    }

    /// Tecla da roda: uma só, sem modificador. Os números já escolhem os itens.
    static func wheelKey(from event: NSEvent) -> KeyShortcut? {
        guard event.modifierFlags.isDisjoint(with: [.command, .option, .control]),
              WheelKeys.digits[Int(event.keyCode)] == nil, let character = character(of: event) else { return nil }
        return KeyShortcut(keyCode: Int(event.keyCode), character: character)
    }

    /// Atalho do Finder: pede dois modificadores para não tomar ⌘C, ⌘V e parecidos.
    static func finderShortcut(from event: NSEvent) -> KeyShortcut? {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let count = [NSEvent.ModifierFlags.command, .option, .control, .shift].filter(flags.contains).count
        guard count >= 2, let character = character(of: event) else { return nil }
        return KeyShortcut(keyCode: Int(event.keyCode), character: character, modifiers: flags.rawValue)
    }
}
