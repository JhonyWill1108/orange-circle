import Foundation

struct RecentItem: Codable, Equatable {
    let path: String
    let date: Date
    var url: URL { URL(fileURLWithPath: path) }
}

/// Últimos resultados, mostrados no menu. Guarda só o caminho e a hora, neste Mac.
@MainActor
final class RecentStore {
    static let shared = RecentStore()
    private let limit = 8
    private let key = "recentItems"
    private(set) var items: [RecentItem]

    private init() {
        items = UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode([RecentItem].self, from: $0) } ?? []
    }

    func add(_ urls: [URL]) {
        // Um PDF de 200 páginas gera 200 imagens: basta a primeira.
        guard let first = urls.first else { return }
        items.removeAll { $0.path == first.path }
        items.insert(RecentItem(path: first.path, date: Date()), at: 0)
        items = Array(items.prefix(limit))
        save()
    }

    func clear() { items = []; save() }

    private func save() { UserDefaults.standard.set(try? JSONEncoder().encode(items), forKey: key) }
}
