import AppKit

/// The six Control-wheel actions.
@MainActor
enum FileActions {
    static func perform(_ action: FileAction, on files: [URL]) {
        switch action {
        case .blip:
            // "Blip…" é o serviço que o próprio Blip registra no macOS: abre a escolha de para quem enviar.
            let pb = NSPasteboard.withUniqueName()
            defer { pb.releaseGlobally() }
            pb.writeObjects(files as [NSURL])
            if !NSPerformService("Blip…", pb) {
                let installed = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "net.blip.macos") != nil
                let id = OperationCenter.shared.start("Enviar pelo Blip")
                OperationCenter.shared.fail(id, ConversionError.invalidOptions(installed ? "O Blip não respondeu. Abra o Blip e tente de novo." : "Instale o Blip (blip.net) para enviar arquivos."))
            }
        case .float:
            FloatShelfController.shared.add(files)
        case .copy:
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.writeObjects(files as [NSURL])
        case .move:
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.canCreateDirectories = true
            panel.prompt = "Mover para cá"
            panel.message = "Escolha para onde mover \(files.count == 1 ? files[0].lastPathComponent : "\(files.count) itens")."
            NSApp.activate(ignoringOtherApps: true)
            guard panel.runModal() == .OK, let destination = panel.url else { return }
            let id = OperationCenter.shared.start("Mover para \(destination.lastPathComponent)")
            var moved: [URL] = []
            do {
                for file in files {
                    let target = OutputNaming.unique(in: destination, baseName: file.deletingPathExtension().lastPathComponent, ext: file.pathExtension)
                    try FileManager.default.moveItem(at: file, to: target)
                    moved.append(target)
                }
                OperationCenter.shared.finish(id, outputs: moved)
            } catch {
                OperationCenter.shared.fail(id, error)
            }
        case .copyPath:
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(files.map(\.path).joined(separator: "\n"), forType: .string)
        case .terminal:
            guard let first = files.first, first.isFileURL else { return }
            var isDir: ObjCBool = false
            FileManager.default.fileExists(atPath: first.path, isDirectory: &isDir)
            let folder = isDir.boolValue && !FormatCatalog.inputExtensions.values.contains(where: { $0.contains(first.pathExtension.lowercased()) }) ? first : first.deletingLastPathComponent()
            let app = AppSettings.shared.terminalApp
            guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.bundleIdentifier) else {
                let fallback = NSWorkspace.shared.urlForApplication(withBundleIdentifier: TerminalApp.terminal.bundleIdentifier)!
                NSWorkspace.shared.open([folder], withApplicationAt: fallback, configuration: NSWorkspace.OpenConfiguration())
                return
            }
            NSWorkspace.shared.open([folder], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }
}
