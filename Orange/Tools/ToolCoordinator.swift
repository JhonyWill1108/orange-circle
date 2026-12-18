import SwiftUI
import AppKit

/// Shows the options window for a tool and runs it.
@MainActor
final class ToolCoordinator {
    static let shared = ToolCoordinator()
    private var windows: [NSWindow] = []

    func present(tool: FileTool, files: [URL]) {
        let options = ToolOptions()
        options.recall()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 380), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "\(tool.name.asTitle) · \(files.count == 1 ? files[0].lastPathComponent : "\(files.count) arquivos")"
        window.isReleasedWhenClosed = false
        let view = ToolOptionsView(tool: tool, files: files, options: options) { [weak self, weak window] in
            window?.close()
            if let window { self?.windows.removeAll { $0 == window } }
            options.remember()
            self?.run(tool: tool, files: files, options: options)
        } onCancel: { [weak self, weak window] in
            window?.close()
            if let window { self?.windows.removeAll { $0 == window } }
        }
        window.contentViewController = NSHostingController(rootView: view)
        window.center()
        windows.append(window)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func run(tool: FileTool, files: [URL], options: ToolOptions) {
        guard let first = files.first, let directory = OutputNaming.outputDirectory(for: first) else { return }
        let title = "\(tool.name.asTitle): \(files.count == 1 ? first.lastPathComponent : "\(files.count) arquivos")"
        let id = OperationCenter.shared.start(title)
        let work = Task.detached(priority: .userInitiated) {
            do {
                let outputs = try await ToolRunner.run(tool, files: files, options: options, outputDirectory: directory) { value in
                    Task { @MainActor in OperationCenter.shared.progress(id, value) }
                }
                let note = await ToolRunner.note(tool, files: files, outputs: outputs, options: options)
                await MainActor.run { OperationCenter.shared.finish(id, outputs: outputs, note: note) }
            } catch {
                await MainActor.run { OperationCenter.shared.fail(id, error) }
            }
        }
        OperationCenter.shared.onCancel(id) { work.cancel() }
    }
}

struct ToolOptionsView: View {
    let tool: FileTool
    let files: [URL]
    @ObservedObject var options: ToolOptions
    var onRun: () -> Void
    var onCancel: () -> Void

