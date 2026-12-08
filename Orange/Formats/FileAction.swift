import Foundation

/// File actions (Control wheel). Work with any file, folder or mixed selection.
enum FileAction: String, CaseIterable, Identifiable {
    case blip, float, copy, move, copyPath, terminal
    var id: String { rawValue }
    var name: String {
        switch self {
        case .blip: return "BLIP"
        case .float: return "FIXAR"
        case .copy: return "COPIAR"
        case .move: return "MOVER"
        case .copyPath: return "CAMINHO"
        case .terminal: return "TERMINAL"
        }
    }
    var symbol: String {
        switch self {
        case .blip: return "paperplane"
        case .float: return "pin"
        case .copy: return "doc.on.doc"
        case .move: return "folder"
        case .copyPath: return "text.quote"
        case .terminal: return "terminal"
        }
    }
    var summary: String {
        switch self {
        case .blip: return "Enviar pelo Blip."
        case .float: return "Guardar numa bandeja flutuante para arrastar depois."
        case .copy: return "Copiar os arquivos para colar no Finder."
        case .move: return "Escolher uma pasta e mover os originais."
        case .copyPath: return "Copiar os caminhos completos como texto."
        case .terminal: return "Abrir a pasta no Terminal ou iTerm2."
        }
    }
}
