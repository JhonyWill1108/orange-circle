import Foundation

enum ProxySize: String, CaseIterable, Identifiable { case half, quarter, full; var id: String { rawValue }
    var title: String { switch self { case .half: return "Metade"; case .quarter: return "Um quarto"; case .full: return "Original" } }
    var divisor: Int { switch self { case .half: return 2; case .quarter: return 4; case .full: return 1 } } }
enum ProxyCodec: String, CaseIterable, Identifiable { case prores, h264; var id: String { rawValue }
    var title: String { self == .prores ? "ProRes Proxy" : "H.264 (menor)" } }

/// Cópia leve para editar ou, com LUT, uma prévia já com cor.
enum ProxyVideo {
    static func make(_ source: URL, to out: URL, size: ProxySize, codec: ProxyCodec, lut: URL?, progress: @escaping (Double) -> Void) async throws {
        // O chip da Apple faz ProRes umas 4 vezes mais rápido. Mac sem esse recurso cai no método comum.
        if codec == .prores, await FFmpeg.hasEncoder("prores_videotoolbox") {
            do { return try await encode(source, to: out, size: size, codec: codec, lut: lut, hardware: true, progress: progress) } catch { try Task.checkCancellation() }
        }
        try await encode(source, to: out, size: size, codec: codec, lut: lut, hardware: false, progress: progress)
    }

    private static func encode(_ source: URL, to out: URL, size: ProxySize, codec: ProxyCodec, lut: URL?, hardware: Bool, progress: @escaping (Double) -> Void) async throws {
        let info = await FFmpeg.info(of: source)
        guard info.hasVideo else { throw ConversionError.invalidOptions("Este arquivo não tem vídeo.") }
        let temp = try OutputNaming.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temp) }
        let pixel = codec == .h264 ? "yuv420p" : hardware ? "p210le" : "yuv422p10le"
        var filters = ["scale=trunc(iw/\(size.divisor)/2)*2:trunc(ih/\(size.divisor)/2)*2"]
        var color: [String] = []
        if let lut {
            guard FileManager.default.fileExists(atPath: lut.path) else { throw ConversionError.invalidOptions("Não achei o arquivo da LUT: \(lut.lastPathComponent).") }
            // Nome simples: caminho com espaço, vírgula ou aspas quebra o filtro do ffmpeg.
            let safe = temp.appendingPathComponent("look.cube")
            try FileManager.default.copyItem(at: lut, to: safe)
            let matrix = await SocialVideo.probe(source, "color_space").hasPrefix("bt2020") ? "bt2020" : "bt709"
            filters[0] += ":in_color_matrix=\(matrix)"
            filters += ["format=gbrp10le", "lut3d=file=\(safe.path)", "scale=out_color_matrix=bt709:out_range=tv"]
            color = ["-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709"]
        }
        filters.append("format=\(pixel)")
        var opts = ["-map", "0:v:0", "-map", "0:a?", "-vf", filters.joined(separator: ","), "-fps_mode", "passthrough"]
        if codec == .prores {
            opts += hardware ? ["-c:v", "prores_videotoolbox", "-profile:v", "proxy"] : ["-c:v", "prores_ks", "-profile:v", "0", "-vendor", "apl0"]
        } else {
            let encoder = await FFmpeg.pick(["libx264", "h264_videotoolbox"])
            opts += ["-c:v", encoder] + (encoder == "libx264" ? ["-preset", "veryfast", "-crf", "20", "-g", "15"] : ["-b:v", "12M", "-g", "15"])
        }
        opts += color + ["-c:a", "pcm_s16le"]
        // O timecode precisa ser o mesmo para o Resolve casar o proxy com o original.
        if let timecode = await timecode(of: source) { opts += ["-timecode", timecode] }
        try await FFmpeg.run(inputs: [source], options: opts, output: out, duration: info.duration, progress: progress)
    }

    static func timecode(of url: URL) async -> String? {
        guard let ffprobe = ToolLocator.url(for: .ffprobe),
              let result = try? await ProcessRunner.run(ffprobe, ["-v", "error", "-show_entries", "stream_tags=timecode:format_tags=timecode", "-of", "default=noprint_wrappers=1:nokey=1", url.path]) else { return nil }
        return result.stdoutText.split(separator: "\n").map(String.init).first { $0.range(of: #"^\d\d:\d\d:\d\d[:;]\d\d$"#, options: .regularExpression) != nil }
    }
}
