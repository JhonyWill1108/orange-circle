import Foundation

/// An advanced file tool (Command wheel). Availability depends on the
/// category of the dragged selection and on how many files were dragged.
struct FileTool: Hashable, Identifiable {
    enum Multiplicity { case single, any, multipleRequired }
    let id: String
    let name: String
    let symbol: String
    let categories: Set<FileCategory>
    let multiplicity: Multiplicity
    let summary: String
}

enum Tools {
    static let compress = FileTool(id: "compress", name: "COMPRIMIR", symbol: "arrow.down.right.and.arrow.up.left", categories: [.image, .video, .audio, .pdf], multiplicity: .any, summary: "Escolha o tamanho final, a qualidade ou um nível pronto.")
    static let social = FileTool(id: "social", name: "REDES", symbol: "iphone", categories: [.video], multiplicity: .any, summary: "Formato, volume e qualidade no padrão das redes, já conferidos.")
    static let metadata = FileTool(id: "metadata", name: "METADADOS", symbol: "tag", categories: [.image, .video, .audio, .pdf], multiplicity: .any, summary: "Edite título, autor e direitos, ou remova todos os metadados.")
    static let edit = FileTool(id: "edit", name: "AJUSTAR", symbol: "slider.horizontal.3", categories: [.image], multiplicity: .any, summary: "Ajuste exposição, contraste, saturação e nitidez.")
    static let addBackground = FileTool(id: "background", name: "FUNDO", symbol: "rectangle.inset.filled", categories: [.image], multiplicity: .any, summary: "Coloque a foto sobre uma cor, com margem, proporção e cantos.")
    static let crop = FileTool(id: "crop", name: "RECORTAR", symbol: "crop", categories: [.image, .video], multiplicity: .any, summary: "Recorte por proporção ou por pixels exatos.")
    static let redact = FileTool(id: "redact", name: "OCULTAR", symbol: "eye.slash", categories: [.image], multiplicity: .single, summary: "Encontre rostos ou textos e cubra com cor sólida ou desfoque.")
    static let createPDF = FileTool(id: "createpdf", name: "CRIAR PDF", symbol: "doc.on.doc", categories: [.image], multiplicity: .multipleRequired, summary: "Junte as imagens num PDF, uma por página.")
    static let collage = FileTool(id: "collage", name: "COLAGEM", symbol: "square.grid.2x2", categories: [.image], multiplicity: .multipleRequired, summary: "Junte as imagens numa grade.")
    static let trim = FileTool(id: "trim", name: "APARAR", symbol: "scissors", categories: [.video, .audio], multiplicity: .single, summary: "Mantenha só o trecho escolhido.")
    static let split = FileTool(id: "split", name: "DIVIDIR", symbol: "rectangle.split.2x1", categories: [.video, .audio, .pdf], multiplicity: .single, summary: "Divida por tempo ou por páginas.")
    static let merge = FileTool(id: "merge", name: "JUNTAR", symbol: "rectangle.stack", categories: [.video, .audio, .pdf], multiplicity: .multipleRequired, summary: "Junte os arquivos em um só.")
    static let snapshot = FileTool(id: "snapshot", name: "QUADRO", symbol: "camera", categories: [.video], multiplicity: .single, summary: "Exporte um quadro em PNG.")
    static let speed = FileTool(id: "speed", name: "VELOCIDADE", symbol: "gauge.with.needle", categories: [.video, .audio], multiplicity: .any, summary: "Acelere ou desacelere.")
    static let normalize = FileTool(id: "normalize", name: "NORMALIZAR", symbol: "waveform.path", categories: [.audio], multiplicity: .any, summary: "Ajuste o volume para um nível-alvo.")
    static let channels = FileTool(id: "channels", name: "CANAIS", symbol: "speaker.wave.2", categories: [.audio, .video], multiplicity: .any, summary: "Converta para mono ou estéreo.")
    static let rotate = FileTool(id: "rotate", name: "GIRAR", symbol: "rotate.right", categories: [.image, .pdf], multiplicity: .any, summary: "Gire de 90 em 90 graus.")
    static let mute = FileTool(id: "mute", name: "SEM SOM", symbol: "speaker.slash", categories: [.video], multiplicity: .any, summary: "Remova a faixa de áudio.")

    static let cutout = FileTool(id: "cutout", name: "SEM FUNDO", symbol: "person.and.background.dotted", categories: [.image], multiplicity: .any, summary: "Tire o fundo e salve em PNG transparente, sem sair do Mac.")
    static let watermark = FileTool(id: "watermark", name: "MARCA", symbol: "seal", categories: [.image, .video], multiplicity: .any, summary: "Coloque o seu logo por cima da foto ou do vídeo.")
    static let sheet = FileTool(id: "sheet", name: "CAPTURAS", symbol: "rectangle.grid.3x2", categories: [.video], multiplicity: .any, summary: "Veja o take inteiro numa imagem, com o tempo de cada quadro.")
    static let proxy = FileTool(id: "proxy", name: "PROXY", symbol: "film.stack", categories: [.video], multiplicity: .any, summary: "Cópia leve para editar ou prévia com LUT.")
    static let captions = FileTool(id: "captions", name: "LEGENDA", symbol: "captions.bubble", categories: [.video, .audio], multiplicity: .any, summary: "Transforme a fala em legenda .srt, sem sair do Mac.")

    // Ferramenta nova entra no fim: as teclas 1 a 9 das outras não mudam.
    static let all: [FileTool] = [compress, social, metadata, edit, addBackground, crop, redact, createPDF, collage, trim, split, merge, snapshot, speed, normalize, channels, rotate, mute, cutout, watermark, sheet, proxy, captions]

    static func tools(for urls: [URL]) -> [FileTool] {
        let categories = Set(urls.map(FormatCatalog.category(of:)))
        guard categories.count == 1, let category = categories.first else { return [] }
        return all.filter { tool in
            guard tool.categories.contains(category) else { return false }
            switch tool.multiplicity {
            case .single: return urls.count == 1
            case .any: return true
            case .multipleRequired: return urls.count >= 2
            }
        }
    }
}
