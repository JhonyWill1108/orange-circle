import Foundation
import AppKit
import ServiceManagement
import Combine

enum TerminalApp: String, CaseIterable, Codable, Identifiable {
    case terminal = "Terminal", iterm = "iTerm"
    var id: String { rawValue }
    var title: String { self == .terminal ? "Terminal" : "iTerm2" }
    var bundleIdentifier: String { self == .terminal ? "com.apple.Terminal" : "com.googlecode.iterm2" }
}

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let defaults = UserDefaults.standard

    /// Teclas que abrem a roda durante o arrasto e trocam o modo com ela aberta.
    @Published private(set) var convertKey: KeyShortcut { didSet { save(convertKey, "convertKey") } }
    @Published private(set) var toolsKey: KeyShortcut { didSet { save(toolsKey, "toolsKey") } }
    @Published private(set) var actionsKey: KeyShortcut { didSet { save(actionsKey, "actionsKey") } }
    /// Atalho que abre a roda com a seleção do Finder, sem arrastar.
    @Published var finderShortcut: KeyShortcut { didSet { save(finderShortcut, "finderShortcut") } }
    @Published var soundsEnabled: Bool { didSet { defaults.set(soundsEnabled, forKey: "soundsEnabled") } }
    @Published var hapticsEnabled: Bool { didSet { defaults.set(hapticsEnabled, forKey: "hapticsEnabled") } }
    @Published var finderHotKeyEnabled: Bool { didSet { defaults.set(finderHotKeyEnabled, forKey: "finderHotKeyEnabled") } }
    /// Pausa só até o app fechar, para ninguém esquecer o app desligado.
    @Published var isPaused = false
    @Published var outputLocation: OutputLocation { didSet { defaults.set(outputLocation.rawValue, forKey: "outputLocation") } }
    @Published var videoQuality: VideoQuality { didSet { defaults.set(videoQuality.rawValue, forKey: "videoQuality") } }
    @Published var terminalApp: TerminalApp { didSet { defaults.set(terminalApp.rawValue, forKey: "terminalApp") } }
    @Published var ffmpegPath: String? { didSet { defaults.set(ffmpegPath, forKey: "ffmpegPath"); ToolLocator.invalidate() } }
    @Published var whisperModelPath: String? { didSet { defaults.set(whisperModelPath, forKey: "whisperModelPath") } }
    @Published var checkUpdates: Bool { didSet { defaults.set(checkUpdates, forKey: "checkUpdates") } }
    @Published var hasSeenWelcome: Bool { didSet { defaults.set(hasSeenWelcome, forKey: "hasSeenWelcome") } }
    @Published var wheelRadius: Double { didSet { defaults.set(wheelRadius, forKey: "wheelRadius") } }
    @Published var launchAtLogin: Bool {
        didSet {
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                NSLog("Login item change failed: \(error)")
            }
        }
    }

    private init() {
        func load(_ name: String, _ fallback: KeyShortcut) -> KeyShortcut {
            UserDefaults.standard.data(forKey: name).flatMap { try? JSONDecoder().decode(KeyShortcut.self, from: $0) } ?? fallback
        }
        convertKey = load("convertKey", .z)
        toolsKey = load("toolsKey", .x)
        actionsKey = load("actionsKey", .c)
        finderShortcut = load("finderShortcut", .finderDefault)
        soundsEnabled = defaults.object(forKey: "soundsEnabled") as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: "hapticsEnabled") as? Bool ?? true
        finderHotKeyEnabled = defaults.object(forKey: "finderHotKeyEnabled") as? Bool ?? true
        outputLocation = OutputLocation(rawValue: defaults.string(forKey: "outputLocation") ?? "") ?? .besideOriginal
        videoQuality = VideoQuality(rawValue: defaults.string(forKey: "videoQuality") ?? "") ?? .balanced
        terminalApp = TerminalApp(rawValue: defaults.string(forKey: "terminalApp") ?? "") ?? .terminal
        ffmpegPath = defaults.string(forKey: "ffmpegPath")
        whisperModelPath = defaults.string(forKey: "whisperModelPath")
        checkUpdates = defaults.object(forKey: "checkUpdates") as? Bool ?? true
        hasSeenWelcome = defaults.bool(forKey: "hasSeenWelcome")
        wheelRadius = defaults.object(forKey: "wheelRadius") as? Double ?? 150
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func save(_ key: KeyShortcut, _ name: String) {
        defaults.set(try? JSONEncoder().encode(key), forKey: name)
    }

    func mode(forKeyCode code: Int) -> WheelMode? {
        WheelMode.allCases.first { key(for: $0).keyCode == code }
    }

    func key(for mode: WheelMode) -> KeyShortcut {
        switch mode {
        case .convert: return convertKey
        case .tools: return toolsKey
        case .actions: return actionsKey
        }
    }

    /// Se a tecla já for de outro modo, os dois trocam entre si.
    func setKey(_ new: KeyShortcut, for mode: WheelMode) {
        let old = key(for: mode)
        if let other = self.mode(forKeyCode: new.keyCode), other != mode { assign(old, to: other) }
        assign(new, to: mode)
    }

    private func assign(_ key: KeyShortcut, to mode: WheelMode) {
        switch mode {
        case .convert: convertKey = key
        case .tools: toolsKey = key
        case .actions: actionsKey = key
        }
    }

    func resetKeys() {
        convertKey = .z
        toolsKey = .x
        actionsKey = .c
        finderShortcut = .finderDefault
    }
}
