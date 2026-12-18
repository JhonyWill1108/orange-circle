import Foundation
import SwiftUI
import AppKit

/// Headless mode used by the test script and handy for scripting:
///   "Orange Circle.app/Contents/MacOS/OrangeCircle" --convert <file> <ext> [outputDir]
///   "Orange Circle.app/Contents/MacOS/OrangeCircle" --tool <toolId> <file...> [--out dir] [--set ajuste=valor]
///   "Orange Circle.app/Contents/MacOS/OrangeCircle" --check-windows   (abre a janela de cada ferramenta e mede)
///   "Orange Circle.app/Contents/MacOS/OrangeCircle" --check-update [versão]   (compara com a última do GitHub)
/// Prints the produced paths, one per line, and exits non-zero on failure.
enum CommandLineMode {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard args.count >= 2, ["--convert", "--tool", "--list", "--check-windows", "--check-update"].contains(args[1]) else { return false }
        if args[1] == "--check-windows" { MainActor.assumeIsolated { checkWindows() } }
        if args[1] == "--list" {
            for category in FileCategory.allCases {
                print("\(category.rawValue): \(FormatCatalog.targets(for: category).map { $0.ext.isEmpty ? "extract" : $0.ext }.joined(separator: " "))")
            }
            exit(0)
        }
        // The main thread must keep servicing the main actor (settings, option
        // snapshots), so run the work in a task and park main in dispatchMain().
        Task.detached {
            var status: Int32 = 0
            do {
                if args[1] == "--check-update" {
                    let mine = args.count >= 3 ? args[2] : await Brand.version, release = try await UpdateChecker.latest()
                    print(UpdateChecker.isNewer(release.version, than: mine) ? "saiu a \(release.version): \(release.html_url)" : "\(mine) está em dia (última: \(release.version))")
                } else if args[1] == "--convert" {
                    guard args.count >= 4 else { throw ConversionError.invalidOptions("usage: --convert <file> <ext> [outputDir]") }
                    let source = URL(fileURLWithPath: args[2])
                    let ext = args[3].lowercased() == "extract" ? "" : args[3].lowercased()
                    let directory = args.count >= 5 ? URL(fileURLWithPath: args[4]) : source.deletingLastPathComponent()
                    let category = FormatCatalog.category(of: source)
                    let all = FormatCatalog.targets(for: category) + FormatCatalog.targets(for: .archive)
                    guard let target = all.first(where: { $0.ext == ext }) ?? (ext.isEmpty ? Formats.extract : nil) else { throw ConversionError.unsupported("\(category.rawValue) → \(args[3])") }
                    let converters = await ConversionEngine.shared.converters
                    guard let converter = converters.first(where: { $0.supports(source: source, category: category, target: target) }) else { throw ConversionError.unsupported("\(category.rawValue) → \(target.name)") }
                    let outputs = try await converter.convert(source: source, target: target, outputDirectory: directory) { _ in }
                    outputs.forEach { print($0.path) }
                } else {
                    var words = Array(args.dropFirst(3))
                    var changes: [String: Any] = [:]
                    let known = ToolOptions().saved
                    while let i = words.firstIndex(of: "--set"), i + 1 < words.count {
                        let pair = words[i + 1].split(separator: "=", maxSplits: 1).map(String.init)
                        guard pair.count == 2, let current = known[pair[0]] else { throw ConversionError.invalidOptions("ajuste desconhecido: \(words[i + 1])") }
                        changes[pair[0]] = current is Bool ? pair[1] == "true" : current is Int ? Int(pair[1]) as Any : current is Double ? Double(pair[1]) as Any : pair[1]
                        words.removeSubrange(i...(i + 1))
                    }
                    var files = words.map { URL(fileURLWithPath: $0) }
                    var directory: URL? = nil
                    if let i = files.firstIndex(where: { $0.lastPathComponent == "--out" }), i + 1 < files.count { directory = files[i + 1]; files.removeSubrange(i...(i + 1)) }
                    guard let tool = Tools.all.first(where: { $0.id == args[2] }), !files.isEmpty else { throw ConversionError.invalidOptions("usage: --tool <toolId> <file...> [--out dir]") }
                    let options = await MainActor.run { () -> ToolOptions in let o = ToolOptions(); o.saved = changes; return o }
                    let outputs = try await ToolRunner.run(tool, files: files, options: options, outputDirectory: directory ?? files[0].deletingLastPathComponent()) { _ in }
                    outputs.forEach { print($0.path) }
                    if let note = await ToolRunner.note(tool, files: files, outputs: outputs, options: options) { FileHandle.standardError.write(Data((note + "\n").utf8)) }
                }
            } catch {
                FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8))
                status = 1
            }
            exit(status)
        }
        dispatchMain()
    }

    /// Monta a janela de opções de cada ferramenta e confere se a área dos ajustes aparece.
    /// Sem ajustes visíveis a janela fica só com o topo e os botões (cerca de 160 pontos).
    @MainActor
    private static func checkWindows() -> Never {
        _ = NSApplication.shared
        let samples: [FileCategory: String] = [.image: "foto.jpg", .video: "video.mp4", .audio: "audio.mp3", .pdf: "doc.pdf"]
        let minimum: CGFloat = 250
        var failures = 0
        for tool in Tools.all {
            for category in tool.categories.sorted(by: { $0.rawValue < $1.rawValue }) {
                guard let name = samples[category] else { continue }
                let count = tool.multiplicity == .multipleRequired ? 2 : 1
                let files = (1...count).map { URL(fileURLWithPath: "/tmp/\($0)-\(name)") }
                let view = NSHostingView(rootView: ToolOptionsView(tool: tool, files: files, options: ToolOptions(), onRun: {}, onCancel: {}))
                view.layoutSubtreeIfNeeded()
                let height = view.fittingSize.height
                let ok = height >= minimum
                if !ok { failures += 1 }
                print("\(ok ? "ok  " : "FAIL") janela \(tool.id) (\(category.rawValue)): \(Int(height)) pt")
            }
        }
        print(failures == 0 ? "todas as janelas mostram os ajustes" : "\(failures) janela(s) sem os ajustes visíveis")
        exit(failures == 0 ? 0 : 1)
    }
}
