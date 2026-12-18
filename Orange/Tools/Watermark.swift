import AppKit
import CoreImage
import Vision

enum WatermarkPosition: String, CaseIterable, Identifiable { case topLeft, topRight, center, bottomLeft, bottomRight; var id: String { rawValue }
    var title: String { switch self { case .topLeft: return "Em cima, à esquerda"; case .topRight: return "Em cima, à direita"; case .center: return "No centro"; case .bottomLeft: return "Embaixo, à esquerda"; case .bottomRight: return "Embaixo, à direita" } } }

/// Logo por cima de foto ou vídeo.
enum Watermark {
    struct Style { let logo: URL; let position: WatermarkPosition; let size: Double; let opacity: Double; let margin: Double }

    /// O logo já no tamanho e na opacidade finais. SVG e PDF são desenhados direto nesse tamanho.
    static func layer(_ style: Style, canvasWidth: Int) async throws -> CGImage {
        let width = max(8, Int(Double(canvasWidth) * style.size / 100))
        var logo = try await ImageLoader.cgImage(from: style.logo)
        let height = max(1, Int((Double(width) * Double(logo.height) / Double(logo.width)).rounded()))
        var rect = NSRect(x: 0, y: 0, width: width, height: height)
        if ["svg", "pdf"].contains(style.logo.pathExtension.lowercased()), let sharp = NSImage(contentsOf: style.logo)?.cgImage(forProposedRect: &rect, context: nil, hints: nil) { logo = sharp }
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw ConversionError.writeFailed("o logo") }
        ctx.interpolationQuality = .high
        ctx.setAlpha(style.opacity / 100)
        ctx.draw(logo, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let image = ctx.makeImage() else { throw ConversionError.writeFailed("o logo") }
        return image
    }

    /// Canto superior esquerdo do logo, contando de cima para baixo.
    static func origin(_ style: Style, canvas: (w: Int, h: Int), logo: (w: Int, h: Int)) -> (x: Int, y: Int) {
        let m = Int(Double(min(canvas.w, canvas.h)) * style.margin / 100)
        let right = canvas.w - logo.w - m, bottom = canvas.h - logo.h - m
        switch style.position {
        case .topLeft: return (m, m)
        case .topRight: return (right, m)
        case .center: return ((canvas.w - logo.w) / 2, (canvas.h - logo.h) / 2)
        case .bottomLeft: return (m, bottom)
        case .bottomRight: return (right, bottom)
        }
    }

    static func apply(to image: CGImage, _ style: Style) async throws -> CGImage {
        let logo = try await layer(style, canvasWidth: image.width)
        let at = origin(style, canvas: (image.width, image.height), logo: (logo.width, logo.height))
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw ConversionError.writeFailed("canvas") }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        ctx.draw(logo, in: CGRect(x: at.x, y: image.height - at.y - logo.height, width: logo.width, height: logo.height))
        guard let result = ctx.makeImage() else { throw ConversionError.writeFailed("a marca d'água") }
        return result
    }

    static func video(_ source: URL, to out: URL, _ style: Style, progress: @escaping (Double) -> Void) async throws {
        let ffmpeg = try ToolLocator.require(.ffmpeg)
        let temp = try OutputNaming.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: temp) }
        // O primeiro quadro já sai girado: o tamanho dele é o que a pessoa vê.
        let frame = temp.appendingPathComponent("quadro.png")
        try await ProcessRunner.check(ffmpeg, ["-hide_banner", "-nostdin", "-loglevel", "error", "-y", "-i", source.path, "-map", "0:v:0", "-frames:v", "1", frame.path])
        guard let first = ImageLoader.imageIO(frame) else { throw ConversionError.readFailed(source.lastPathComponent) }
        let logo = try await layer(style, canvasWidth: first.width)
        let logoFile = temp.appendingPathComponent("logo.png")
        try ImageIOWriter.write(logo, to: logoFile, ext: "png", quality: nil)
        let at = origin(style, canvas: (first.width, first.height), logo: (logo.width, logo.height))
        let encoder = await FFmpeg.pick(["libx264", "h264_videotoolbox"])
        var opts = ["-filter_complex", "[0:v:0][1:v]overlay=\(at.x):\(at.y),scale=trunc(iw/2)*2:trunc(ih/2)*2,format=yuv420p[v]", "-map", "[v]", "-map", "0:a?", "-c:v", encoder]
        opts += encoder == "libx264" ? ["-preset", "medium", "-crf", "18"] : ["-b:v", "16M"]
        opts += ["-c:a", "aac", "-b:a", "320k", "-movflags", "+faststart"]
        let duration = await FFmpeg.duration(of: source)
        try await FFmpeg.run(inputs: [source, logoFile], options: opts, output: out, duration: duration, progress: progress)
    }
}

/// Tira o fundo com o Vision do macOS: grátis e sem sair do Mac.
enum BackgroundRemover {
    static func remove(from image: CGImage, trim: Bool) throws -> CGImage {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        try handler.perform([request])
        guard let mask = request.results?.first, !mask.allInstances.isEmpty else {
            throw ConversionError.invalidOptions("Não achei uma pessoa ou um objeto em destaque nesta foto.")
        }
        let buffer = try mask.generateMaskedImage(ofInstances: mask.allInstances, from: handler, croppedToInstancesExtent: trim)
        let result = CIImage(cvPixelBuffer: buffer)
        guard let cut = CIContext().createCGImage(result, from: result.extent) else { throw ConversionError.writeFailed("o recorte") }
        return cut
    }
}