    private var category: FileCategory { FormatCatalog.category(of: files[0]) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: tool.symbol).font(.title2).foregroundStyle(Brand.orange)
                VStack(alignment: .leading) {
                    Text(tool.name.asTitle).font(.headline)
                    Text(tool.summary).font(.caption).foregroundStyle(.secondary)
                }
            }.padding()
            Divider()
            Form { fields }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
                // O Form rola sozinho e não tem altura própria: sem isto a janela encolhe e esconde as opções.
                .frame(minHeight: 200, idealHeight: 300)
            Divider()
            HStack {
                Text(files.count == 1 ? files[0].lastPathComponent : "\(files.count) arquivos").font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button("Padrão") { options.reset() }.help("Voltar aos ajustes de fábrica")
                Button("Cancelar", action: onCancel).keyboardShortcut(.cancelAction)
                Button("Aplicar", action: onRun).keyboardShortcut(.defaultAction).buttonStyle(BrandButtonStyle())
            }.padding()
        }
        .frame(width: 460)
        .background(Brand.background)
        .tint(Brand.teal)
    }

    @ViewBuilder private var fields: some View {
        switch tool.id {
        case "compress":
            Picker("Modo", selection: $options.compressionMode) { ForEach(CompressionMode.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            switch options.compressionMode {
            case .preset: Picker("Compressão", selection: $options.strength) { ForEach(CompressionStrength.allCases) { Text($0.title).tag($0) } }
            case .targetSize: TextField("Tamanho final (KB)", value: $options.targetSizeKB, format: .number)
            case .percentage: Stepper("Reduzir \(options.reductionPercent)%", value: $options.reductionPercent, in: 1...99)
            }
            if category == .image || category == .video {
                TextField("Maior lado em pixels (0 mantém)", value: $options.maxDimension, format: .number)
            }
        case "social":
            Picker("Formato", selection: $options.socialFormat) { ForEach(SocialFormat.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            Picker("Enquadramento", selection: $options.socialFit) { ForEach(SocialFit.allCases) { Text($0.title).tag($0) } }
            Toggle("Ajustar o volume para −14 LUFS", isOn: $options.socialNormalize)
            Text("Sai em MP4 1080p, no fps do original (até 60). No fim, o painel mostra a medição do arquivo.").font(.caption).foregroundStyle(.secondary)
        case "metadata":
            Toggle("Remover todos os metadados", isOn: $options.removeMetadata)
            if !options.removeMetadata {
                TextField("Título", text: $options.metaTitle)
                TextField("Autor / artista", text: $options.metaAuthor)
                TextField("Direitos autorais", text: $options.metaCopyright)
                if category != .audio && category != .video { TextField("Palavras-chave (separadas por vírgula)", text: $options.metaKeywords) }
            }
        case "edit":
            slider("Exposição", $options.exposure, -2...2)
            slider("Brilho", $options.brightness, -0.5...0.5)
            slider("Contraste", $options.contrast, 0.5...1.5)
            slider("Saturação", $options.saturation, 0...2)
            slider("Nitidez", $options.sharpness, 0...2)
        case "background":
            ColorPicker("Cor do fundo", selection: $options.backgroundColor)
            slider("Margem", $options.padding, 0...400)
            slider("Cantos arredondados", $options.cornerRadius, 0...200)
            Picker("Proporção", selection: $options.aspect) { ForEach(AspectPreset.allCases.filter { $0 != .custom }) { Text($0.title).tag($0) } }
        case "crop":
            Picker("Proporção", selection: $options.cropAspect) { ForEach(AspectPreset.allCases.filter { $0 != .original }) { Text($0.title).tag($0) } }
            if options.cropAspect == .custom {
                HStack { TextField("X", value: $options.cropX, format: .number); TextField("Y", value: $options.cropY, format: .number) }
                HStack { TextField("Largura", value: $options.cropWidth, format: .number); TextField("Altura", value: $options.cropHeight, format: .number) }
                Text("Pixels a partir do canto superior esquerdo. Largura ou altura 0 mantém o tamanho inteiro.").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("O recorte é centralizado.").font(.caption).foregroundStyle(.secondary)
            }
        case "redact":
            Picker("Procurar", selection: $options.redactionKind) { ForEach(RedactionKind.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            Picker("Estilo", selection: $options.redactionStyle) { ForEach(RedactionStyle.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
            Text("O desfoque só suaviza. Para informação sensível, use Sólido. A busca roda neste Mac.").font(.caption).foregroundStyle(.secondary)
        case "createpdf":
            Text("\(files.count) imagens viram um PDF, uma por página, na ordem em que foram arrastadas.")
        case "collage":
            Stepper("Colunas: \(options.columns)", value: $options.columns, in: 1...6)
            slider("Espaço", $options.spacing, 0...80)
            slider("Cantos arredondados", $options.collageCornerRadius, 0...80)
            ColorPicker("Fundo", selection: $options.collageBackground)
        case "trim":
            TextField("Início (segundos)", value: $options.startTime, format: .number)
            TextField("Fim (segundos, 0 = final do arquivo)", value: $options.endTime, format: .number)
        case "split":
            if category == .pdf {
                TextField("Páginas, ex.: 1-3, 5, 8-10 (vazio = todas)", text: $options.pageRanges)
            } else {
                TextField("Pontos de corte, ex.: 30, 1:05, 120", text: $options.splitPoints)
            }
        case "merge":
            Toggle("Ordenar pelo nome", isOn: $options.mergeSorted)
            Text(category == .video ? "Os clipes ficam no tamanho do primeiro e saem em MP4." : "Os arquivos são unidos em ordem.").font(.caption).foregroundStyle(.secondary)
        case "snapshot":
            TextField("Tempo em segundos", value: $options.snapshotTime, format: .number)
        case "speed":
            slider("Velocidade ×", $options.speed, 0.25...4)
        case "normalize":
            slider("Volume-alvo (LUFS)", $options.loudness, -30...(-8))
        case "channels":
            Picker("Canais", selection: $options.channels) { ForEach(ChannelLayout.allCases) { Text($0.title).tag($0) } }.pickerStyle(.segmented)
        case "rotate":
            Picker("Rotação", selection: $options.rotation) { Text("90° à direita").tag(90); Text("180°").tag(180); Text("90° à esquerda").tag(270) }
        case "mute":
            Text("O vídeo é copiado sem perda; só o áudio sai.")
        default:
            Text("Esta ferramenta não tem ajustes.")
        }
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title).frame(width: 150, alignment: .leading)
            Slider(value: value, in: range)
            Text(String(format: "%.2f", value.wrappedValue)).font(.caption.monospacedDigit()).frame(width: 44, alignment: .trailing)
        }
    }
}
