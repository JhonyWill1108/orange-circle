import SwiftUI

enum CompressionMode: String, CaseIterable, Identifiable { case preset, targetSize, percentage; var id: String { rawValue }
    var title: String { switch self { case .preset: return "Nível"; case .targetSize: return "Tamanho"; case .percentage: return "Reduzir %" } } }
enum CompressionStrength: String, CaseIterable, Identifiable { case light, balanced, strong; var id: String { rawValue }
    var title: String { switch self { case .light: return "Leve"; case .balanced: return "Equilibrada"; case .strong: return "Forte" } }
    var imageQuality: Double { switch self { case .light: return 0.8; case .balanced: return 0.6; case .strong: return 0.4 } }
    var crf: Int { switch self { case .light: return 24; case .balanced: return 28; case .strong: return 33 } }
    var audioBitrate: Int { switch self { case .light: return 160; case .balanced: return 128; case .strong: return 96 } } }
enum AspectPreset: String, CaseIterable, Identifiable { case original, square, r4x3, r3x2, r16x9, r9x16, custom; var id: String { rawValue }
    var title: String { switch self { case .original: return "Original"; case .square: return "1:1"; case .r4x3: return "4:3"; case .r3x2: return "3:2"; case .r16x9: return "16:9"; case .r9x16: return "9:16"; case .custom: return "Personalizada" } }
    var ratio: CGFloat? { switch self { case .original, .custom: return nil; case .square: return 1; case .r4x3: return 4/3; case .r3x2: return 3/2; case .r16x9: return 16/9; case .r9x16: return 9/16 } } }
enum RedactionKind: String, CaseIterable, Identifiable { case faces, text, both; var id: String { rawValue }; var title: String { switch self { case .faces: return "Rostos"; case .text: return "Texto"; case .both: return "Ambos" } } }
enum RedactionStyle: String, CaseIterable, Identifiable { case solid, blur; var id: String { rawValue }; var title: String { self == .solid ? "Sólido" : "Desfoque" } }
enum SplitMode: String, CaseIterable, Identifiable { case separateFiles, everyPage; var id: String { rawValue } }
enum ChannelLayout: String, CaseIterable, Identifiable { case mono, stereo; var id: String { rawValue }; var title: String { self == .mono ? "Mono" : "Estéreo" } }

/// All adjustable settings for every tool, edited in `ToolOptionsView`.
final class ToolOptions: ObservableObject {
    // Compress
    @Published var compressionMode: CompressionMode = .preset
    @Published var strength: CompressionStrength = .balanced
    @Published var targetSizeKB: Int = 500
    @Published var reductionPercent: Int = 50
    @Published var maxDimension: Int = 0          // 0 = keep
    // Redes
    @Published var socialFormat: SocialFormat = .vertical
    @Published var socialFit: SocialFit = .fill
    @Published var socialNormalize = true
    // Folha de capturas
    @Published var sheetColumns = 4
    @Published var sheetInterval: Double = 5
    // Sem fundo
    @Published var cutoutTrim = false
    // Marca d'água
    @Published var watermarkPath = ""
    @Published var watermarkPosition: WatermarkPosition = .bottomRight
    @Published var watermarkSize: Double = 18
    @Published var watermarkOpacity: Double = 80
    @Published var watermarkMargin: Double = 4
    // Proxy e LUT
    @Published var proxySize: ProxySize = .half
    @Published var proxyCodec: ProxyCodec = .prores
    @Published var lutPath = ""                    // não é lembrada: o próximo proxy viraria prévia sem a pessoa notar
    var proxyBesideSource = false
    // Legenda
    @Published var captionLanguage: CaptionLanguage = .pt
    @Published var captionShape: CaptionShape = .reels
    // Metadata
    @Published var removeMetadata = true
    @Published var metaTitle = ""
    @Published var metaAuthor = ""
    @Published var metaCopyright = ""
    @Published var metaKeywords = ""
    // Edit
    @Published var exposure: Double = 0
    @Published var brightness: Double = 0
    @Published var contrast: Double = 1
    @Published var saturation: Double = 1
    @Published var sharpness: Double = 0
    // Background
    @Published var backgroundColor: Color = .white
    @Published var padding: Double = 48
    @Published var cornerRadius: Double = 24
    @Published var aspect: AspectPreset = .original
    // Crop
    @Published var cropAspect: AspectPreset = .square
    @Published var cropX: Int = 0
    @Published var cropY: Int = 0
    @Published var cropWidth: Int = 0
    @Published var cropHeight: Int = 0
    // Redact
    @Published var redactionKind: RedactionKind = .faces
    @Published var redactionStyle: RedactionStyle = .solid
    // Trim / split / speed / snapshot
    @Published var startTime: Double = 0
    @Published var endTime: Double = 0
    @Published var splitPoints: String = ""
    @Published var pageRanges: String = ""
    @Published var speed: Double = 1.5
    @Published var snapshotTime: Double = 0
    // Audio
    @Published var loudness: Double = -14
    @Published var channels: ChannelLayout = .stereo
    // Rotate
    @Published var rotation: Int = 90
    // Collage
    @Published var columns: Int = 2
    @Published var spacing: Double = 12
    @Published var collageBackground: Color = .white
    @Published var collageCornerRadius: Double = 12
    // Merge
    @Published var mergeSorted = true

