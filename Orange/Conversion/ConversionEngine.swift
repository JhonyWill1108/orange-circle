import Foundation
import AppKit

protocol Converter {
    func supports(source: URL, category: FileCategory, target: FileFormat) -> Bool
    func convert(source: URL, target: FileFormat, outputDirectory: URL, progress: @escaping (Double) -> Void) async throws -> [URL]
}

/// Routes each dragged file to the first converter that supports the target
/// and reports to the operation center.
@MainActor
final class ConversionEngine {
    static let shared = ConversionEngine()

    let converters: [Converter] = [
        ImageConverter(), MediaConverter(), PDFConverter(), DocumentConverter(), SpreadsheetConverter(),
        SubtitleConverter(), ArchiveConverter(), OfficeConverter(),
    ]

    func converter(for source: URL, target: FileFormat) -> Converter? {
        let category = FormatCatalog.category(of: source)
        return converters.first { $0.supports(source: source, category: category, target: target) }
    }

    func convert(_ files: [URL], to target: FileFormat) {
        guard let first = files.first, let directory = OutputNaming.outputDirectory(for: first) else { return }
        let jobs: [(UUID, URL, Converter)] = files.compactMap { file in
            let title = target.ext.isEmpty ? "Extrair \(file.lastPathComponent)" : "\(file.lastPathComponent) → \(target.name)"
            let id = OperationCenter.shared.start(title)
            guard let converter = converter(for: file, target: target) else {
                OperationCenter.shared.fail(id, ConversionError.unsupported("\(file.pathExtension.uppercased()) para \(target.name)"))
                return nil
            }
            return (id, file, converter)
        }
        // Um arquivo por vez: um lote de vídeos não trava o Mac e dois resultados
        // com o mesmo nome não disputam o mesmo arquivo.
        Task.detached(priority: .userInitiated) {
            for (id, file, converter) in jobs {
                // Cada arquivo tem a sua tarefa: cancelar um não para o resto do lote.
                let work = Task {
                    try await converter.convert(source: file, target: target, outputDirectory: directory) { value in
                        Task { @MainActor in OperationCenter.shared.progress(id, value) }
                    }
                }
                await MainActor.run { OperationCenter.shared.onCancel(id) { work.cancel() } }
                do {
                    let outputs = try await work.value
                    await MainActor.run { OperationCenter.shared.finish(id, outputs: outputs) }
                } catch {
                    await MainActor.run { OperationCenter.shared.fail(id, error) }
                }
            }
        }
    }
}
