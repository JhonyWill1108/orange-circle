import AppKit
import SwiftUI

/// Borderless, non-activating panel that hosts the wheel and accepts the drop.
final class WheelPanel: NSPanel {
    init(size: CGFloat) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: size, height: size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)))
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        ignoresMouseEvents = false
        animationBehavior = .utilityWindow
    }
    /// Verdadeiro quando a roda foi aberta sem arrastar (atalho ou menu).
    var interactive = false
    var onResignKey: (() -> Void)?

    override func resignKey() {
        super.resignKey()
        if interactive { onResignKey?() }
    }
    override var canBecomeKey: Bool { interactive }
    override var canBecomeMain: Bool { false }
}

/// NSView that is registered for file drags and forwards hover/drop to the controller.
final class WheelDropView: NSView {
    weak var controller: WheelController?
    var interactive = false
    private var previousFlags: NSEvent.ModifierFlags = []
    /// Faixa de baixo, onde ficam os botões de modo.
    private let chipsHeight: CGFloat = 26

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: Uso sem arrastar

    override var acceptsFirstResponder: Bool { interactive }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard interactive else { return super.hitTest(point) }
        let local = convert(point, from: superview)
        guard bounds.contains(local) else { return nil }
        return local.y < chipsHeight ? super.hitTest(point) : self
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    private func offset(for event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: p.x - bounds.midX, y: p.y - bounds.midY)
    }

    override func mouseMoved(with event: NSEvent) { if interactive { controller?.hover(offset: offset(for: event)) } }
    override func mouseExited(with event: NSEvent) { if interactive { controller?.hover(offset: nil) } }
    override func mouseDown(with event: NSEvent) { if interactive { controller?.click(offset: offset(for: event)) } }
    override func keyDown(with event: NSEvent) { controller?.handleKey(Int(event.keyCode)) }

    /// Ignora as teclas do próprio atalho (⌥⌘C) que ainda estão pressionadas.
    func resetModifiers() { previousFlags = NSEvent.modifierFlags }

    override func flagsChanged(with event: NSEvent) {
        let flags = event.modifierFlags
        for key in ModifierKey.allCases where flags.contains(key.eventFlag) && !previousFlags.contains(key.eventFlag) {
            if let mode = AppSettings.shared.mode(for: key) { controller?.switchMode(mode) }
        }
        previousFlags = flags
    }

    // MARK: Arrastar e soltar

    private func offset(for sender: NSDraggingInfo) -> CGPoint {
        let p = convert(sender.draggingLocation, from: nil)
        return CGPoint(x: p.x - bounds.midX, y: p.y - bounds.midY)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        controller?.hover(offset: offset(for: sender))
        return .copy
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        controller?.hover(offset: offset(for: sender))
        return .copy
    }
    override func draggingExited(_ sender: NSDraggingInfo?) {
        controller?.hover(offset: nil)
    }
    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { true }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        let urls = (sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL]) ?? []
        controller?.hover(offset: offset(for: sender))
        return controller?.drop(urls: urls) ?? false
    }
}
