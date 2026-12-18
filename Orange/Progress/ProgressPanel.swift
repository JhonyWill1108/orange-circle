import SwiftUI
import AppKit
import Combine

/// Painel pequeno no canto superior direito com as conversões em andamento.
struct ProgressPanelView: View {
    @ObservedObject var center = OperationCenter.shared
    var onClose: () -> Void = {}
    var onHover: (Bool) -> Void = { _ in }
    static let width: CGFloat = 320
    static let rowHeight: CGFloat = 54
    static let maxRows = 5

    static func height(for count: Int) -> CGFloat { 38 + CGFloat(min(max(count, 1), maxRows)) * rowHeight + 8 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Circle().stroke(Brand.orange, lineWidth: 3).frame(width: 11, height: 11)
                Text(Brand.name).font(.system(size: 12, weight: .semibold)).foregroundStyle(Brand.text)
                Spacer()
                if center.items.contains(where: { $0.state != .running }) {
                    Button("Limpar") { center.clearFinished() }.font(.caption)
                }
                Button(action: onClose) { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).frame(width: 20, height: 20).contentShape(Rectangle()) }
                    .accessibilityLabel("Fechar")
            }
            .buttonStyle(.plain)
            .foregroundStyle(Brand.secondaryText)
            .padding(.horizontal, 12).frame(height: 38)
            if center.items.isEmpty {
                Text("Nenhuma conversão ainda.").font(.callout).foregroundStyle(Brand.secondaryText).frame(height: Self.rowHeight)
            } else {
                ScrollView {
                    VStack(spacing: 0) { ForEach(center.items) { row($0) } }
                }
                .scrollDisabled(center.items.count <= Self.maxRows)
            }
            Spacer(minLength: 0)
        }
        .frame(width: Self.width, height: Self.height(for: center.items.count))
        .background(RoundedRectangle(cornerRadius: 14).fill(Brand.background))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Brand.teal.opacity(0.35)))
        .onHover(perform: onHover)
    }

    private func row(_ item: OperationItem) -> some View {
        HStack(spacing: 10) {
            icon(item.state).frame(width: 18)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.system(size: 12, weight: .medium)).foregroundStyle(Brand.text).lineLimit(1).truncationMode(.middle)
                if item.state == .running {
                    // O ProgressView do sistema fica cinza em painel sem foco.
                    Capsule().fill(Brand.petal).frame(height: 6)
                        .overlay(alignment: .leading) {
                            GeometryReader { area in Capsule().fill(Brand.orange).frame(width: max(6, area.size.width * item.progress)) }
                        }
                        .accessibilityElement()
                        .accessibilityLabel("Progresso")
                        .accessibilityValue("\(Int(item.progress * 100))%")
                } else {
                    Text(item.detail).font(.system(size: 11)).foregroundStyle(Brand.secondaryText).lineLimit(1).truncationMode(.middle).help(item.detail)
                }
            }
            Spacer(minLength: 0)
            if item.state == .running {
                Button { center.cancel(item.id) } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Brand.secondaryText).frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help("Cancelar").accessibilityLabel("Cancelar")
            }
            if !item.outputs.isEmpty {
                Button { NSWorkspace.shared.activateFileViewerSelecting(item.outputs) } label: {
                    Image(systemName: "magnifyingglass").foregroundStyle(Brand.teal).frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help("Mostrar no Finder").accessibilityLabel("Mostrar no Finder")
            }
        }
        .padding(.horizontal, 12).frame(height: Self.rowHeight)
    }

    @ViewBuilder private func icon(_ state: OperationItem.State) -> some View {
        switch state {
        case .running: Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(Brand.teal)
        case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.teal)
        case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Brand.orange)
        case .cancelled: Image(systemName: "xmark.circle").foregroundStyle(Brand.secondaryText)
        }
    }
}

@MainActor
final class ProgressPanelController {
    static let shared = ProgressPanelController()
    private let panel: NSPanel
    private var subscription: AnyCancellable?
    private var pendingHide: DispatchWorkItem?
    private var hovering = false
    /// Aberto pelo menu: fica até a pessoa fechar.
    private var pinned = false

    private init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: ProgressPanelView(
            onClose: { [weak self] in self?.close() },
            onHover: { [weak self] inside in self?.hovering = inside; if !inside { self?.scheduleHide() } }))
        subscription = OperationCenter.shared.$items.map(\.count).removeDuplicates().sink { [weak self] in self?.layout(count: $0) }
    }

    func show() { pinned = true; present() }
    func operationStarted() { present() }
    func operationEnded() { scheduleHide() }

    private func present() {
        pendingHide?.cancel()
        layout(count: OperationCenter.shared.items.count)
        panel.orderFrontRegardless()
    }

    private func close() {
        pendingHide?.cancel()
        pinned = false
        panel.orderOut(nil)
    }

    /// Some 4 s depois da última conversão. Com erro, fica aberto.
    private func scheduleHide() {
        pendingHide?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.pinned, !self.hovering, !OperationCenter.shared.hasRunning else { return }
            let failed = OperationCenter.shared.items.contains { if case .failed = $0.state { return true } else { return false } }
            if !failed { self.close() }
        }
        pendingHide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
    }

    private func layout(count: Int) {
        guard let area = (panel.screen ?? NSScreen.main)?.visibleFrame else { return }
        let size = NSSize(width: ProgressPanelView.width, height: ProgressPanelView.height(for: count))
        panel.setFrame(NSRect(x: area.maxX - size.width - 14, y: area.maxY - size.height - 14, width: size.width, height: size.height), display: true)
        panel.invalidateShadow()
    }
}
