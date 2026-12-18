import Foundation

enum CaptionLanguage: String, CaseIterable, Identifiable { case pt, en, es, auto; var id: String { rawValue }
    var title: String { switch self { case .pt: return "Português"; case .en: return "Inglês"; case .es: return "Espanhol"; case .auto: return "Descobrir sozinho" } } }
enum CaptionShape: String, CaseIterable, Identifiable { case reels, wide; var id: String { rawValue }
    var title: String { self == .reels ? "Reels (linha curta)" : "Horizontal (linha longa)" }
    var lineLength: Int { self == .reels ? 26 : 42 } }

/// Legenda em .srt com o Whisper instalado no Mac: grátis e sem enviar o áudio.
enum Captioner {
    struct Word { var text: String; var start: Double; var end: Double }   // text guarda o espaço da frente
    enum Engine { case mlx(URL), cpp(URL, model: URL) }

    private static let mlxModel = "mlx-community/whisper-large-v3-turbo"
    static let missing = "Para legendar, instale o Whisper com `brew install whisper-cpp`, baixe um modelo (ggml-….bin) e escolha o arquivo nos Ajustes."

    /// O modelo escolhido nos Ajustes vale primeiro; sem escolha, o maior que já estiver no Mac.
    static func engine() -> Engine? {
        let cpp = ToolLocator.url(for: .whisper)
        let chosen = ProcessInfo.processInfo.environment["ORANGE_WHISPER_MODEL"] ?? UserDefaults.standard.string(forKey: "whisperModelPath") ?? ""
        if let cpp, !chosen.isEmpty, FileManager.default.fileExists(atPath: chosen) { return .cpp(cpp, model: URL(fileURLWithPath: chosen)) }
        if let mlx = ToolLocator.url(for: .mlxWhisper), hasMLXModel { return .mlx(mlx) }
        if let cpp, let model = installedModel() { return .cpp(cpp, model: model) }
        return nil
    }

    static var engineName: String {
        switch engine() {
        case .mlx: return "Whisper large-v3-turbo"
        case .cpp(_, let model): return model.deletingPathExtension().lastPathComponent
        case nil: return "nenhum modelo"
        }
    }

