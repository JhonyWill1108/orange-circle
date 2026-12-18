import AppKit
import Combine

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    var convertSelection: (() -> Void)?
    private let statusItem: NSStatusItem
    private var subscription: AnyCancellable?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        statusItem.button?.image = MenuBarIcon.make()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        subscription = AppSettings.shared.$isPaused.sink { [weak self] paused in
            self?.statusItem.button?.appearsDisabled = paused
            self?.statusItem.button?.toolTip = paused ? "\(Brand.name) (pausado)" : Brand.name
        }
    }

    /// O menu é refeito a cada abertura para mostrar os recentes e a pausa atuais.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let settings = AppSettings.shared
        let header = add(menu, settings.isPaused ? "\(Brand.name) está pausado" : "\(Brand.name) \(Brand.version)", nil)
        header.isEnabled = false
        if let release = UpdateChecker.shared.available { add(menu, "Baixar a versão \(release.version)…", #selector(openUpdate)) }
        menu.addItem(.separator())

        let convert = add(menu, "Converter seleção do Finder…", #selector(runConvertSelection), settings.finderHotKeyEnabled ? settings.finderShortcut.character.lowercased() : "")
        convert.keyEquivalentModifierMask = settings.finderShortcut.flags
        convert.isEnabled = !settings.isPaused
        add(menu, settings.isPaused ? "Retomar" : "Pausar", #selector(togglePause))
        menu.addItem(.separator())

        addRecents(to: menu)

        add(menu, "Progresso…", #selector(showOperations))
        add(menu, "Bandeja…", #selector(showShelf))
        menu.addItem(.separator())
        add(menu, "Ajustes…", #selector(showSettings), ",")
        add(menu, "Verificar atualização…", #selector(checkUpdate))
        add(menu, "Como usar…", #selector(showWelcome))
        menu.addItem(.separator())
        add(menu, "Encerrar \(Brand.name)", #selector(quit), "q")
    }

    private func addRecents(to menu: NSMenu) {
        let recents = RecentStore.shared.items.filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !recents.isEmpty else { return }
        menu.addItem(.sectionHeader(title: "Recentes"))
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.unitsStyle = .short
        for recent in recents {
            let age = Date().timeIntervalSince(recent.date) < 60 ? "agora" : formatter.localizedString(for: recent.date, relativeTo: Date())
            var name = recent.url.lastPathComponent
            if name.count > 34 { name = name.prefix(20) + "…" + name.suffix(12) }
            let item = add(menu, "\(name) · \(age)", #selector(revealRecent(_:)))
            item.representedObject = recent.url
            item.toolTip = recent.path
            let icon = NSWorkspace.shared.icon(forFile: recent.path)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
        }
        add(menu, "Limpar recentes", #selector(clearRecents))
        menu.addItem(.separator())
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector?, _ key: String = "") -> NSMenuItem {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func runConvertSelection() { convertSelection?() }
    @objc private func togglePause() { AppSettings.shared.isPaused.toggle() }
    @objc private func revealRecent(_ sender: NSMenuItem) {
        if let url = sender.representedObject as? URL { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
    @objc private func clearRecents() { RecentStore.shared.clear() }
    @objc private func showOperations() { ProgressPanelController.shared.show() }
    @objc private func showShelf() { FloatShelfController.shared.show() }
    @objc private func showSettings() { SettingsWindowController.shared.show() }
    @objc private func showWelcome() { WelcomeWindowController.shared.show() }
    @objc private func checkUpdate() { UpdateChecker.shared.checkNow() }
    @objc private func openUpdate() { UpdateChecker.shared.openPage() }
    @objc private func quit() { NSApp.terminate(nil) }
}
