import Foundation
import SwiftUI
import AppKit

struct OperationItem: Identifiable {
    enum State: Equatable { case running, done, failed(String) }
    let id = UUID()
    var title: String
    var detail: String = ""
    var progress: Double = 0
    var state: State = .running
    var outputs: [URL] = []
}

@MainActor
final class OperationCenter: ObservableObject {
    static let shared = OperationCenter()
    @Published var items: [OperationItem] = []

    func start(_ title: String, detail: String = "") -> UUID {
        let item = OperationItem(title: title, detail: detail)
        items.insert(item, at: 0)
        ProgressPanelController.shared.operationStarted()
        return item.id
    }

    func progress(_ id: UUID, _ value: Double, detail: String? = nil) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].progress = min(max(value, 0), 1)
        if let detail { items[index].detail = detail }
    }

    func finish(_ id: UUID, outputs: [URL]) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].progress = 1
        items[index].state = .done
        items[index].outputs = outputs
        items[index].detail = outputs.map(\.lastPathComponent).joined(separator: ", ")
        RecentStore.shared.add(outputs)
        SoundPlayer.completed()
        ProgressPanelController.shared.operationEnded()
    }

    func fail(_ id: UUID, _ error: Error) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].state = .failed(error.localizedDescription)
        items[index].detail = error.localizedDescription
        ProgressPanelController.shared.operationEnded()
    }

    var hasRunning: Bool { items.contains { $0.state == .running } }

    func clearFinished() { items.removeAll { $0.state != .running } }
}