    // MARK: Lembrar os últimos ajustes

    private static let defaultsKey = "toolOptions"

    /// Só o que faz sentido repetir. Tempos, páginas, recorte em pixels, título e palavras-chave
    /// são de cada arquivo e voltam sempre vazios.
    var saved: [String: Any] {
        get {
            ["compressionMode": compressionMode.rawValue, "strength": strength.rawValue, "targetSizeKB": targetSizeKB,
             "reductionPercent": reductionPercent, "maxDimension": maxDimension,
             "socialFormat": socialFormat.rawValue, "socialFit": socialFit.rawValue, "socialNormalize": socialNormalize,
             "sheetColumns": sheetColumns, "sheetInterval": sheetInterval, "cutoutTrim": cutoutTrim,
             "watermarkPath": watermarkPath, "watermarkPosition": watermarkPosition.rawValue, "watermarkSize": watermarkSize,
             "watermarkOpacity": watermarkOpacity, "watermarkMargin": watermarkMargin,
             "proxySize": proxySize.rawValue, "proxyCodec": proxyCodec.rawValue, "lutPath": lutPath,
             "captionLanguage": captionLanguage.rawValue, "captionShape": captionShape.rawValue,
             "removeMetadata": removeMetadata, "metaAuthor": metaAuthor, "metaCopyright": metaCopyright,
             "exposure": exposure, "brightness": brightness, "contrast": contrast, "saturation": saturation, "sharpness": sharpness,
             "backgroundColor": Self.components(backgroundColor), "padding": padding, "cornerRadius": cornerRadius, "aspect": aspect.rawValue,
             "cropAspect": cropAspect.rawValue, "redactionKind": redactionKind.rawValue, "redactionStyle": redactionStyle.rawValue,
             "speed": speed, "loudness": loudness, "channels": channels.rawValue, "rotation": rotation,
             "columns": columns, "spacing": spacing, "collageBackground": Self.components(collageBackground),
             "collageCornerRadius": collageCornerRadius, "mergeSorted": mergeSorted]
        }
        set {
            func put<T>(_ key: String, _ path: ReferenceWritableKeyPath<ToolOptions, T>) { if let v = newValue[key] as? T { self[keyPath: path] = v } }
            func put<T: RawRepresentable>(_ key: String, choice path: ReferenceWritableKeyPath<ToolOptions, T>) where T.RawValue == String {
                if let raw = newValue[key] as? String, let v = T(rawValue: raw) { self[keyPath: path] = v }
            }
            func put(_ key: String, color path: ReferenceWritableKeyPath<ToolOptions, Color>) {
                if let c = newValue[key] as? [Double], c.count == 4 { self[keyPath: path] = Color(.sRGB, red: c[0], green: c[1], blue: c[2], opacity: c[3]) }
            }
            put("compressionMode", choice: \.compressionMode); put("strength", choice: \.strength); put("targetSizeKB", \.targetSizeKB)
            put("reductionPercent", \.reductionPercent); put("maxDimension", \.maxDimension)
            put("socialFormat", choice: \.socialFormat); put("socialFit", choice: \.socialFit); put("socialNormalize", \.socialNormalize)
            put("sheetColumns", \.sheetColumns); put("sheetInterval", \.sheetInterval); put("cutoutTrim", \.cutoutTrim)
            put("watermarkPath", \.watermarkPath); put("watermarkPosition", choice: \.watermarkPosition); put("watermarkSize", \.watermarkSize)
            put("watermarkOpacity", \.watermarkOpacity); put("watermarkMargin", \.watermarkMargin)
            put("proxySize", choice: \.proxySize); put("proxyCodec", choice: \.proxyCodec); put("lutPath", \.lutPath)
            put("captionLanguage", choice: \.captionLanguage); put("captionShape", choice: \.captionShape)
            put("removeMetadata", \.removeMetadata); put("metaAuthor", \.metaAuthor); put("metaCopyright", \.metaCopyright)
            put("exposure", \.exposure); put("brightness", \.brightness); put("contrast", \.contrast); put("saturation", \.saturation); put("sharpness", \.sharpness)
            put("backgroundColor", color: \.backgroundColor); put("padding", \.padding); put("cornerRadius", \.cornerRadius); put("aspect", choice: \.aspect)
            put("cropAspect", choice: \.cropAspect); put("redactionKind", choice: \.redactionKind); put("redactionStyle", choice: \.redactionStyle)
            put("speed", \.speed); put("loudness", \.loudness); put("channels", choice: \.channels); put("rotation", \.rotation)
            put("columns", \.columns); put("spacing", \.spacing); put("collageBackground", color: \.collageBackground)
            put("collageCornerRadius", \.collageCornerRadius); put("mergeSorted", \.mergeSorted)
        }
    }

    func remember(in defaults: UserDefaults = .standard) { defaults.set(saved.filter { $0.key != "lutPath" }, forKey: Self.defaultsKey) }
    func recall(from defaults: UserDefaults = .standard) { saved = defaults.dictionary(forKey: Self.defaultsKey) ?? [:] }
    func reset() { saved = ToolOptions().saved }

    private static func components(_ color: Color) -> [Double] {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .white
        return [c.redComponent, c.greenComponent, c.blueComponent, c.alphaComponent].map(Double.init)
    }
}
