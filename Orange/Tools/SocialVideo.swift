import Foundation

enum SocialFormat: String, CaseIterable, Identifiable { case vertical, feed, horizontal; var id: String { rawValue }
    var title: String { switch self { case .vertical: return "Reels 9:16"; case .feed: return "Feed 4:5"; case .horizontal: return "YouTube 16:9" } }
    var suffix: String { switch self { case .vertical: return "9x16"; case .feed: return "4x5"; case .horizontal: return "16x9" } }
    var size: (width: Int, height: Int) { switch self { case .vertical: return (1080, 1920); case .feed: return (1080, 1350); case .horizontal: return (1920, 1080) } } }
enum SocialFit: String, CaseIterable, Identifiable { case fill, blur, bars; var id: String { rawValue }
    var title: String { switch self { case .fill: return "Preencher (corta as bordas)"; case .blur: return "Inteiro, com fundo desfocado"; case .bars: return "Inteiro, com faixas pretas" } } }

/// "Pronto para redes": formato, volume e taxa de bits no padrão das redes, com conferência do arquivo pronto.
enum SocialVideo {
    static let targetLUFS = -14.0
    static let maxPeak = -1.0

    static func convert(_ source: URL, to out: URL, format: SocialFormat, fit: SocialFit, normalize: Bool, progress: @escaping (Double) -> Void) async throws {
        let info = await FFmpeg.info(of: source)
        guard info.hasVideo else { throw ConversionError.invalidOptions("Este arquivo não tem vídeo.") }
        let (w, h) = format.size
        let rate = standardRate(await frameRate(of: source))
        let cover = "scale=\(w):\(h):force_original_aspect_ratio=increase,crop=\(w):\(h)"
        let contain = "scale=\(w):\(h):force_original_aspect_ratio=decrease:force_divisible_by=2"
        let end = "setsar=1,fps=\(rate.text),format=yuv420p[v]"
        let graph: String
        switch fit {
        case .fill: graph = "[0:v:0]\(cover),\(end)"
        case .bars: graph = "[0:v:0]\(contain),pad=\(w):\(h):(ow-iw)/2:(oh-ih)/2:black,\(end)"
        case .blur: graph = "[0:v:0]split[a][b];[a]\(cover),gblur=sigma=40[bg];[b]\(contain)[fg];[bg][fg]overlay=(W-w)/2:(H-h)/2,\(end)"
        }

        let encoder = await FFmpeg.pick(["libx264", "h264_videotoolbox"])
        // Um pouco acima do mínimo do YouTube para 1080p (8 Mbps até 30 fps, 12 Mbps acima).
        let mbps = rate.value > 31 ? 14 : 10
        var opts = ["-filter_complex", graph, "-map", "[v]", "-c:v", encoder, "-profile:v", "high", "-b:v", "\(mbps)M", "-maxrate", "\(mbps * 3 / 2)M", "-bufsize", "\(mbps * 2)M"]
        if encoder == "libx264" { opts += ["-preset", "medium"] }
        if info.hasAudio {
            opts += ["-map", "0:a:0"]
            if normalize, let filter = try await loudnessFilter(source) { opts += ["-af", filter] }
            opts += ["-c:a", "aac", "-b:a", "320k", "-ar", "48000", "-ac", "2"]
        }
        opts += ["-movflags", "+faststart"]
        try await FFmpeg.run(inputs: [source], options: opts, output: out, duration: info.duration, progress: progress)
    }

    /// Duas passagens: mede o arquivo inteiro antes, para o ganho ser constante sempre que der.
    private static func loudnessFilter(_ source: URL) async throws -> String? {
        let base = "loudnorm=I=\(targetLUFS):TP=-1.5:LRA=11"
        let result = try await ProcessRunner.check(try ToolLocator.require(.ffmpeg), ["-hide_banner", "-nostdin", "-nostats", "-i", source.path, "-map", "0:a:0", "-af", base + ":print_format=json", "-f", "null", "-"])
        let text = result.stderrText
        guard let open = text.range(of: "{", options: .backwards), let close = text.range(of: "}", options: .backwards), open.lowerBound < close.lowerBound,
              let json = try? JSONSerialization.jsonObject(with: Data(text[open.lowerBound..<close.upperBound].utf8)) as? [String: String],
              let i = json["input_i"], let tp = json["input_tp"], let lra = json["input_lra"], let thresh = json["input_thresh"], let offset = json["target_offset"] else {
            throw ConversionError.readFailed("volume")
        }
        // Faixa em silêncio mede -inf: não há o que ajustar.
        guard let value = Double(i), value.isFinite, value > -70 else { return nil }
        return base + ":measured_I=\(i):measured_TP=\(tp):measured_LRA=\(lra):measured_thresh=\(thresh):offset=\(offset):linear=true"
    }

