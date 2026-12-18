import AppKit
import Combine

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var dragMonitor: DragGestureMonitor!
    private var wheel: WheelController!
    private var menuBar: MenuBarController?
    private var hotKey: FinderHotKey!
    private var subscriptions: Set<AnyCancellable> = []

    static func main() {
        if CommandLineMode.runIfRequested() { return }
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--preview" {
            do { try Previews.render(to: URL(fileURLWithPath: CommandLine.arguments[2])); exit(0) } catch { print(error); exit(1) }
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        dragMonitor = DragGestureMonitor()
        NSApp.appearance = NSAppearance(named: .darkAqua)
        wheel = WheelController()
        menuBar = MenuBarController()
        menuBar?.convertSelection = { [weak self] in self?.convertFinderSelection() }
        hotKey = FinderHotKey()
        hotKey.action = { [weak self] in self?.convertFinderSelection() }
        dragMonitor.handler = { [weak self] event in self?.handle(event) }
        let settings = AppSettings.shared
        settings.$isPaused.removeDuplicates().sink { [weak self] paused in
            guard let self else { return }
            self.dragMonitor.stop()
            self.pendingDrag = nil
            if paused { self.wheel.hide() } else { self.dragMonitor.start() }
        }.store(in: &subscriptions)
        settings.$isPaused.combineLatest(settings.$finderHotKeyEnabled).sink { [weak self] paused, enabled in
            self?.hotKey.isEnabled = enabled && !paused
        }.store(in: &subscriptions)
        settings.$finderShortcut.removeDuplicates().sink { [weak self] shortcut in
            self?.hotKey.shortcut = shortcut
        }.store(in: &subscriptions)
        settings.$videoQuality.sink { MediaConverter.quality = $0 }.store(in: &subscriptions)
        UpdateChecker.shared.start()
        if !AppSettings.shared.hasSeenWelcome {
            WelcomeWindowController.shared.show()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        dragMonitor.stop()
    }

    private func convertFinderSelection() {
        let location = NSEvent.mouseLocation
        switch FinderSelection.read() {
        case .success(let files) where files.isEmpty: FinderSelection.explainEmpty()
        case .success(let files): wheel.present(files: files, mode: .convert, at: location, interactive: true)
        case .failure(let failure): FinderSelection.explain(failure)
        }
    }

    private func handle(_ event: DragGestureMonitor.Event) {
        switch event {
        case .dragBegan:
            // Nothing is shown until a wheel key is tapped; remember the drag.
            pendingDrag = event
        case .modeKeyTapped(let mode):
            if wheel.isVisible {
                wheel.switchMode(mode)
            } else if case .dragBegan(let urls, _)? = pendingDrag {
                wheel.present(files: urls, mode: mode, at: NSEvent.mouseLocation)
            }
        case .keyPressed(let code):
            wheel.handleKey(code)
        case .dragEnded:
            pendingDrag = nil
            wheel.dragEnded()
        }
    }

    private var pendingDrag: DragGestureMonitor.Event?
}
