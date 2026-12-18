import AppKit

/// Folha de capturas: quadros do vídeo numa imagem só, cada um com o seu tempo.
enum ContactSheet {
    static let maxFrames = 60

    /// Intervalo real: aperta em vídeo curto (uma linha cheia) e abre em vídeo longo (até 60 quadros).
    static func times(duration: Double, interval: Double, columns: Int) -> [Double] {
        guard duration > 0 else { return [0] }
        let step = max(min(max(interval, 0.2), duration / Double(columns)), duration / Double(maxFrames))
        return (0..<max(1, Int((duration / step - 0.001).rounded(.up)))).map { Double($0) * step }
    }

    static func label(_ seconds: Double, precise: Bool) -> String {
        let total = Int(seconds)
        let base = total >= 3600 ? String(format: "%d:%02d:%02d", total / 3600, total % 3600 / 60, total % 60) : String(format: "%d:%02d", total / 60, total % 60)
        return precise ? base + String(format: ",%d", Int(seconds * 10) % 10) : base
    }

    static func make(_ source: URL, to out: URL, columns: Int, interval: Double, progress: @escaping (Double) -> Void) async throws {
        let ffmpeg = try ToolLocator.require(.ffmpeg)
        let info = await FFmpeg.info(of: source)
        guard info.hasVideo else { throw ConversionError.invalidOptions("Este arquivo não tem vídeo.") }
        let fps = await SocialVideo.frameRate(of: source)
        let times = times(duration: info.duration, interval: interval, columns: columns)
        let temp = try OutputNaming.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temp) }

        // Pula direto para cada tempo: não decodifica o vídeo inteiro. Quatro por vez.
        var frames: [Int: CGImage] = [:]
        try await withThrowingTaskGroup(of: (Int, CGImage?).self) { group in
            func add(_ i: Int) {
                group.addTask {
                    let file = temp.appendingPathComponent("\(i).jpg")
                    let args = ["-hide_banner", "-nostdin", "-loglevel", "error", "-y", "-ss", String(format: "%.3f", times[i]), "-i", source.path, "-map", "0:v:0", "-frames:v", "1", "-vf", "scale='if(gt(iw,ih),480,300)':-2", "-q:v", "3", file.path]
                    _ = try await ProcessRunner.run(ffmpeg, args)
                    try Task.checkCancellation()
                    return (i, ImageLoader.imageIO(file))
                }
            }
            var next = 0
            while next < min(4, times.count) { add(next); next += 1 }
            var done = 0
            for try await (i, image) in group {
                frames[i] = image
                done += 1
                progress(0.95 * Double(done) / Double(times.count))
                if next < times.count { add(next); next += 1 }
            }
        }
        let cells = times.indices.compactMap { i in frames[i].map { (times[i], $0) } }
        guard let first = cells.first?.1 else { throw ConversionError.readFailed(source.lastPathComponent) }

        let cols = min(columns, cells.count), rows = (cells.count + cols - 1) / cols
        let turned = (first.width > first.height) != (info.width > info.height) // gravado em pé: o ffprobe informa deitado
        let gap = 10, header = 64, w = first.width, h = first.height
        let width = cols * w + (cols + 1) * gap, height = header + rows * (h + gap)
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw ConversionError.writeFailed("a folha não foi criada") }
        ctx.setFillColor(CGColor(red: 0.04, green: 0.10, blue: 0.13, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        defer { NSGraphicsContext.current = previous }

        let style = NSMutableParagraphStyle(); style.lineBreakMode = .byTruncatingMiddle
        let rate = String(format: fps == fps.rounded() ? "%.0f" : "%.2f", fps).replacingOccurrences(of: ".", with: ",")
        let title = NSMutableAttributedString(string: source.lastPathComponent, attributes: [.font: NSFont.systemFont(ofSize: 20, weight: .bold), .foregroundColor: NSColor.white, .paragraphStyle: style])
        title.append(NSAttributedString(string: "   \(label(info.duration, precise: false)) · \(turned ? info.height : info.width)x\(turned ? info.width : info.height) · \(rate) fps", attributes: [.font: NSFont.systemFont(ofSize: 16), .foregroundColor: NSColor(white: 1, alpha: 0.65), .paragraphStyle: style]))
        title.draw(in: NSRect(x: gap + 4, y: height - header + 14, width: width - 2 * gap - 8, height: 30))

        let precise = times.count > 1 && times[1] < 1.95
        for (i, cell) in cells.enumerated() {
            let x = gap + (i % cols) * (w + gap), y = height - header - (i / cols + 1) * (h + gap) + gap
            ctx.draw(cell.1, in: CGRect(x: x, y: y, width: w, height: h))
            let text = NSAttributedString(string: label(cell.0, precise: precise), attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 17, weight: .semibold), .foregroundColor: NSColor.white])
            let size = text.size()
            ctx.setFillColor(CGColor(gray: 0, alpha: 0.65))
            ctx.fill(CGRect(x: CGFloat(x), y: CGFloat(y), width: size.width + 16, height: size.height + 8))
            text.draw(at: NSPoint(x: x + 8, y: y + 4))
        }
        guard let image = ctx.makeImage() else { throw ConversionError.writeFailed("a folha não foi criada") }
        try ImageIOWriter.write(image, to: out, ext: "jpg", quality: 0.88)
        progress(1)
    }
}