    // MARK: Conferência

    /// Mede o arquivo pronto e devolve a ficha em uma linha. Começa com "Atenção" se algo sair do padrão.
    static func report(_ output: URL, source: URL, format: SocialFormat, normalize: Bool) async -> String {
        let info = await FFmpeg.info(of: output)
        let fps = await frameRate(of: output)
        var problems: [String] = []
        var facts = ["\(info.width)x\(info.height)", "\(number(fps, digits: fps == fps.rounded() ? 0 : 2)) fps"]
        if info.width != format.size.width || info.height != format.size.height { problems.append("tamanho errado") }
        if info.hasAudio {
            if let sound = await loudness(of: output) {
                facts += ["\(number(sound.lufs)) LUFS", "pico \(number(sound.peak))"]
                if normalize {
                    if abs(sound.lufs - targetLUFS) > 1 { problems.append("volume fora de −14") }
                    if sound.peak > maxPeak { problems.append("pico alto") }
                }
            } else { facts.append("áudio em silêncio") }
        } else { facts.append("sem áudio") }
        if await isHDR(source) { problems.append("original em HDR, confira a cor") }
        let line = facts.joined(separator: " · ")
        return problems.isEmpty ? line : "Atenção: \(problems.joined(separator: ", ")) · \(line)"
    }

    static func loudness(of url: URL) async -> (lufs: Double, peak: Double)? {
        guard let ffmpeg = ToolLocator.url(for: .ffmpeg),
              let result = try? await ProcessRunner.run(ffmpeg, ["-hide_banner", "-nostdin", "-nostats", "-i", url.path, "-map", "0:a:0", "-af", "ebur128=peak=true:framelog=quiet", "-f", "null", "-"]),
              let summary = result.stderrText.range(of: "Summary:", options: .backwards) else { return nil }
        func value(_ label: String) -> Double? {
            for line in result.stderrText[summary.upperBound...].split(separator: "\n") {
                let parts = line.split(separator: " ")
                if parts.count >= 2, parts[0] == label { return Double(parts[1]) }
            }
            return nil
        }
        guard let lufs = value("I:"), let peak = value("Peak:"), lufs.isFinite, peak.isFinite, lufs > -70 else { return nil }
        return (lufs, peak)
    }

    private static func probe(_ url: URL, _ entry: String) async -> String {
        guard let ffprobe = ToolLocator.url(for: .ffprobe),
              let result = try? await ProcessRunner.run(ffprobe, ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=\(entry)", "-of", "default=noprint_wrappers=1:nokey=1", url.path]) else { return "" }
        return result.stdoutText.split(separator: "\n").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
    }

    private static func isHDR(_ url: URL) async -> Bool { ["arib-std-b67", "smpte2084"].contains(await probe(url, "color_transfer")) }

    static func frameRate(of url: URL) async -> Double {
        let parts = await probe(url, "avg_frame_rate").split(separator: "/").compactMap { Double($0) }
        guard parts.count == 2, parts[0] > 0, parts[1] > 0 else { return 30 }
        return parts[0] / parts[1]
    }

    /// Celular grava com fps variável (29,87, por exemplo): a saída vai para a taxa padrão mais próxima, até 60.
    static func standardRate(_ fps: Double) -> (text: String, value: Double) {
        let rates: [(text: String, value: Double)] = [("24000/1001", 24000.0 / 1001), ("24", 24), ("25", 25), ("30000/1001", 30000.0 / 1001), ("30", 30), ("48", 48), ("50", 50), ("60000/1001", 60000.0 / 1001), ("60", 60)]
        return rates.min { abs($0.value - fps) < abs($1.value - fps) }!
    }

    private static func number(_ value: Double, digits: Int = 1) -> String {
        String(format: "%.\(digits)f", value).replacingOccurrences(of: ".", with: ",").replacingOccurrences(of: "-", with: "−")
    }
}
