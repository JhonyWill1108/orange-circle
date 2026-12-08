import Foundation

enum ConversionError: LocalizedError {
    case unsupported(String)
    case toolMissing(String)
    case processFailed(String, String)
    case readFailed(String)
    case writeFailed(String)
    case cancelled
    case invalidOptions(String)

    var errorDescription: String? {
        switch self {
        case .unsupported(let what): return "Esta conversão não é possível: \(what)."
        case .toolMissing(let tool):
            switch tool {
            case "ffmpeg", "ffprobe": return "Este formato precisa do ffmpeg. Instale com `brew install ffmpeg` ou indique o caminho nos Ajustes."
            case "cwebp": return "Para criar WebP, instale o cwebp com `brew install webp`."
            case "soffice": return "Este formato precisa do LibreOffice (libreoffice.org)."
            case "exiftool": return "Falta o ExifTool. Instale com `brew install exiftool`."
            case "unar": return "Para abrir RAR, instale o unar com `brew install unar`."
            default: return "\(tool) não foi encontrado."
            }
        case .processFailed(let tool, let message): return "\(tool) falhou: \(message)"
        case .readFailed(let what): return "Não consegui ler o arquivo: \(what)."
        case .writeFailed(let what): return "Não consegui gravar o resultado: \(what)."
        case .cancelled: return "Cancelado."
        case .invalidOptions(let what): return what
        }
    }
}