    private static var hasMLXModel: Bool {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".cache/huggingface/hub/models--" + mlxModel.replacingOccurrences(of: "/", with: "--") + "/snapshots")
        let snapshots = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return snapshots.contains { FileManager.default.fileExists(atPath: $0.appendingPathComponent("weights.safetensors").path) }
    }

    private static func installedModel() -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folders = ["Library/Application Support/Orange Circle/Models", ".cache/whisper.cpp", ".cache/whisper", ".cache/hyperframes/whisper/models"].map { home.appendingPathComponent($0) }
            + [URL(fileURLWithPath: "/opt/homebrew/share/whisper-cpp"), URL(fileURLWithPath: "/usr/local/share/whisper-cpp")]
        return folders.flatMap { (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: [.fileSizeKey])) ?? [] }
            .filter { $0.lastPathComponent.hasPrefix("ggml-") && $0.pathExtension == "bin" && !$0.lastPathComponent.contains(".en") }
            .max { size($0) < size($1) }
    }

    private static func size(_ url: URL) -> Int { (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0 }

    static func transcribe(_ source: URL, to out: URL, language: CaptionLanguage, shape: CaptionShape, progress: @escaping (Double) -> Void) async throws {
        guard let engine = engine() else { throw ConversionError.invalidOptions(missing) }
        let ffmpeg = try ToolLocator.require(.ffmpeg)
        guard await FFmpeg.info(of: source).hasAudio else { throw ConversionError.invalidOptions("Este arquivo não tem áudio para legendar.") }
        let temp = try OutputNaming.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temp) }
        let audio = temp.appendingPathComponent("fala.wav")
        let copy = try await ProcessRunner.check(ffmpeg, ["-hide_banner", "-nostdin", "-nostats", "-y", "-i", source.path, "-map", "0:a:0", "-af", "aresample=16000,aformat=channel_layouts=mono,volumedetect", "-c:a", "pcm_s16le", audio.path])
        // O limite do silêncio acompanha o volume da gravação: voz baixa não pode contar como silêncio.
        let peak = copy.stderrText.range(of: "max_volume: ").flatMap { Double(copy.stderrText[$0.upperBound...].split(separator: " ").first ?? "") } ?? 0
        let listen = try await ProcessRunner.check(ffmpeg, ["-hide_banner", "-nostdin", "-nostats", "-i", audio.path, "-af", "silencedetect=n=\(Int(min(-35, peak - 32)))dB:d=0.3", "-f", "null", "-"])
        progress(0.1)

        var words: [Word]
        switch engine {
        case .mlx(let tool):
            // Sem internet: usa só o modelo que já está no Mac. Ele chama o ffmpeg pelo PATH.
            let env = ["HF_HUB_OFFLINE": "1", "PATH": ffmpeg.deletingLastPathComponent().path + ":/usr/bin:/bin"]
            var args = [audio.path, "--model", mlxModel, "--output-format", "json", "--output-dir", temp.path, "--word-timestamps", "True", "--condition-on-previous-text", "False", "--verbose", "False"]
            if language != .auto { args += ["--language", language.rawValue] }
            try await ProcessRunner.check(tool, args, environment: env)
            words = try mlxWords(Data(contentsOf: temp.appendingPathComponent("fala.json")))
        case .cpp(let tool, let model):
            let base = temp.appendingPathComponent("palavras")
            try await ProcessRunner.check(tool, ["-m", model.path, "-l", language.rawValue, "-ml", "1", "-sow", "-osrt", "-of", base.path, "-np", "-f", audio.path])
            let text = try String(contentsOf: base.appendingPathExtension("srt"), encoding: .utf8)
            words = ((try? Subtitles.parse(text)) ?? []).map { Word(text: $0.text, start: $0.start, end: $0.end) }
        }
        words = words.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !$0.text.contains("[") }
        guard !words.isEmpty else { throw ConversionError.invalidOptions("Não ouvi nenhuma fala neste arquivo.") }
        let cues = group(snap(words, to: silences(listen.stderrText)), lineLength: shape.lineLength)
        try Subtitles.srt(cues).write(to: out, atomically: true, encoding: .utf8)
        progress(1)
    }

    static func mlxWords(_ data: Data) throws -> [Word] {
        struct Result: Decodable { struct Segment: Decodable { struct Item: Decodable { let word: String; let start: Double; let end: Double }; let words: [Item]?; let avg_logprob: Double? }; let segments: [Segment] }
        return try JSONDecoder().decode(Result.self, from: data).segments
            // Sem fala, o Whisper inventa uma expressão curta ("E aí") com confiança muito baixa.
            .filter { !(($0.avg_logprob ?? 0) < -0.9 && ($0.words ?? []).count <= 3) }
            .flatMap { $0.words ?? [] }.map { Word(text: $0.word, start: $0.start, end: $0.end) }
    }

    static func silences(_ log: String) -> [(start: Double, end: Double)] {
        var result: [(start: Double, end: Double)] = [], open: Double?
        for line in log.split(separator: "\n") {
            if let r = line.range(of: "silence_start: ") { open = Double(line[r.upperBound...].split(separator: " ").first ?? "") }
            if let r = line.range(of: "silence_end: "), let start = open, let end = Double(line[r.upperBound...].split(separator: " ").first ?? "") { result.append((start, end)); open = nil }
        }
        if let open { result.append((open, .infinity)) }
        return result
    }

    /// O Whisper adianta o começo da fala. Palavra que começa no silêncio espera a voz; a que termina nele acaba junto com a voz.
    static func snap(_ words: [Word], to silences: [(start: Double, end: Double)]) -> [Word] {
        words.map { word in
            var w = word
            if let s = silences.first(where: { $0.start <= w.start && w.start < $0.end }), s.end - w.start < 1.5 { w.start = s.end; w.end = max(w.end, s.end + 0.05) }
            if let s = silences.first(where: { $0.start < w.end && w.end <= $0.end }), s.start > w.start { w.end = s.start }
            return w
        }
    }

    /// Junta as palavras em blocos de até duas linhas. Pausa e fim de frase sempre abrem um bloco novo.
    static func group(_ words: [Word], lineLength: Int) -> [SubtitleCue] {
        var phrases: [[Word]] = []
        for word in words {
            let attached = !word.text.hasPrefix(" ") // pedaço da palavra anterior, como "-feira"
            if let last = phrases.last?.last, attached || !(last.text.last.map { ".?!…".contains($0) } ?? false) && word.start - last.end <= 0.6 {
                phrases[phrases.count - 1].append(word)
            } else { phrases.append([word]) }
        }
        var cues = phrases.flatMap { split($0, lineLength) }.map { SubtitleCue(start: $0[0].start, end: $0[$0.count - 1].end, text: wrap(text($0), lineLength) ?? text($0)) }
        // Fica uns 3 quadros depois da voz e pelo menos 0,7 s na tela, sem invadir o bloco seguinte.
        for i in cues.indices {
            let limit = i + 1 < cues.count ? cues[i + 1].start : .infinity
            cues[i].end = max(min(max(cues[i].end + 0.1, cues[i].start + 0.7), limit), cues[i].start + 0.05)
        }
        return cues
    }

    private static func text(_ words: [Word]) -> String { words.map(\.text).joined().trimmingCharacters(in: .whitespaces) }

    /// Frase que não cabe é dividida perto do meio, de preferência depois de uma vírgula: nada de bloco com uma palavra solta.
    private static func split(_ words: [Word], _ limit: Int) -> [[Word]] {
        guard wrap(text(words), limit) == nil else { return [words] }
        let cuts = words.indices.dropFirst().filter { words[$0].text.hasPrefix(" ") }
        func cost(_ i: Int) -> Int {
            let a = text(Array(words[..<i])), b = text(Array(words[i...]))
            return abs(a.count - b.count) - (a.last.map { ",;:".contains($0) } == true ? limit : 0)
        }
        guard let cut = cuts.min(by: { cost($0) < cost($1) }) else { return [words] }
        return split(Array(words[..<cut]), limit) + split(Array(words[cut...]), limit)
    }

    /// Uma linha se couber; senão duas, o mais iguais possível. nil = não cabe em duas.
    static func wrap(_ text: String, _ limit: Int) -> String? {
        if text.count <= limit { return text }
        let parts = text.split(separator: " ").map(String.init)
        var best: (longest: Int, text: String)?
        for i in 1..<max(parts.count, 1) {
            let a = parts[..<i].joined(separator: " "), b = parts[i...].joined(separator: " ")
            let longest = max(a.count, b.count)
            if longest <= limit, longest < best?.longest ?? .max { best = (longest, a + "\n" + b) }
        }
        return best?.text
    }
}
