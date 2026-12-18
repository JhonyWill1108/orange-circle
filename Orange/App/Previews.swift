import SwiftUI
import AppKit

/// `OrangeCircle --preview <pasta>`: grava as telas em PNG (README e conferência visual).
@MainActor
enum Previews {
    static func render(to directory: URL) throws {
        _ = NSApplication.shared
        NSApp.appearance = NSAppearance(named: .darkAqua)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let radius = CGFloat(150)
        for (mode, file, selected) in [(WheelMode.convert, "clipe.mov", 0), (.tools, "foto.png", 0), (.tools, "clipe.mov", 1), (.actions, "foto.png", 1)] {
            let model = WheelModel()
            model.load(files: [URL(fileURLWithPath: "/exemplo/\(file)")], mode: mode)
            model.selectedIndex = selected
            try save(WheelView(model: model, outerRadius: radius, innerRadius: radius * 0.36).padding(10), directory, "roda-\(mode.rawValue)\(file == "clipe.mov" && mode == .tools ? "-video" : "")")
        }
        var running = OperationItem(title: "entrevista.mov → MP4"); running.progress = 0.62
        var done = OperationItem(title: "foto.heic → JPG"); done.state = .done; done.detail = "4,2 MB → 900 KB (−79%)"; done.outputs = [URL(fileURLWithPath: "/exemplo/foto.jpg")]
        var failed = OperationItem(title: "aula.pptx → PDF"); failed.state = .failed(""); failed.detail = ConversionError.toolMissing("soffice").localizedDescription
        let center = OperationCenter(); center.items = [running, done, failed]
        try save(ProgressPanelView(center: center), directory, "progresso")
        try save(WelcomeView {}, directory, "boas-vindas")
        try save(SettingsView(), directory, "ajustes")
        let photo = [URL(fileURLWithPath: "/exemplo/foto.png")]
        for tool in [Tools.watermark, Tools.proxy, Tools.captions, Tools.sheet] {
            try save(ToolOptionsView(tool: tool, files: [URL(fileURLWithPath: "/exemplo/entrevista.mov")], options: ToolOptions(), onRun: {}, onCancel: {}).frame(height: 420), directory, tool.id)
        }
        try save(ToolOptionsView(tool: Tools.social, files: [URL(fileURLWithPath: "/exemplo/entrevista.mov")], options: ToolOptions(), onRun: {}, onCancel: {}).frame(height: 400), directory, "redes")
        try save(ToolOptionsView(tool: Tools.compress, files: photo, options: ToolOptions(), onRun: {}, onCancel: {}).frame(height: 330), directory, "comprimir")
    }

    private static func save(_ view: some View, _ directory: URL, _ name: String) throws {
        let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let scale = 2
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width) * scale, pixelsHigh: Int(host.bounds.height) * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])?.write(to: directory.appendingPathComponent("\(name).png"))
    }
}
